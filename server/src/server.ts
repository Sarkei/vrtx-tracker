/**
 * VRTX Tracker Backend: Express-Server mit allen Routen.
 *
 * Aufbau bewusst schlank: ein Modul, eine Factory-Funktion für die App
 * (damit Tests die App mit Fake-DB starten können) und ein Einstieg, der
 * erst beim echten Start Pool und Hintergrundtimer erzeugt.
 */
import express, { type Request, type Response, type NextFunction } from 'express';
import bcrypt from 'bcryptjs';
import { z } from 'zod';
import { liesKonfig, type Konfig } from './config.js';
import { migration, erstellePool, type DbClient } from './db.js';
import { jwtSign, jwtVerify } from './jwt.js';
import { verschluesseln, entschluesseln } from './krypto.js';
import {
  anmelden,
  bestaetigeMfa,
  tokensGueltig,
  tagVoll,
  historieVoll,
  aktivitaeten,
  type LoginTag,
} from './garmin.js';
import { offSuche, offBarcode } from './off.js';
import { analysiereFoto } from './vision.js';
import { starteHintergrundZeitplan } from './timer.js';

type AuthRequest = Request & { userId?: number };

/* ---------------------------------------------------------------- Helfer */

function senden(res: Response, status: number, daten: unknown): void {
  res.status(status).json(daten);
}

function fehler(res: Response, meldung: string, status = 400): void {
  senden(res, status, { fehler: meldung });
}

/** Einfaches Rate-Limit für Auth- und Schreibrouten (pro IP, im Speicher). */
const rateLimit = (
  fensterMs: number,
  max: number,
): ((req: Request, res: Response, next: NextFunction) => void) => {
  const treffer = new Map<string, { n: number; reset: number }>();
  return (req, res, next) => {
    const ip = req.ip ?? 'unbekannt';
    const jetzt = Date.now();
    const eintrag = treffer.get(ip);
    if (!eintrag || eintrag.reset < jetzt) {
      treffer.set(ip, { n: 1, reset: jetzt + fensterMs });
      next();
      return;
    }
    eintrag.n += 1;
    if (eintrag.n > max) {
      fehler(res, 'Zu viele Anfragen. Bitte kurz warten.', 429);
      return;
    }
    next();
  };
};

function authMiddleware(konfig: Konfig) {
  return (req: AuthRequest, res: Response, next: NextFunction): void => {
    const kopf = req.headers.authorization;
    if (!kopf?.startsWith('Bearer ')) {
      fehler(res, 'Nicht angemeldet.', 401);
      return;
    }
    const payload = jwtVerify(kopf.slice('Bearer '.length).trim(), konfig.jwtSecret);
    if (!payload) {
      fehler(res, 'Sitzung ungültig oder abgelaufen.', 401);
      return;
    }
    req.userId = payload.sub;
    next();
  };
}

/* --------------------------------------------------------- Garmin-Speicher */

async function tokensLaden(db: DbClient, userId: number, secret: string): Promise<string | null> {
  const r = await db.query(
    'SELECT tokens_enc FROM garmin_tokens WHERE user_id = $1',
    [userId],
  );
  const enc = r.rows[0]?.tokens_enc;
  if (typeof enc !== 'string') return null;
  try {
    return entschluesseln(enc, secret);
  } catch {
    return null;
  }
}

async function tokensSpeichern(
  db: DbClient,
  userId: number,
  tokens: string,
  secret: string,
): Promise<void> {
  const enc = verschluesseln(tokens, secret);
  await db.query(
    `INSERT INTO garmin_tokens (user_id, tokens_enc, aktualisiert) VALUES ($1, $2, now())
     ON CONFLICT (user_id) DO UPDATE SET tokens_enc = $2, aktualisiert = now()`,
    [userId, enc],
  );
}

async function tagSpeichern(db: DbClient, userId: number, tag: LoginTag): Promise<void> {
  await db.query(
    `INSERT INTO garmin_tage (
       user_id, datum, daten_bis, schritte, distanz_m, etagen,
       kcal_aktiv, kcal_gesamt, kcal_ruhe, hf_ruhe, hf_min, hf_max,
       stress_avg, stress_max, body_battery_max, body_battery_min,
       spo2_tag, atem_tag, hrv, hrv_status, vo2max, fitness_alter,
       readiness, readiness_level, training_status, fitness_trend, aktualisiert
     ) VALUES (
       $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12,
       $13, $14, $15, $16, $17, $18, $19, $20, $21, $22, $23, $24, $25, $26, now()
     )
     ON CONFLICT (user_id, datum) DO UPDATE SET (
       daten_bis, schritte, distanz_m, etagen, kcal_aktiv, kcal_gesamt, kcal_ruhe,
       hf_ruhe, hf_min, hf_max, stress_avg, stress_max, body_battery_max, body_battery_min,
       spo2_tag, atem_tag, hrv, hrv_status, vo2max, fitness_alter,
       readiness, readiness_level, training_status, fitness_trend, aktualisiert
     ) = (
       EXCLUDED.daten_bis, EXCLUDED.schritte, EXCLUDED.distanz_m, EXCLUDED.etagen,
       EXCLUDED.kcal_aktiv, EXCLUDED.kcal_gesamt, EXCLUDED.kcal_ruhe,
       EXCLUDED.hf_ruhe, EXCLUDED.hf_min, EXCLUDED.hf_max,
       EXCLUDED.stress_avg, EXCLUDED.stress_max, EXCLUDED.body_battery_max, EXCLUDED.body_battery_min,
       EXCLUDED.spo2_tag, EXCLUDED.atem_tag, EXCLUDED.hrv, EXCLUDED.hrv_status,
       EXCLUDED.vo2max, EXCLUDED.fitness_alter,
       EXCLUDED.readiness, EXCLUDED.readiness_level, EXCLUDED.training_status,
       EXCLUDED.fitness_trend, now()
     )`,
    [
      userId, tag.date, tag.datenBis ?? null, tag.steps ?? null, tag.distanceMeters ?? null,
      tag.floors ?? null, tag.activeCalories ?? null, tag.totalCalories ?? null,
      tag.restingCalories ?? null, tag.restingHr ?? null, tag.minHr ?? null, tag.maxHr ?? null,
      tag.stressAvg ?? null, tag.stressMax ?? null, tag.bodyBatteryMax ?? null,
      tag.bodyBatteryMin ?? null, tag.spo2Avg ?? null, tag.respiration ?? null,
      tag.hrv ?? null, tag.hrvStatus ?? null, tag.vo2max ?? null, tag.fitnessAge ?? null,
      tag.readiness ?? null, tag.readinessLevel ?? null, tag.trainingStatus ?? null,
      tag.fitnessTrend ?? null,
    ],
  );
}

async function schlafSpeichern(db: DbClient, userId: number, tag: LoginTag): Promise<void> {
  await db.query(
    `INSERT INTO garmin_schlaf (
       user_id, datum, dauer_s, score, qualitaet, tief_s, leicht_s, rem_s, wach_s,
       schlaf_stress, schlaf_hf, spo2_nacht, atem_nacht, aktualisiert
     ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, now())
     ON CONFLICT (user_id, datum) DO UPDATE SET (
       dauer_s, score, qualitaet, tief_s, leicht_s, rem_s, wach_s,
       schlaf_stress, schlaf_hf, spo2_nacht, atem_nacht, aktualisiert
     ) = (
       EXCLUDED.dauer_s, EXCLUDED.score, EXCLUDED.qualitaet, EXCLUDED.tief_s,
       EXCLUDED.leicht_s, EXCLUDED.rem_s, EXCLUDED.wach_s, EXCLUDED.schlaf_stress,
       EXCLUDED.schlaf_hf, EXCLUDED.spo2_nacht, EXCLUDED.atem_nacht, now()
     )`,
    [
      userId, tag.date, tag.sleepSecs ?? null, tag.sleepScore ?? null, tag.sleepQuality ?? null,
      tag.deepSecs ?? null, tag.lightSecs ?? null, tag.remSecs ?? null, tag.awakeSecs ?? null,
      tag.sleepStress ?? null, tag.sleepHr ?? null, tag.spo2Night ?? null,
      tag.respirationNight ?? null,
    ],
  );
}

export async function tagAktualisieren(
  db: DbClient,
  userId: number,
  tokens: string,
  datum: string,
  secret: string,
  leicht = false,
): Promise<LoginTag> {
  const tag = await tagVoll(tokens, datum, { leicht });
  await tagSpeichern(db, userId, tag);
  await schlafSpeichern(db, userId, tag);
  return tag;
}

/* ------------------------------------------------------------------- App */

export function erstelleApp(konfig: Konfig, db: DbClient): express.Express {
  const app = express();
  app.set('trust proxy', 1);
  app.disable('x-powered-by');
  app.use(express.json({ limit: '30mb' }));

  const auth = authMiddleware(konfig);
  const authLimit = rateLimit(15 * 60_000, 30);
  const schreibLimit = rateLimit(60_000, 240);

  app.get('/api/ping', (_req, res) => {
    senden(res, 200, { ok: true, version: konfig.version, sha: konfig.sha });
  });

  /* -------------------------------------------------------------- Auth */

  const registerSchema = z.object({
    email: z.string().email().max(200),
    passwort: z.string().min(8).max(200),
  });

  app.post('/api/auth/register', authLimit, async (req, res) => {
    const geparst = registerSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'E-Mail und ein Passwort mit mindestens acht Zeichen sind nötig.');
      return;
    }
    const { email, passwort } = geparst.data;
    const hash = await bcrypt.hash(passwort, 10);
    try {
      const r = await db.query(
        'INSERT INTO users (email, passwort_hash) VALUES ($1, $2) RETURNING id',
        [email.toLowerCase(), hash],
      );
      const id = r.rows[0]?.id;
      if (typeof id !== 'number') throw new Error('ohne ID');
      senden(res, 201, { token: jwtSign(id, konfig.jwtSecret) });
    } catch (e) {
      if (String((e as { code?: string }).code) === '23505') {
        fehler(res, 'Diese E-Mail ist bereits registriert.', 409);
        return;
      }
      throw e;
    }
  });

  app.post('/api/auth/login', authLimit, async (req, res) => {
    const geparst = registerSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'E-Mail und Passwort fehlen oder sind unvollständig.');
      return;
    }
    const r = await db.query('SELECT id, passwort_hash FROM users WHERE email = $1', [
      geparst.data.email.toLowerCase(),
    ]);
    const zeile = r.rows[0] as { id: number; passwort_hash: string } | undefined;
    const ok = zeile
      ? await bcrypt.compare(geparst.data.passwort, zeile.passwort_hash)
      : false;
    if (!zeile || !ok) {
      fehler(res, 'E-Mail oder Passwort ist falsch.', 401);
      return;
    }
    senden(res, 200, { token: jwtSign(zeile.id, konfig.jwtSecret) });
  });

  /* ------------------------------------------------------------ Garmin */

  app.post('/api/garmin/login', auth, schreibLimit, async (req: AuthRequest, res) => {
    const schema = z.object({ email: z.string().email(), passwort: z.string().min(1) });
    const geparst = schema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Garmin-E-Mail und Passwort sind nötig.');
      return;
    }
    const ergebnis = await anmelden(
      req.userId ?? 0,
      geparst.data.email,
      geparst.data.passwort,
    );
    if (ergebnis.status === 'ok') {
      await tokensSpeichern(db, req.userId ?? 0, ergebnis.tokens, konfig.jwtSecret);
      senden(res, 200, { status: 'ok' });
      return;
    }
    senden(res, 200, ergebnis);
  });

  app.post('/api/garmin/mfa', auth, schreibLimit, async (req: AuthRequest, res) => {
    const schema = z.object({ code: z.string().min(4).max(10) });
    const geparst = schema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Bestätigungscode fehlt.');
      return;
    }
    const ergebnis = await bestaetigeMfa(req.userId ?? 0, geparst.data.code);
    if (ergebnis.status === 'ok') {
      await tokensSpeichern(db, req.userId ?? 0, ergebnis.tokens, konfig.jwtSecret);
      senden(res, 200, { status: 'ok' });
      return;
    }
    senden(res, 200, ergebnis);
  });

  app.post('/api/garmin/abmelden', auth, async (req: AuthRequest, res) => {
    await db.query('DELETE FROM garmin_tokens WHERE user_id = $1', [req.userId]);
    senden(res, 200, { ok: true });
  });

  app.get('/api/garmin/status', auth, async (req: AuthRequest, res) => {
    const tokens = await tokensLaden(db, req.userId ?? 0, konfig.jwtSecret);
    if (!tokens) {
      senden(res, 200, { verbunden: false });
      return;
    }
    const heute = new Date().toLocaleDateString('sv-SE', { timeZone: 'Europe/Berlin' });
    const r = await db.query(
      'SELECT daten_bis, aktualisiert FROM garmin_tage WHERE user_id = $1 AND datum = $2',
      [req.userId, heute],
    );
    senden(res, 200, {
      verbunden: true,
      datenBis: r.rows[0]?.daten_bis ?? null,
      letzteAktualisierung: r.rows[0]?.aktualisiert ?? null,
    });
  });

  app.post('/api/garmin/sync', auth, schreibLimit, async (req: AuthRequest, res) => {
    const tokens = await tokensLaden(db, req.userId ?? 0, konfig.jwtSecret);
    if (!tokens) {
      fehler(res, 'Garmin ist nicht verbunden.', 409);
      return;
    }
    const gueltig = await tokensGueltig(tokens);
    if (!gueltig) {
      fehler(res, 'Die Garmin-Sitzung ist abgelaufen. Bitte neu anmelden.', 401);
      return;
    }
    const schema = z.object({ tage: z.number().int().min(1).max(90).optional() });
    const geparst = schema.safeParse(req.body ?? {});
    const tage = geparst.success ? geparst.data.tage ?? 7 : 7;
    const reihe = await historieVoll(tokens, tage);
    for (const tag of reihe) {
      await tagSpeichern(db, req.userId ?? 0, tag);
      await schlafSpeichern(db, req.userId ?? 0, tag);
    }
    const acts = await aktivitaeten(tokens, tage);
    for (const a of acts) {
      const typObj = a.activityType as { typeKey?: unknown } | undefined;
      await db.query(
        `INSERT INTO garmin_aktivitaeten (
           user_id, garmin_id, name, typ, start_ts, dauer_s, distanz_m, kcal
         ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
         ON CONFLICT (user_id, garmin_id) DO UPDATE SET (
           name, typ, start_ts, dauer_s, distanz_m, kcal
         ) = (EXCLUDED.name, EXCLUDED.typ, EXCLUDED.start_ts, EXCLUDED.dauer_s,
              EXCLUDED.distanz_m, EXCLUDED.kcal)`,
        [
          req.userId,
          String(a.activityId ?? a.id ?? a.uuid ?? ''),
          typeof a.activityName === 'string' ? a.activityName : null,
          typeof typObj?.typeKey === 'string' ? typObj.typeKey : null,
          typeof a.startTimeLocal === 'string' ? a.startTimeLocal : null,
          typeof a.duration === 'number' ? Math.round(a.duration) : null,
          typeof a.distance === 'number' ? Math.round(a.distance) : null,
          typeof a.calories === 'number' ? Math.round(a.calories) : null,
        ],
      );
    }
    senden(res, 200, { tage: reihe.length, aktivitaeten: acts.length });
  });

  app.get('/api/garmin/tag/:datum', auth, async (req: AuthRequest, res) => {
    const datum = String(req.params.datum ?? '');
    if (!/^\d{4}-\d{2}-\d{2}$/.test(datum)) {
      fehler(res, 'Datum im Format JJJJ-MM-TT erwartet.');
      return;
    }
    const tag = await db.query(
      'SELECT * FROM garmin_tage WHERE user_id = $1 AND datum = $2',
      [req.userId, datum],
    );
    const schlaf = await db.query(
      'SELECT * FROM garmin_schlaf WHERE user_id = $1 AND datum = $2',
      [req.userId, datum],
    );
    senden(res, 200, { tag: tag.rows[0] ?? null, schlaf: schlaf.rows[0] ?? null });
  });

  app.get('/api/garmin/reihe', auth, async (req: AuthRequest, res) => {
    const von = String(req.query.von ?? '');
    const bis = String(req.query.bis ?? '');
    if (!/^\d{4}-\d{2}-\d{2}$/.test(von) || !/^\d{4}-\d{2}-\d{2}$/.test(bis)) {
      fehler(res, 'von und bis im Format JJJJ-MM-TT erwartet.');
      return;
    }
    const tage = await db.query(
      'SELECT * FROM garmin_tage WHERE user_id = $1 AND datum BETWEEN $2 AND $3 ORDER BY datum',
      [req.userId, von, bis],
    );
    const schlaf = await db.query(
      'SELECT * FROM garmin_schlaf WHERE user_id = $1 AND datum BETWEEN $2 AND $3 ORDER BY datum',
      [req.userId, von, bis],
    );
    senden(res, 200, { tage: tage.rows, schlaf: schlaf.rows });
  });

  app.get('/api/garmin/aktivitaeten', auth, async (req: AuthRequest, res) => {
    const tage = Math.min(365, Math.max(1, Number(req.query.tage ?? 30)));
    const r = await db.query(
      `SELECT * FROM garmin_aktivitaeten WHERE user_id = $1
       ORDER BY start_ts DESC LIMIT 200`,
      [req.userId],
    );
    senden(res, 200, { aktivitaeten: r.rows, fensterTage: tage });
  });

  /* --------------------------------------------------------- Ernährung */

  app.get('/api/ernaehrung/suche', auth, async (req: AuthRequest, res) => {
    const q = String(req.query.q ?? '').trim();
    if (q.length < 2) {
      senden(res, 200, { ergebnisse: [] });
      return;
    }
    const eigene = await db.query(
      `SELECT * FROM eigene_lebensmittel
       WHERE user_id = $1 AND name ILIKE '%' || $2 || '%'
       ORDER BY name LIMIT 10`,
      [req.userId, q],
    );
    let off: Awaited<ReturnType<typeof offSuche>> = [];
    try {
      off = await offSuche(q);
    } catch {
      /* OFF unerreichbar: eigene Treffer reichen. */
    }
    senden(res, 200, { eigene: eigene.rows, off });
  });

  app.get('/api/ernaehrung/barcode/:code', auth, async (req: AuthRequest, res) => {
    const code = String(req.params.code ?? '').trim();
    if (!/^\d{6,14}$/.test(code)) {
      fehler(res, 'Barcodenummer ungültig.');
      return;
    }
    const eigene = await db.query(
      'SELECT * FROM eigene_lebensmittel WHERE user_id = $1 AND barcode = $2 LIMIT 1',
      [req.userId, code],
    );
    if (eigene.rows.length) {
      senden(res, 200, { quelle: 'eigene', lebensmittel: eigene.rows[0] });
      return;
    }
    const produkt = await offBarcode(code).catch(() => null);
    if (!produkt) {
      fehler(res, 'Kein Produkt zu diesem Barcode gefunden.', 404);
      return;
    }
    senden(res, 200, { quelle: 'off', lebensmittel: produkt });
  });

  app.post('/api/ernaehrung/foto', auth, schreibLimit, async (req, res) => {
    const schema = z.object({
      bildBase64: z.string().min(100).max(20_000_000),
      hinweis: z.string().max(500).optional(),
    });
    const geparst = schema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Foto fehlt oder ist zu groß.');
      return;
    }
    if (!konfig.vision.key) {
      fehler(
        res,
        'Foto-Analyse ist auf dem Server nicht konfiguriert (VISION_API_KEY fehlt).',
        503,
      );
      return;
    }
    try {
      const ergebnis = await analysiereFoto(
        geparst.data.bildBase64,
        konfig,
        geparst.data.hinweis ?? null,
      );
      senden(res, 200, ergebnis);
    } catch (e) {
      fehler(res, e instanceof Error ? e.message : 'Foto-Analyse fehlgeschlagen.', 502);
    }
  });

  const lebensmittelSchema = z.object({
    name: z.string().min(2).max(200),
    marke: z.string().max(120).optional(),
    barcode: z.string().max(14).optional(),
    kcal100: z.number().min(0).max(2000),
    eiweiss100: z.number().min(0).max(200).optional(),
    kohlen100: z.number().min(0).max(200).optional(),
    fett100: z.number().min(0).max(200).optional(),
    portionG: z.number().min(0).max(5000).optional(),
  });

  app.post('/api/ernaehrung/lebensmittel', auth, async (req: AuthRequest, res) => {
    const geparst = lebensmittelSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Name und Kalorien je 100 g sind nötig.');
      return;
    }
    const d = geparst.data;
    const r = await db.query(
      `INSERT INTO eigene_lebensmittel (
         user_id, name, marke, barcode, kcal100, eiweiss100, kohlen100, fett100, portion_g
       ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9) RETURNING *`,
      [
        req.userId, d.name, d.marke ?? null, d.barcode ?? null, d.kcal100,
        d.eiweiss100 ?? null, d.kohlen100 ?? null, d.fett100 ?? null, d.portionG ?? null,
      ],
    );
    senden(res, 201, { lebensmittel: r.rows[0] });
  });

  app.get('/api/ernaehrung/lebensmittel', auth, async (req: AuthRequest, res) => {
    const r = await db.query(
      'SELECT * FROM eigene_lebensmittel WHERE user_id = $1 ORDER BY name LIMIT 200',
      [req.userId],
    );
    senden(res, 200, { lebensmittel: r.rows });
  });

  /* -------------------------------------------------------------- Sync */

  const trainingsSchema = z.object({
    sessions: z
      .array(
        z.object({
          clientId: z.string().min(6).max(80),
          name: z.string().min(1).max(200),
          planTag: z.string().max(60).optional(),
          startIso: z.string(),
          endIso: z.string().optional(),
          dauerS: z.number().int().min(0).optional(),
          notizen: z.string().max(4000).optional(),
          saetze: z
            .array(
              z.object({
                uebung: z.string().min(1).max(200),
                satzNr: z.number().int().min(1),
                wiederholungen: z.number().int().min(0).optional(),
                gewichtKg: z.number().min(0).optional(),
                rpe: z.number().min(0).max(10).optional(),
                dauerS: z.number().int().min(0).optional(),
                erledigt: z.boolean().optional(),
              }),
            )
            .max(400),
        }),
      )
      .max(20),
  });

  app.post('/api/sync/training', auth, schreibLimit, async (req: AuthRequest, res) => {
    const geparst = trainingsSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Trainingsdaten unvollständig oder ungültig.');
      return;
    }
    let gespeichert = 0;
    for (const s of geparst.data.sessions) {
      const r = await db.query(
        `INSERT INTO trainings_sess (
           user_id, client_id, name, plan_tag, start_ts, end_ts, dauer_s, notizen
         ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
         ON CONFLICT (client_id) DO UPDATE SET (
           name, plan_tag, end_ts, dauer_s, notizen
         ) = (EXCLUDED.name, EXCLUDED.plan_tag, EXCLUDED.end_ts, EXCLUDED.dauer_s, EXCLUDED.notizen)
         RETURNING id`,
        [
          req.userId, s.clientId, s.name, s.planTag ?? null, s.startIso,
          s.endIso ?? null, s.dauerS ?? null, s.notizen ?? null,
        ],
      );
      const sessId = r.rows[0]?.id;
      if (typeof sessId !== 'number') continue;
      if (s.saetze.length) {
        await db.query('DELETE FROM trainings_saetze WHERE sess_id = $1', [sessId]);
        for (const satz of s.saetze) {
          await db.query(
            `INSERT INTO trainings_saetze (
               sess_id, uebung, satz_nr, wiederholungen, gewicht_kg, rpe, dauer_s, erledigt
             ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
            [
              sessId, satz.uebung, satz.satzNr, satz.wiederholungen ?? null,
              satz.gewichtKg ?? null, satz.rpe ?? null, satz.dauerS ?? null,
              satz.erledigt ?? null,
            ],
          );
        }
      }
      gespeichert += 1;
    }
    senden(res, 200, { gespeichert });
  });

  const cardioSchema = z.object({
    aktivitaeten: z
      .array(
        z.object({
          clientId: z.string().min(6).max(80),
          typ: z.enum(['laufen', 'radfahren', 'wandern', 'sonstiges']),
          startIso: z.string(),
          dauerS: z.number().int().min(0),
          distanzM: z.number().min(0),
          kcal: z.number().int().min(0).optional(),
          hfAvg: z.number().int().min(0).optional(),
          hfMax: z.number().int().min(0).optional(),
          notizen: z.string().max(4000).optional(),
          track: z.array(z.tuple([z.number(), z.number(), z.number().optional()])).max(20000),
        }),
      )
      .max(20),
  });

  app.post('/api/sync/cardio', auth, schreibLimit, async (req: AuthRequest, res) => {
    const geparst = cardioSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Cardio-Daten unvollständig oder ungültig.');
      return;
    }
    let gespeichert = 0;
    for (const a of geparst.data.aktivitaeten) {
      await db.query(
        `INSERT INTO cardio_aktivitaeten (
           user_id, client_id, typ, start_ts, dauer_s, distanz_m, kcal, hf_avg, hf_max, notizen, track
         ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
         ON CONFLICT (client_id) DO UPDATE SET (
           typ, dauer_s, distanz_m, kcal, hf_avg, hf_max, notizen, track
         ) = (EXCLUDED.typ, EXCLUDED.dauer_s, EXCLUDED.distanz_m, EXCLUDED.kcal,
              EXCLUDED.hf_avg, EXCLUDED.hf_max, EXCLUDED.notizen, EXCLUDED.track)`,
        [
          req.userId, a.clientId, a.typ, a.startIso, a.dauerS, a.distanzM,
          a.kcal ?? null, a.hfAvg ?? null, a.hfMax ?? null, a.notizen ?? null,
          JSON.stringify(a.track),
        ],
      );
      gespeichert += 1;
    }
    senden(res, 200, { gespeichert });
  });

  const ernahrungSchema = z.object({
    eintraege: z
      .array(
        z.object({
          clientId: z.string().min(6).max(80),
          datum: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
          mahlzeit: z.enum(['fruehstueck', 'mittag', 'abend', 'snack']),
          name: z.string().min(1).max(200),
          gramm: z.number().min(0).optional(),
          kcal: z.number().min(0),
          eiweiss: z.number().min(0).optional(),
          kohlenhydrate: z.number().min(0).optional(),
          fett: z.number().min(0).optional(),
        }),
      )
      .max(100),
  });

  app.post('/api/sync/ernaehrung', auth, schreibLimit, async (req: AuthRequest, res) => {
    const geparst = ernahrungSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Ernährungseinträge unvollständig oder ungültig.');
      return;
    }
    let gespeichert = 0;
    for (const e of geparst.data.eintraege) {
      await db.query(
        `INSERT INTO tagebuch (
           user_id, client_id, datum, mahlzeit, name, gramm, kcal, eiweiss, kohlenhydrate, fett
         ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
         ON CONFLICT (client_id) DO UPDATE SET (
           gramm, kcal, eiweiss, kohlenhydrate, fett
         ) = (EXCLUDED.gramm, EXCLUDED.kcal, EXCLUDED.eiweiss, EXCLUDED.kohlenhydrate, EXCLUDED.fett)`,
        [
          req.userId, e.clientId, e.datum, e.mahlzeit, e.name, e.gramm ?? null,
          e.kcal, e.eiweiss ?? null, e.kohlenhydrate ?? null, e.fett ?? null,
        ],
      );
      gespeichert += 1;
    }
    senden(res, 200, { gespeichert });
  });

  const koerperSchema = z.object({
    datum: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
    gewichtKg: z.number().min(20).max(400).optional(),
    wasserMl: z.number().int().min(0).max(20000).optional(),
  });

  app.post('/api/koerper', auth, schreibLimit, async (req: AuthRequest, res) => {
    const geparst = koerperSchema.safeParse(req.body);
    if (!geparst.success || (!geparst.data.gewichtKg && !geparst.data.wasserMl)) {
      fehler(res, 'Gewicht oder Wasser fehlt.');
      return;
    }
    await db.query(
      `INSERT INTO koerper (user_id, datum, gewicht_kg, wasser_ml, aktualisiert)
       VALUES ($1, $2, $3, $4, now())
       ON CONFLICT (user_id, datum) DO UPDATE SET (
         gewicht_kg, wasser_ml, aktualisiert
       ) = (
         COALESCE(EXCLUDED.gewicht_kg, koerper.gewicht_kg),
         COALESCE(EXCLUDED.wasser_ml, koerper.wasser_ml),
         now()
       )`,
      [req.userId, geparst.data.datum, geparst.data.gewichtKg ?? null, geparst.data.wasserMl ?? null],
    );
    senden(res, 200, { ok: true });
  });

  /* ------------------------------------------------- Fehlerbehandlung */

  app.use((_req, res) => {
    senden(res, 404, { fehler: 'Endpunkt nicht gefunden.' });
  });

  app.use((e: unknown, _req: Request, res: Response, _next: NextFunction) => {
    console.error('[server]', e instanceof Error ? e.stack ?? e.message : e);
    if (res.headersSent) return;
    senden(res, 500, { fehler: 'Interner Serverfehler.' });
  });

  return app;
}

/* ------------------------------------------------------------- Einstieg */

export async function starteServer(): Promise<{ app: express.Express; port: number }> {
  const konfig = liesKonfig();
  const pool = erstellePool();
  await migration(pool);
  await starteHintergrundZeitplan(konfig, pool);
  const app = erstelleApp(konfig, pool);
  const server = app.listen(konfig.port);
  await new Promise<void>((erfuellung) => {
    server.once('listening', () => erfuellung());
  });
  const adresse = server.address();
  const port = typeof adresse === 'object' && adresse ? adresse.port : konfig.port;
  console.log(`[server] VRTX Tracker Backend ${konfig.version} (${konfig.sha}) auf Port ${port}`);
  return { app, port };
}

/* Startet nur als Hauptprogramm: Quelldatei (tsx) oder esbuild-Bundle. */
const haupt = process.argv[1] ?? '';
if (haupt.endsWith('server.ts') || haupt.endsWith('server.js')) {
  void starteServer();
}
