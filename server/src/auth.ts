import type { Express, NextFunction, Request, RequestHandler, Response } from 'express';
import bcrypt from 'bcryptjs';
import { z } from 'zod';
import type { Konfig } from './config.js';
import type { DbClient } from './db.js';
import { jwtSign } from './jwt.js';
import { tokensLaden, tokensSpeichern } from './garmin-store.js';
import type { GarminDienste, LoginErgebnis } from './garmin.js';

type AuthRequest = Request & { userId?: number };

type UserZeile = {
  id: number;
  email: string;
  passwort_hash: string | null;
  auth_provider: string | null;
  display_name: string | null;
  onboarding_completed: boolean | null;
  onboarding_version: number | null;
  profile_json: unknown;
  garmin_email: string | null;
};

type Deps = {
  app: Express;
  konfig: Konfig;
  db: DbClient;
  auth: RequestHandler;
  authLimit: RequestHandler;
  schreibLimit: RequestHandler;
  garmin: GarminDienste;
};

const userSpalten = `id, email, passwort_hash, auth_provider, display_name,
  onboarding_completed, onboarding_version, profile_json, garmin_email`;

function senden(res: Response, status: number, daten: unknown): void {
  res.status(status).json(daten);
}

function fehler(res: Response, meldung: string, status = 400, code?: string): void {
  senden(res, status, { fehler: meldung, ...(code ? { code } : {}) });
}

export function asyncRoute(
  handler: (req: AuthRequest, res: Response) => Promise<void>,
): RequestHandler {
  return (req: Request, res: Response, next: NextFunction): void => {
    void handler(req as AuthRequest, res).catch(next);
  };
}

function emailNormalisieren(wert: string): string {
  return wert.trim().toLowerCase();
}

async function userNachId(db: DbClient, id: number): Promise<UserZeile | null> {
  const r = await db.query(`SELECT ${userSpalten} FROM users WHERE id = $1`, [id]);
  return (r.rows[0] as UserZeile | undefined) ?? null;
}

async function userNachEmail(db: DbClient, email: string): Promise<UserZeile | null> {
  const r = await db.query(`SELECT ${userSpalten} FROM users WHERE email = $1`, [email]);
  return (r.rows[0] as UserZeile | undefined) ?? null;
}

async function userNachGarminEmail(db: DbClient, email: string): Promise<UserZeile | null> {
  const r = await db.query(`SELECT ${userSpalten} FROM users WHERE garmin_email = $1`, [email]);
  return (r.rows[0] as UserZeile | undefined) ?? null;
}

function profileJson(wert: unknown): Record<string, unknown> {
  if (wert && typeof wert === 'object' && !Array.isArray(wert)) {
    return wert as Record<string, unknown>;
  }
  if (typeof wert === 'string') {
    try {
      const geparst = JSON.parse(wert) as unknown;
      if (geparst && typeof geparst === 'object' && !Array.isArray(geparst)) {
        return geparst as Record<string, unknown>;
      }
    } catch {
      return {};
    }
  }
  return {};
}

async function userDto(
  db: DbClient,
  konfig: Konfig,
  user: UserZeile,
): Promise<Record<string, unknown>> {
  const tokens = await tokensLaden(db, user.id, konfig.jwtSecret);
  return {
    id: user.id,
    email: user.email,
    displayName: user.display_name ?? '',
    authProvider: user.auth_provider ?? 'password',
    garminEmail: user.garmin_email,
    garminVerbunden: tokens != null,
    hatPasswort: typeof user.passwort_hash === 'string' && user.passwort_hash.length > 0,
    onboardingCompleted: user.onboarding_completed ?? false,
    onboardingVersion: user.onboarding_version ?? 0,
    profile: profileJson(user.profile_json),
  };
}

async function authAntwort(
  db: DbClient,
  konfig: Konfig,
  user: UserZeile,
  status = 200,
): Promise<{ status: number; daten: Record<string, unknown> }> {
  return {
    status,
    daten: {
      status: 'ok',
      token: jwtSign(user.id, konfig.jwtSecret),
      user: await userDto(db, konfig, user),
    },
  };
}

function uniqueVerletzung(e: unknown): boolean {
  return String((e as { code?: string }).code) === '23505';
}

const registerSchema = z.object({
  email: z.string().email().max(200),
  passwort: z.string().min(8).max(200),
});

const garminSchema = z.object({
  email: z.string().email().max(200),
  passwort: z.string().min(1).max(200),
});

const mfaSchema = z.object({
  flowId: z.string().uuid(),
  code: z.string().trim().min(4).max(10),
});

const profilSchema = z.object({
  displayName: z.string().trim().min(1).max(80),
  ziel: z.enum(['abnehmen', 'muskeln', 'ausdauer', 'allgemein']),
  trainingLevel: z.enum(['neu', 'mittel', 'erfahren']),
  trainingDays: z.number().int().min(0).max(7),
  gewichtKg: z.number().min(30).max(300),
  groesseCm: z.number().min(100).max(250),
  alter: z.number().int().min(10).max(100),
  geschlecht: z.enum(['mann', 'frau', 'divers']),
  kalorienZiel: z.number().int().min(1200).max(6000),
  kalorienOffset: z.number().int().min(-500).max(500).optional(),
  makroStyle: z
    .enum(['standard', 'high_protein', 'low_carb', 'keto', 'low_fat', 'carb_cycling'])
    .optional(),
});

export function registriereAuthUndProfil({
  app,
  konfig,
  db,
  auth,
  authLimit,
  schreibLimit,
  garmin,
}: Deps): void {
  app.post('/api/auth/register', authLimit, asyncRoute(async (req, res) => {
    const geparst = registerSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'E-Mail und ein Passwort mit mindestens acht Zeichen sind nötig.');
      return;
    }
    const email = emailNormalisieren(geparst.data.email);
    const hash = await bcrypt.hash(geparst.data.passwort, 10);
    try {
      const r = await db.query(
        `INSERT INTO users (email, passwort_hash, auth_provider)
         VALUES ($1, $2, 'password') RETURNING id`,
        [email, hash],
      );
      const id = r.rows[0]?.id;
      if (typeof id !== 'number') throw new Error('Benutzer ohne ID');
      const user = await userNachId(db, id);
      if (!user) throw new Error('Benutzer nicht lesbar');
      const antwort = await authAntwort(db, konfig, user, 201);
      senden(res, antwort.status, antwort.daten);
    } catch (e) {
      if (uniqueVerletzung(e)) {
        fehler(res, 'Diese E-Mail ist bereits registriert.', 409);
        return;
      }
      throw e;
    }
  }));

  app.post('/api/auth/login', authLimit, asyncRoute(async (req, res) => {
    const geparst = registerSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'E-Mail und Passwort fehlen oder sind unvollständig.');
      return;
    }
    const user = await userNachEmail(db, emailNormalisieren(geparst.data.email));
    const ok = user?.passwort_hash
      ? await bcrypt.compare(geparst.data.passwort, user.passwort_hash)
      : false;
    if (!user || !ok) {
      if (user && !user.passwort_hash) {
        fehler(res, 'Dieses Konto verwendet Garmin. Melde dich mit Garmin an oder setze ein VRTX-Passwort.', 409, 'nur_garmin');
        return;
      }
      fehler(res, 'E-Mail oder Passwort ist falsch.', 401);
      return;
    }
    const antwort = await authAntwort(db, konfig, user);
    senden(res, antwort.status, antwort.daten);
  }));

  async function appKonto(
    res: Response,
    emailRoh: string,
    tokens: string,
  ): Promise<void> {
    const email = emailNormalisieren(emailRoh);
    const vorhanden = await userNachGarminEmail(db, email);
    if (vorhanden) {
      await tokensSpeichern(db, vorhanden.id, tokens, konfig.jwtSecret);
      const antwort = await authAntwort(db, konfig, vorhanden);
      senden(res, antwort.status, antwort.daten);
      return;
    }

    const kontoMitGleicherEmail = await userNachEmail(db, email);
    if (kontoMitGleicherEmail) {
      fehler(
        res,
        'Für diese E-Mail existiert bereits ein VRTX-Konto. Melde dich mit deinem VRTX-Passwort an und verknüpfe Garmin danach in den Einstellungen.',
        409,
        'konto_verknuepfen',
      );
      return;
    }

    try {
      const r = await db.query(
        `INSERT INTO users (email, passwort_hash, auth_provider, garmin_email)
         VALUES ($1, NULL, 'garmin', $1) RETURNING id`,
        [email],
      );
      const id = r.rows[0]?.id;
      if (typeof id !== 'number') throw new Error('Benutzer ohne ID');
      await tokensSpeichern(db, id, tokens, konfig.jwtSecret);
      const user = await userNachId(db, id);
      if (!user) throw new Error('Benutzer nicht lesbar');
      const antwort = await authAntwort(db, konfig, user, 201);
      senden(res, antwort.status, antwort.daten);
    } catch (e) {
      if (uniqueVerletzung(e)) {
        fehler(res, 'Das Garmin-Konto ist bereits verknüpft. Bitte melde dich direkt an.', 409, 'konto_verknuepfen');
        return;
      }
      throw e;
    }
  }

  async function kontoVerknuepfen(
    res: Response,
    userId: number,
    emailRoh: string,
    tokens: string,
  ): Promise<void> {
    const email = emailNormalisieren(emailRoh);
    const user = await userNachId(db, userId);
    if (!user) {
      fehler(res, 'Benutzerkonto nicht gefunden.', 404);
      return;
    }
    const anderers = await userNachGarminEmail(db, email);
    if (anderers && anderers.id !== userId) {
      fehler(res, 'Dieses Garmin-Konto ist bereits mit einem anderen VRTX-Konto verknüpft.', 409, 'garmin_bereits_verknuepft');
      return;
    }
    await db.query(
      `UPDATE users SET garmin_email = $2,
       auth_provider = CASE WHEN passwort_hash IS NULL THEN 'garmin' ELSE 'garmin+password' END
       WHERE id = $1`,
      [userId, email],
    );
    await tokensSpeichern(db, userId, tokens, konfig.jwtSecret);
    const aktualisiert = await userNachId(db, userId);
    if (!aktualisiert) throw new Error('Benutzer nicht lesbar');
    const dto = await userDto(db, konfig, aktualisiert);
    senden(res, 200, { status: 'ok', user: dto });
  }

  async function ergebnisVerarbeiten(
    res: Response,
    ergebnis: LoginErgebnis,
    kontext: { art: 'app' } | { art: 'link'; userId: number },
  ): Promise<void> {
    if (ergebnis.status === 'mfa') {
      senden(res, 200, {
        status: 'mfa',
        flowId: ergebnis.flowId,
        hinweis: ergebnis.hinweis,
        mfaMethode: ergebnis.mfaMethode,
      });
      return;
    }
    if (ergebnis.status === 'fehler') {
      senden(res, 401, { status: 'fehler', meldung: ergebnis.meldung });
      return;
    }
    if (kontext.art === 'app') {
      await appKonto(res, ergebnis.email, ergebnis.tokens);
    } else {
      await kontoVerknuepfen(res, kontext.userId, ergebnis.email, ergebnis.tokens);
    }
  }

  app.post('/api/auth/garmin', authLimit, asyncRoute(async (req, res) => {
    const geparst = garminSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Garmin-E-Mail und Passwort sind nötig.');
      return;
    }
    const ergebnis = await garmin.anmelden(
      emailNormalisieren(geparst.data.email),
      geparst.data.passwort,
    );
    await ergebnisVerarbeiten(res, ergebnis, { art: 'app' });
  }));

  app.post('/api/auth/garmin/mfa', authLimit, asyncRoute(async (req, res) => {
    const geparst = mfaSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Anmeldevorgang und Bestätigungscode sind nötig.');
      return;
    }
    const ergebnis = await garmin.bestaetigeMfa(geparst.data.flowId, geparst.data.code);
    await ergebnisVerarbeiten(res, ergebnis, { art: 'app' });
  }));

  app.post('/api/garmin/login', auth, schreibLimit, asyncRoute(async (req, res) => {
    const userId = req.userId ?? 0;
    const geparst = garminSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Garmin-E-Mail und Passwort sind nötig.');
      return;
    }
    const ergebnis = await garmin.anmelden(
      emailNormalisieren(geparst.data.email),
      geparst.data.passwort,
    );
    await ergebnisVerarbeiten(res, ergebnis, { art: 'link', userId });
  }));

  app.post('/api/garmin/mfa', auth, schreibLimit, asyncRoute(async (req, res) => {
    const userId = req.userId ?? 0;
    const geparst = mfaSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Anmeldevorgang und Bestätigungscode sind nötig.');
      return;
    }
    const ergebnis = await garmin.bestaetigeMfa(geparst.data.flowId, geparst.data.code);
    await ergebnisVerarbeiten(res, ergebnis, { art: 'link', userId });
  }));

  app.get('/api/auth/me', auth, asyncRoute(async (req, res) => {
    const user = await userNachId(db, req.userId ?? 0);
    if (!user) {
      fehler(res, 'Benutzerkonto nicht gefunden.', 404);
      return;
    }
    senden(res, 200, { user: await userDto(db, konfig, user) });
  }));

  app.put('/api/profile', auth, schreibLimit, asyncRoute(async (req, res) => {
    const geparst = profilSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Profilangaben sind unvollständig oder außerhalb des gültigen Bereichs.');
      return;
    }
    const d = geparst.data;
    await db.query(
      `UPDATE users SET display_name = $2, onboarding_completed = true,
       onboarding_version = 1, profile_json = $3::jsonb WHERE id = $1`,
      [req.userId ?? 0, d.displayName, JSON.stringify(d)],
    );
    const user = await userNachId(db, req.userId ?? 0);
    if (!user) {
      fehler(res, 'Benutzerkonto nicht gefunden.', 404);
      return;
    }
    senden(res, 200, { status: 'ok', user: await userDto(db, konfig, user) });
  }));

  app.post('/api/auth/passwort', auth, authLimit, asyncRoute(async (req, res) => {
    const geparst = z.object({ passwort: z.string().min(8).max(200) }).safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Das neue Passwort benötigt mindestens acht Zeichen.');
      return;
    }
    const hash = await bcrypt.hash(geparst.data.passwort, 10);
    await db.query(
      `UPDATE users SET passwort_hash = $2,
       auth_provider = CASE WHEN garmin_email IS NOT NULL THEN 'garmin+password' ELSE 'password' END
       WHERE id = $1`,
      [req.userId ?? 0, hash],
    );
    const user = await userNachId(db, req.userId ?? 0);
    if (!user) {
      fehler(res, 'Benutzerkonto nicht gefunden.', 404);
      return;
    }
    senden(res, 200, { status: 'ok', user: await userDto(db, konfig, user) });
  }));
}
