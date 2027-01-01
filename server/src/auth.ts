import type { Express, NextFunction, Request, RequestHandler, Response } from 'express';
import bcrypt from 'bcryptjs';
import { z } from 'zod';
import type { Konfig } from './config.js';
import { inTransaktion, type DbClient } from './db.js';
import { jwtSign } from './jwt.js';
import {
  refreshTokenAusstellen,
  refreshTokenRotieren,
  refreshTokenWiderrufen,
  refreshTokensAlleWiderrufen,
} from './refresh-tokens.js';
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
  token_version: number | null;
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
  onboarding_completed, onboarding_version, profile_json, garmin_email, token_version`;

/**
 * Erhöht die Token-Version eines Nutzers und gibt die neue Version zurück
 * (F6). Damit werden alle bisher ausgestellten Access-Tokens ungültig
 * (Prüfung in der Auth-Middleware gegen `users.token_version`).
 * Wiederverwendbar: überall dort aufrufen, wo ein Passwort gesetzt oder
 * geändert wird oder Sitzungen zwangsweise enden sollen.
 */
export async function tokenVersionErhoehen(db: DbClient, userId: number): Promise<number> {
  const r = await db.query(
    `UPDATE users SET token_version = token_version + 1 WHERE id = $1 RETURNING token_version`,
    [userId],
  );
  const version = r.rows[0]?.token_version;
  return typeof version === 'number' ? version : 0;
}

/**
 * Paket 5 (Konto-Löschung): Kindtabellen ohne eigene `user_id`-Spalte.
 * Sie hängen per FK mit ON DELETE CASCADE an einer Nutzertabelle
 * (siehe db.ts) und werden vor ihren Eltern explizit geleert.
 */
const KONTO_KINDTABELLEN: Array<{ tabelle: string; fk: string; eltern: string }> = [
  { tabelle: 'trainings_saetze', fk: 'sess_id', eltern: 'trainings_sess' },
  { tabelle: 'training_vorlagen_uebungen', fk: 'vorlage_id', eltern: 'training_vorlagen' },
  { tabelle: 'mahlzeiten_vorlagen_items', fk: 'vorlage_id', eltern: 'mahlzeiten_vorlagen' },
  { tabelle: 'tages_vorlagen_items', fk: 'vorlage_id', eltern: 'tages_vorlagen' },
];

/**
 * Paket 5: Alle Tabellen mit `user_id`-Spalte (Schema in db.ts, jede mit
 * ON DELETE CASCADE auf users). Die explizite Liste statt reiner
 * Cascade-Verlass: Die Löschung ist so in einer Transaktion prüfbar und
 * bleibt vollständig, falls je eine Tabelle ohne Cascade dazukommt.
 * Die Nutzerzeile selbst wird zuletzt gelöscht.
 */
const KONTO_NUTZERTABELLEN: string[] = [
  'refresh_tokens',
  'garmin_tokens',
  'garmin_tage',
  'garmin_schlaf',
  'garmin_aktivitaeten',
  'garmin_sync_status',
  'garmin_write_jobs',
  'eigene_lebensmittel',
  'tagebuch',
  'trainings_sess',
  'cardio_aktivitaeten',
  'koerper',
  'koerper_umfaenge',
  'training_vorlagen',
  'mahlzeiten_vorlagen',
  'tages_vorlagen',
  'supplements',
  'supplement_logs',
  'verletzungen',
  'cardio_plaene',
  'cardio_routen',
  'readiness_checks',
  'sync_tombstones',
];

/**
 * Löscht sämtliche Daten eines Nutzers inklusive der Nutzerzeile.
 * Muss innerhalb einer Transaktion aufgerufen werden (siehe
 * DELETE /api/konto): Entweder verschwindet alles oder nichts.
 * Die Tabellennamen sind feste Konstanten dieses Moduls, keine Eingabe.
 */
export async function kontoDatenLoeschen(db: DbClient, userId: number): Promise<void> {
  for (const kind of KONTO_KINDTABELLEN) {
    await db.query(
      `DELETE FROM ${kind.tabelle}
       WHERE ${kind.fk} IN (SELECT id FROM ${kind.eltern} WHERE user_id = $1)`,
      [userId],
    );
  }
  for (const tabelle of KONTO_NUTZERTABELLEN) {
    await db.query(`DELETE FROM ${tabelle} WHERE user_id = $1`, [userId]);
  }
  await db.query('DELETE FROM users WHERE id = $1', [userId]);
}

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
  const tokens = await tokensLaden(db, user.id, konfig.jwtSecret, konfig.encryptionKey);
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
  // F6: Access-Token trägt die aktuelle Token-Version; zusätzlich wird ein
  // rotierendes Refresh-Token ausgegeben (serverseitig nur als Hash
  // gespeichert, siehe refresh-tokens.ts). Die bisherige App ignoriert das
  // neue Feld `refreshToken` einfach — sie nutzt weiter nur `token`.
  return {
    status,
    daten: {
      status: 'ok',
      token: jwtSign(user.id, konfig.jwtSecret, undefined, user.token_version ?? 0),
      refreshToken: await refreshTokenAusstellen(db, user.id),
      user: await userDto(db, konfig, user),
    },
  };
}

/**
 * F13: Fester Dummy-Hash für den Login-Timing-Ausgleich. Er wurde einmalig
 * aus einer Zufallszeichenkette erzeugt (Klartext nirgends gespeichert und
 * unbekannt), Kostenfaktor 10 wie bei echten Passwort-Hashes
 * (`bcrypt.hash(..., 10)` bei der Registrierung). Existiert ein Konto
 * nicht oder hat es keinen Passwort-Hash, läuft der bcrypt-Vergleich
 * gegen diesen Hash, damit die Antwortzeit nicht verrät, ob die
 * E-Mail bekannt ist (Login-Enumeration über einen Timing-Seitenkanal).
 */
export const DUMMY_PASSWORT_HASH =
  '$2b$10$WYzFdKjYubUylHv3JHF55OOxB2xrCIk9pTezSOVM5Y5FQlGABbDAe';

/**
 * F13: Vergleicht ein Passwort immer per bcrypt — ohne vorhandenen Hash
 * gegen den Dummy-Hash. Das Ergebnis ist ohne echten Hash immer `false`;
 * der Vergleich findet trotzdem statt (Timing), sein Ausgang wird dann
 * verworfen.
 */
export async function passwortVergleichen(
  passwort: string,
  hash: string | null | undefined,
): Promise<boolean> {
  const ok = await bcrypt.compare(passwort, hash ?? DUMMY_PASSWORT_HASH);
  return hash ? ok : false;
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

const refreshSchema = z.object({
  refreshToken: z.string().min(20).max(200),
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
        // F13-Entscheidung: Das 409 bei bereits registrierter E-Mail
        // bleibt bewusst bestehen. Die App (lib/ui/auth/
        // anmeldung_screen.dart) zeigt die Server-Fehlermeldung direkt
        // an und erwartet bei Erfolg eine Token-Antwort
        // (authAntwortUebernehmen); eine neutrale „Wenn das Konto
        // existiert …“-Antwort ohne Token würde diesen Ablauf brechen
        // und echte Nutzer ohne Rückmeldung hängen lassen. Der
        // Timing-Seitenkanal ist hier ohnehin weitgehend geschlossen:
        // Der bcrypt-Hash wird oben VOR dem Insert berechnet, sodass
        // der Konflikt-Pfad dieselbe teure Operation durchläuft wie
        // eine erfolgreiche Registrierung. Der Hauptgewinn von F13
        // liegt deshalb im Login (Dummy-Vergleich, siehe unten).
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
    // F13: Der bcrypt-Vergleich läuft in jedem Fall (bei unbekannter
    // E-Mail oder fehlendem Hash gegen den Dummy-Hash), und unbekannte
    // E-Mail und falsches Passwort antworten identisch generisch
    // (401, „E-Mail oder Passwort ist falsch.“) — kein Timing- und kein
    // Antwort-Orakel. Der Garmin-Sonderfall darunter bleibt bestehen:
    // Er greift nur, wenn ein Konto nachweislich keinen Passwort-Hash
    // hat, und die App zeigt die Meldung lediglich als Hinweistext an;
    // sein Timing ist durch den Dummy-Vergleich angeglichen.
    const ok = await passwortVergleichen(geparst.data.passwort, user?.passwort_hash);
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

  // F6: Rotation — das vorgelegte Refresh-Token wird widerrufen, ein neues
  // Paar aus Access- und Refresh-Token ausgegeben. Wiederverwendung eines
  // bereits rotierten Tokens widerruft alle Refresh-Tokens des Nutzers.
  app.post('/api/auth/refresh', authLimit, asyncRoute(async (req, res) => {
    const geparst = refreshSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Refresh-Token fehlt oder ist ungültig.', 401);
      return;
    }
    const ergebnis = await refreshTokenRotieren(db, geparst.data.refreshToken);
    if (ergebnis.status !== 'ok') {
      fehler(res, 'Sitzung ungültig oder abgelaufen. Bitte neu anmelden.', 401);
      return;
    }
    const user = await userNachId(db, ergebnis.userId);
    if (!user) {
      fehler(res, 'Benutzerkonto nicht gefunden.', 401);
      return;
    }
    senden(res, 200, {
      status: 'ok',
      token: jwtSign(user.id, konfig.jwtSecret, undefined, user.token_version ?? 0),
      refreshToken: ergebnis.neuesToken,
      user: await userDto(db, konfig, user),
    });
  }));

  // F6: Logout widerruft das vorgelegte Refresh-Token. Antwort ist immer
  // 200 — der Endpunkt verrät nicht, ob das Token existierte.
  app.post('/api/auth/logout', authLimit, asyncRoute(async (req, res) => {
    const geparst = refreshSchema.safeParse(req.body);
    if (geparst.success) {
      await refreshTokenWiderrufen(db, geparst.data.refreshToken);
    }
    senden(res, 200, { status: 'ok' });
  }));

  async function appKonto(
    res: Response,
    emailRoh: string,
    tokens: string,
  ): Promise<void> {
    const email = emailNormalisieren(emailRoh);
    const vorhanden = await userNachGarminEmail(db, email);
    if (vorhanden) {
      await tokensSpeichern(db, vorhanden.id, tokens, konfig.jwtSecret, konfig.encryptionKey);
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
      await tokensSpeichern(db, id, tokens, konfig.jwtSecret, konfig.encryptionKey);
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
    await tokensSpeichern(db, userId, tokens, konfig.jwtSecret, konfig.encryptionKey);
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
    const geparst = z.object({
      passwort: z.string().min(8).max(200),
      aktuellesPasswort: z.string().min(1).max(200).optional(),
    }).safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Das neue Passwort benötigt mindestens acht Zeichen.');
      return;
    }
    // Paket 5: Hat das Konto bereits ein Passwort, ist dessen Kenntnis
    // Pflicht — ein gestohlenes Access-Token allein darf keinen
    // Passwortwechsel (und damit eine Kontoübernahme) ermöglichen.
    // Falsches oder fehlendes aktuelles Passwort → 401, nichts ändert
    // sich (Hash und Token-Version bleiben). Nur Konten ohne Passwort
    // (reiner Garmin-Login) setzen hier ihr erstes Passwort ohne Prüfung.
    const bisher = await userNachId(db, req.userId ?? 0);
    if (!bisher) {
      fehler(res, 'Benutzerkonto nicht gefunden.', 404);
      return;
    }
    if (bisher.passwort_hash) {
      const aktuellOk = geparst.data.aktuellesPasswort
        ? await bcrypt.compare(geparst.data.aktuellesPasswort, bisher.passwort_hash)
        : false;
      if (!aktuellOk) {
        fehler(res, 'Das aktuelle Passwort ist falsch.', 401);
        return;
      }
    }
    const hash = await bcrypt.hash(geparst.data.passwort, 10);
    await db.query(
      `UPDATE users SET passwort_hash = $2,
       auth_provider = CASE WHEN garmin_email IS NOT NULL THEN 'garmin+password' ELSE 'password' END
       WHERE id = $1`,
      [req.userId ?? 0, hash],
    );
    // F6: Passwortwechsel entwertet alle bisherigen Sitzungen — Token-
    // Version erhöhen (alte Access-Tokens werden ungültig) und alle
    // Refresh-Tokens widerrufen. Die Antwort enthält ein frisches
    // Token-Paar, damit die aktuelle Sitzung nahtlos weiterlaufen kann.
    await tokenVersionErhoehen(db, req.userId ?? 0);
    await refreshTokensAlleWiderrufen(db, req.userId ?? 0);
    const user = await userNachId(db, req.userId ?? 0);
    if (!user) {
      fehler(res, 'Benutzerkonto nicht gefunden.', 404);
      return;
    }
    const antwort = await authAntwort(db, konfig, user);
    senden(res, 200, antwort.daten);
  }));

  // Paket 5: Konto endgültig löschen (Gegenstück zu GET /api/konto/export
  // in pull-export.ts). Die Passwort-Bestätigung im Body ist Pflicht:
  // Ein gestohlenes Access-Token allein darf kein Konto löschen.
  // Fehlendes Passwort → 400, falsches → 401, in beiden Fällen wird
  // nichts gelöscht. Konten ohne eigenes Passwort (reiner Garmin-Login)
  // können sich nicht bestätigen → 401; sie müssen zuerst über
  // POST /api/auth/passwort ein VRTX-Passwort setzen.
  // Nach Erfolg sind Login unmöglich und alle alten Tokens ungültig
  // (Nutzerzeile weg → Auth-Middleware und Refresh finden nichts mehr).
  app.delete('/api/konto', auth, authLimit, asyncRoute(async (req, res) => {
    const geparst = z.object({
      passwort: z.string().min(1).max(200),
    }).safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Zur Konto-Löschung ist die Passwort-Bestätigung nötig.');
      return;
    }
    const user = await userNachId(db, req.userId ?? 0);
    if (!user) {
      fehler(res, 'Benutzerkonto nicht gefunden.', 404);
      return;
    }
    const ok = user.passwort_hash
      ? await bcrypt.compare(geparst.data.passwort, user.passwort_hash)
      : false;
    if (!ok) {
      fehler(res, 'Passwort ist falsch. Das Konto wurde nicht gelöscht.', 401);
      return;
    }
    const userId = user.id;
    await inTransaktion(db, async (tx) => {
      await kontoDatenLoeschen(tx, userId);
    });
    senden(res, 200, { status: 'ok' });
  }));
}
