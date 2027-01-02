/**
 * VRTX Tracker Backend: Express-Server mit allen Routen.
 *
 * Aufbau bewusst schlank: ein Modul, eine Factory-Funktion für die App
 * (damit Tests die App mit Fake-DB starten können) und ein Einstieg, der
 * erst beim echten Start Pool und Hintergrundtimer erzeugt.
 */
import express, { type Request, type Response, type NextFunction } from 'express';
import { z } from 'zod';
import { liesKonfig, type Konfig } from './config.js';
import { migration, erstellePool, type DbClient } from './db.js';
import { jwtVerify } from './jwt.js';
import {
  standardGarminDienste,
  ymdVorTagen,
  zahl,
  type GarminDienste,
  type GarminEndpunktReport,
} from './garmin.js';
import {
  aktivitaetSpeichern,
  schlafSpeichern,
  syncStatusSpeichern,
  tagSpeichern,
  tokensLaden,
  tokensSpeichern,
} from './garmin-store.js';
import { tagWirdUebersprungen } from './garmin-sync-fenster.js';
import { registriereAuthUndProfil, asyncRoute } from './auth.js';
import { offSuche, offBarcode } from './off.js';
import {
  ERLAUBTE_BILD_MIME_TYPES,
  analysiereFoto,
  analysiereKfaFoto,
  pruefeBildBase64,
  type BildMimeType,
} from './vision.js';
import {
  garminAktivitaetDetailsLaden,
  garminAktivitaetenLaden,
  gueltigeGarminAktivitaetenId,
} from './garmin-aktivitaeten.js';
import { starteHintergrundZeitplan } from './timer.js';
import { registriereSyncV2 } from './sync-v2.js';
import { pruefeSyncKonflikt } from './sync-konflikt.js';
import { registriereSync21 } from './sync-21.js';
import { registrierePullUndExport } from './pull-export.js';
import { registriereRouting } from './routing.js';
import { registriereStrava } from './strava.js';
import {
  registriereErnaehrungKi,
  type ErnaehrungKiAbhaengigkeiten,
} from './text-ai.js';
import { jobEinreihen, verarbeiteUserJobs, writebackUebersicht } from './garmin-write.js';

type AuthRequest = Request & { userId?: number };

/* ---------------------------------------------------------------- Helfer */

function senden(res: Response, status: number, daten: unknown): void {
  res.status(status).json(daten);
}

function fehler(res: Response, meldung: string, status = 400): void {
  senden(res, status, { fehler: meldung });
}

/**
 * Einfaches Rate-Limit für Auth- und Schreibrouten (im Speicher).
 * Standardmäßig zählt es pro IP; über `schluessel` kann stattdessen ein
 * anderer Zähler-Schlüssel verwendet werden (F12: pro Nutzer), ohne dass
 * ein zweiter Mechanismus nötig wird.
 */
const rateLimit = (
  fensterMs: number,
  max: number,
  schluessel: (req: Request) => string = (req) => req.ip ?? 'unbekannt',
): ((req: Request, res: Response, next: NextFunction) => void) => {
  const treffer = new Map<string, { n: number; reset: number }>();
  return (req, res, next) => {
    const ip = schluessel(req);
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

/**
 * Zentrale Auth-Prüfung (F6): Signatur/Ablauf des JWT plus Token-Version
 * gegen die Datenbank. Die Version im Token (Claim `tv`, Bestandstokens
 * ohne Claim zählen als 0) muss der aktuellen `users.token_version`
 * entsprechen — ein Passwortwechsel erhöht die Version und entwertet
 * damit alle zuvor ausgestellten Access-Tokens, ohne dass eine
 * Sperrliste nötig wäre.
 */
function authMiddleware(konfig: Konfig, db: DbClient) {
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
    void (async (): Promise<void> => {
      const r = await db.query(
        'SELECT token_version FROM users WHERE id = $1',
        [payload.sub],
      );
      const version = r.rows[0]?.token_version;
      if (typeof version !== 'number' || version !== payload.tv) {
        fehler(res, 'Sitzung ungültig oder abgelaufen.', 401);
        return;
      }
      req.userId = payload.sub;
      next();
    })().catch(next);
  };
}

/* ------------------------------------------------------------------- App */

export function erstelleApp(
  konfig: Konfig,
  db: DbClient,
  garmin: GarminDienste = standardGarminDienste,
  routingFetch: typeof fetch = fetch,
  kiFetch: typeof fetch = fetch,
  kiAbhaengigkeiten: ErnaehrungKiAbhaengigkeiten = {},
  stravaFetch: typeof fetch = fetch,
): express.Express {
  const app = express();
  app.set('trust proxy', 1);
  app.disable('x-powered-by');
  app.use(express.json({ limit: '30mb' }));

  const auth = authMiddleware(konfig, db);
  const authLimit = rateLimit(15 * 60_000, 30);
  const schreibLimit = rateLimit(60_000, 240);
  const routingLimit = rateLimit(60_000, 30);
  const kiLimit = rateLimit(60_000, 20);
  // F12: Vision-Routen verursachen pro Aufruf echte Modellkosten, deshalb
  // ein eigenes, engeres Limit von 10/min — doppelt gezählt: pro IP UND
  // pro Nutzer (userId setzt die vorgeschaltete Auth-Middleware). Beide
  // Zähler laufen auf beiden Vision-Routen gemeinsam, damit das Budget
  // nicht durch Wechsel zwischen Foto- und KFA-Route verdoppelt wird.
  const visionLimitIp = rateLimit(60_000, 10);
  const visionLimitNutzer = rateLimit(60_000, 10, (req) => {
    const userId = (req as AuthRequest).userId;
    return userId != null ? `user-${userId}` : (req.ip ?? 'unbekannt');
  });

  app.get('/api/ping', (_req, res) => {
    senden(res, 200, { ok: true, version: konfig.version, sha: konfig.sha });
  });

  registriereAuthUndProfil({
    app,
    konfig,
    db,
    auth,
    authLimit,
    schreibLimit,
    garmin,
  });

  /* ------------------------------------------------------------ Garmin */

  app.post('/api/garmin/abmelden', auth, asyncRoute(async (req: AuthRequest, res) => {
    await db.query('DELETE FROM garmin_tokens WHERE user_id = $1', [req.userId]);
    await db.query('DELETE FROM garmin_sync_status WHERE user_id = $1', [req.userId]);
    senden(res, 200, { ok: true });
  }));

  app.get('/api/garmin/status', auth, asyncRoute(async (req: AuthRequest, res) => {
    const userId = req.userId ?? 0;
    const tokens = await tokensLaden(db, userId, konfig.jwtSecret, konfig.encryptionKey);
    if (!tokens) {
      senden(res, 200, { verbunden: false });
      return;
    }
    const heute = ymdVorTagen(0);
    const r = await db.query(
      'SELECT daten_bis, aktualisiert FROM garmin_tage WHERE user_id = $1 AND datum = $2',
      [userId, heute],
    );
    const status = await db.query(
      `SELECT last_run, last_success, report, fehler
       FROM garmin_sync_status WHERE user_id = $1`,
      [userId],
    );
    const sync = status.rows[0];
    senden(res, 200, {
      verbunden: true,
      datenBis: r.rows[0]?.daten_bis ?? null,
      letzteAktualisierung: r.rows[0]?.aktualisiert ?? null,
      letzterSync: sync?.last_run ?? null,
      letzterErfolg: sync?.last_success ?? null,
      bericht: Array.isArray(sync?.report) ? sync.report : [],
      syncFehler: sync?.fehler ?? null,
    });
  }));


  app.get('/api/garmin/profil-vorschau', auth, schreibLimit, asyncRoute(async (req: AuthRequest, res) => {
    const userId = req.userId ?? 0;
    try {
      let tokens = await tokensLaden(db, userId, konfig.jwtSecret, konfig.encryptionKey);
      if (!tokens) {
        fehler(res, 'Garmin ist nicht verbunden.', 409);
        return;
      }
      const refreshSpeichern = async (neu: string): Promise<void> => {
        tokens = neu;
        await tokensSpeichern(db, userId, neu, konfig.jwtSecret, konfig.encryptionKey);
      };
      const gueltig = await garmin.tokensGueltig(tokens, refreshSpeichern);
      if (!gueltig) {
        fehler(res, 'Die Garmin-Sitzung ist abgelaufen. Bitte neu anmelden.', 401);
        return;
      }
      const ergebnis = await garmin.profilVorschau(tokens, refreshSpeichern);
      senden(res, 200, { status: 'ok', ...ergebnis });
    } catch {
      fehler(res, 'Die Garmin-Profilvorschau ist derzeit nicht verfügbar.', 502);
    }
  }));

  app.post('/api/garmin/sync', auth, schreibLimit, asyncRoute(async (req: AuthRequest, res) => {
    const userId = req.userId ?? 0;
    const schema = z.object({ tage: z.number().int().min(1).max(365).optional() });
    const geparst = schema.safeParse(req.body ?? {});
    if (!geparst.success) {
      fehler(res, 'tage muss eine ganze Zahl zwischen 1 und 365 sein.');
      return;
    }
    const tage = geparst.data.tage ?? 7;
    let tokens = await tokensLaden(db, userId, konfig.jwtSecret, konfig.encryptionKey);
    if (!tokens) {
      fehler(res, 'Garmin ist nicht verbunden.', 409);
      return;
    }
    const refreshSpeichern = async (neu: string): Promise<void> => {
      tokens = neu;
      await tokensSpeichern(db, userId, neu, konfig.jwtSecret, konfig.encryptionKey);
    };
    const gueltig = await garmin.tokensGueltig(tokens, refreshSpeichern);
    if (!gueltig) {
      await syncStatusSpeichern(db, userId, [{
        endpunkt: 'Garmin-Sitzung',
        ok: false,
        fehler: 'Sitzung abgelaufen. Bitte Garmin neu anmelden.',
      }], 'Garmin-Sitzung abgelaufen.');
      fehler(res, 'Die Garmin-Sitzung ist abgelaufen. Bitte neu anmelden.', 401);
      return;
    }

    const berichte: GarminEndpunktReport[] = [];
    const heute = ymdVorTagen(0);
    const aufgrund = new Set<string>();
    for (let i = 0; i < tage; i += 1) aufgrund.add(ymdVorTagen(i));
    const bestand = await db.query(
      `SELECT to_char(datum, 'YYYY-MM-DD') AS datum, aktualisiert
       FROM garmin_tage
       WHERE user_id = $1 AND datum BETWEEN $2 AND $3`,
      [userId, ymdVorTagen(tage - 1), heute],
    );
    for (const zeile of bestand.rows) {
      const datum = String(zeile.datum ?? '').slice(0, 10);
      const zeit = Date.parse(String(zeile.aktualisiert ?? ''));
      if (tagWirdUebersprungen(datum, zeit, Date.now(), heute, ymdVorTagen(1))) {
        aufgrund.delete(datum);
      }
    }

    const angefragteTage = aufgrund.size;
    const reihe = await garmin.historieVoll(tokens, tage, refreshSpeichern, aufgrund);
    for (const tag of reihe) {
      await tagSpeichern(db, userId, tag);
      await schlafSpeichern(db, userId, tag);
      for (const bericht of tag.berichte ?? []) {
        berichte.push({ ...bericht, datum: bericht.datum ?? tag.date });
      }
    }

    const bestandRes = await db.query(
      `SELECT count(*)::int AS n, to_char(min(datum), 'YYYY-MM-DD') AS von FROM garmin_tage WHERE user_id = $1`,
      [userId],
    );

    const aktionsErgebnis = await garmin.aktivitaeten(tokens, tage, refreshSpeichern);
    berichte.push(...aktionsErgebnis.berichte);
    const mitDetails = await db.query(
      `SELECT garmin_id FROM garmin_aktivitaeten
       WHERE user_id = $1 AND details IS NOT NULL`,
      [userId],
    );
    const vorhandeneDetails = new Set(mitDetails.rows.map((zeile) => String(zeile.garmin_id)));
    let detailBudget = 5;
    let gespeicherteAktivitaeten = 0;
    for (const a of aktionsErgebnis.aktivitaeten) {
      const id = String(a.activityId ?? a.id ?? a.uuid ?? '').trim();
      if (!id) continue;
      let details: Record<string, unknown> | null = null;
      if (!vorhandeneDetails.has(id) && detailBudget > 0) {
        detailBudget -= 1;
        const detailErgebnis = await garmin.aktivitaetDetails(tokens, id, refreshSpeichern);
        details = detailErgebnis.details;
        berichte.push(detailErgebnis.bericht);
      }
      const summary = (a.summaryDTO ?? {}) as Record<string, unknown>;
      const typObj = (a.activityType ?? a.activityTypeDTO ?? {}) as { typeKey?: unknown };
      const hfAvg = zahl(a.averageHeartRate) ?? zahl(summary.averageHeartRate);
      const hfMax = zahl(a.maxHeartRate) ?? zahl(summary.maxHeartRate);
      const dauer = zahl(a.duration) ?? zahl(summary.duration);
      const distanz = zahl(a.distance) ?? zahl(summary.distance);
      const kcal = zahl(a.calories) ?? zahl(summary.calories);
      await aktivitaetSpeichern(db, userId, {
        id,
        name: typeof a.activityName === 'string' ? a.activityName : null,
        typ: typeof typObj.typeKey === 'string' ? typObj.typeKey : null,
        startTs: typeof a.startTimeGMT === 'string'
          ? a.startTimeGMT
          : typeof a.startTimeLocal === 'string' ? a.startTimeLocal : null,
        dauerS: dauer == null ? null : Math.round(dauer),
        distanzM: distanz == null ? null : Math.round(distanz),
        kcal: kcal == null ? null : Math.round(kcal),
        hfAvg: hfAvg == null ? null : Math.round(hfAvg),
        hfMax: hfMax == null ? null : Math.round(hfMax),
        details,
      });
      gespeicherteAktivitaeten += 1;
    }

    const fehlerhafte = berichte.filter((bericht) => !bericht.ok);
    const syncFehler = fehlerhafte.length > 0
      ? fehlerhafte.length + ' Garmin-Endpunkte waren nicht erreichbar. Vorhandene Werte blieben erhalten.'
      : null;
    await syncStatusSpeichern(db, userId, berichte, syncFehler);
    senden(res, 200, {
      ok: fehlerhafte.length === 0,
      tage: reihe.length,
      bestand: Number(bestandRes.rows[0]?.n ?? 0),
      bestandVon: (bestandRes.rows[0]?.von ?? null),
      uebersprungen: Math.max(0, tage - angefragteTage),
      aktivitaeten: gespeicherteAktivitaeten,
      fehler: fehlerhafte.length,
      berichte,
    });
  }));

  app.get('/api/garmin/tag/:datum', auth, asyncRoute(async (req: AuthRequest, res) => {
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
  }));

  app.get('/api/garmin/reihe', auth, asyncRoute(async (req: AuthRequest, res) => {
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
  }));

  app.get('/api/garmin/aktivitaeten', auth, asyncRoute(async (req: AuthRequest, res) => {
    const ergebnis = await garminAktivitaetenLaden(db, req.userId ?? 0, req.query.tage);
    senden(res, 200, ergebnis);
  }));

  app.get('/api/garmin/aktivitaeten/:id', auth, asyncRoute(async (req: AuthRequest, res) => {
    const id = gueltigeGarminAktivitaetenId(req.params.id);
    if (!id) {
      fehler(res, 'Ungültige Garmin-Aktivitäts-ID.');
      return;
    }
    const ergebnis = await garminAktivitaetDetailsLaden(db, req.userId ?? 0, id);
    if (!ergebnis) {
      fehler(res, 'Aktivität nicht gefunden.', 404);
      return;
    }
    senden(res, 200, ergebnis);
  }));

  /* --------------------------------------------------------- Ernährung */

  app.get('/api/ernaehrung/suche', auth, asyncRoute(async (req: AuthRequest, res) => {
    const q = String(req.query.q ?? '').trim();
    if (q.length < 2) {
      senden(res, 200, { ergebnisse: [] });
      return;
    }
    const eigene = await db.query(
      `SELECT * FROM eigene_lebensmittel
       WHERE user_id = $1 AND deleted_at IS NULL AND name ILIKE '%' || $2 || '%'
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
  }));

  app.get('/api/ernaehrung/barcode/:code', auth, asyncRoute(async (req: AuthRequest, res) => {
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
  }));

  app.post('/api/ernaehrung/foto', auth, visionLimitIp, visionLimitNutzer, schreibLimit, asyncRoute(async (req: AuthRequest, res) => {
    const schema = z.object({
      bildBase64: z.string().min(100).max(20_000_000),
      mimeType: z.enum(ERLAUBTE_BILD_MIME_TYPES).optional(),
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
    let mimeType: BildMimeType;
    try {
      mimeType = pruefeBildBase64(geparst.data.bildBase64, geparst.data.mimeType);
    } catch (e) {
      fehler(res, e instanceof Error ? e.message : 'Foto konnte nicht gelesen werden.');
      return;
    }
    try {
      const ergebnis = await analysiereFoto(
        geparst.data.bildBase64,
        konfig,
        geparst.data.hinweis ?? null,
        mimeType,
      );
      senden(res, 200, ergebnis);
    } catch (e) {
      fehler(res, e instanceof Error ? e.message : 'Foto-Analyse fehlgeschlagen.', 502);
    }
  }));

  const lebensmittelSchema = z.object({
    name: z.string().min(2).max(200),
    marke: z.string().max(120).nullish(),
    barcode: z.string().max(14).nullish(),
    kcal100: z.number().min(0).max(2000),
    eiweiss100: z.number().min(0).max(200).nullish(),
    kohlen100: z.number().min(0).max(200).nullish(),
    fett100: z.number().min(0).max(200).nullish(),
    ballaststoffe100: z.number().min(0).max(200).nullish(),
    zucker100: z.number().min(0).max(200).nullish(),
    salz100: z.number().min(0).max(200).nullish(),
    portionG: z.number().min(0).max(5000).nullish(),
    portionLabel: z.string().max(80).nullish(),
  });

  app.post('/api/ernaehrung/lebensmittel', auth, asyncRoute(async (req: AuthRequest, res) => {
    const geparst = lebensmittelSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Name und Kalorien je 100 g sind nötig.');
      return;
    }
    const d = geparst.data;
    const r = await db.query(
      `INSERT INTO eigene_lebensmittel (
         user_id, name, marke, barcode, kcal100, eiweiss100, kohlen100, fett100,
         ballaststoffe100, zucker100, salz100, portion_g, portion_label
       ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) RETURNING *`,
      [
        req.userId, d.name, d.marke ?? null, d.barcode ?? null, d.kcal100,
        d.eiweiss100 ?? null, d.kohlen100 ?? null, d.fett100 ?? null,
        d.ballaststoffe100 ?? null, d.zucker100 ?? null, d.salz100 ?? null,
        d.portionG ?? null, d.portionLabel ?? null,
      ],
    );
    senden(res, 201, { lebensmittel: r.rows[0] });
  }));

  app.get('/api/ernaehrung/lebensmittel', auth, asyncRoute(async (req: AuthRequest, res) => {
    const r = await db.query(
      'SELECT * FROM eigene_lebensmittel WHERE user_id = $1 AND deleted_at IS NULL ORDER BY name LIMIT 200',
      [req.userId],
    );
    senden(res, 200, { lebensmittel: r.rows });
  }));

  /* -------------------------------------------------------------- Sync */

  const trainingsSchema = z.object({
    sessions: z.array(z.object({
      clientId: z.string().min(6).max(80),
      name: z.string().min(1).max(200),
      planTag: z.string().max(60).nullish(),
      startIso: z.string(),
      endIso: z.string().nullish(),
      dauerS: z.number().int().min(0).nullish(),
      notizen: z.string().max(4000).nullish(),
      feedbackJson: z.string().max(20000).nullish(),
      strukturJson: z.string().max(100000).nullish(),
      updatedIso: z.string().max(80).nullish(),
      saetze: z.array(z.object({
        clientId: z.string().min(6).max(80).nullish(),
        uebung: z.string().min(1).max(200),
        satzNr: z.number().int().min(1),
        wiederholungen: z.number().int().min(0).nullish(),
        gewichtKg: z.number().min(0).nullish(),
        rpe: z.number().min(0).max(10).nullish(),
        dauerS: z.number().int().min(0).nullish(),
        erledigt: z.boolean().nullish(),
        templateExerciseId: z.number().int().positive().nullish(),
        restSec: z.number().int().min(0).max(3600).nullish(),
        notes: z.string().max(4000).nullish(),
        updatedIso: z.string().max(80).nullish(),
        blockClientId: z.string().min(1).max(80).nullish(),
        blockTyp: z.enum(['single', 'einzeln', 'supersatz', 'zirkel', 'emom', 'amrap']).nullish(),
        runde: z.number().int().min(1).max(10000).nullish(),
        gruppeKey: z.string().max(80).nullish(),
        satzTyp: z.enum(['normal', 'aufwaermen', 'drop', 'restPause', 'cluster']).nullish(),
        completedIso: z.string().max(80).nullish(),
      })).max(5000),
    })).max(20),
  });

  app.post('/api/sync/training', auth, schreibLimit, asyncRoute(async (req: AuthRequest, res) => {
    const geparst = trainingsSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Trainingsdaten unvollständig oder ungültig.');
      return;
    }
    let gespeichert = 0;
    for (const s of geparst.data.sessions) {
      // F7-Konfliktregel: älterer Push / Tombstone verliert, kein Upsert.
      if (await pruefeSyncKonflikt(db, {
        tabelle: 'trainings_sess', entityType: 'session',
        userId: req.userId, clientId: s.clientId, updatedIso: s.updatedIso ?? null,
      }) !== 'speichern') continue;
      const r = await db.query(
        `INSERT INTO trainings_sess (
           user_id, client_id, name, plan_tag, start_ts, end_ts, dauer_s, notizen,
           feedback_json, updated_at, deleted_at, struktur_json
         ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9::jsonb,COALESCE($10, now()),NULL,$11::jsonb)
         ON CONFLICT (user_id, client_id) DO UPDATE SET (
           name, plan_tag, start_ts, end_ts, dauer_s, notizen,
           feedback_json, updated_at, deleted_at, struktur_json
         ) = (
           EXCLUDED.name, EXCLUDED.plan_tag, EXCLUDED.start_ts, EXCLUDED.end_ts,
           EXCLUDED.dauer_s, EXCLUDED.notizen, EXCLUDED.feedback_json,
           EXCLUDED.updated_at, NULL, EXCLUDED.struktur_json
         ) WHERE trainings_sess.updated_at IS NULL
           OR EXCLUDED.updated_at > trainings_sess.updated_at
         RETURNING id`,
        [req.userId, s.clientId, s.name, s.planTag ?? null, s.startIso,
          s.endIso ?? null, s.dauerS ?? null, s.notizen ?? null,
          s.feedbackJson ?? null, s.updatedIso ?? null, s.strukturJson ?? null],
      );
      const sessId = r.rows[0]?.id;
      if (typeof sessId !== 'number') continue;
      await db.query('DELETE FROM trainings_saetze WHERE sess_id = $1', [sessId]);
      for (const satz of s.saetze) {
        await db.query(
          `INSERT INTO trainings_saetze (
             sess_id, client_id, uebung, satz_nr, wiederholungen, gewicht_kg, rpe,
             dauer_s, erledigt, template_exercise_id, rest_sec, notes, updated_at,
             block_client_id, block_typ, runde, gruppe_key, satz_typ, completed_at
           ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,COALESCE($13, now()),
             $14,$15,$16,$17,$18,$19)`,
          [sessId, satz.clientId ?? null, satz.uebung, satz.satzNr,
            satz.wiederholungen ?? null, satz.gewichtKg ?? null, satz.rpe ?? null,
            satz.dauerS ?? null, satz.erledigt ?? null, satz.templateExerciseId ?? null,
            satz.restSec ?? 90, satz.notes ?? null, satz.updatedIso ?? null,
            satz.blockClientId ?? null,
            satz.blockTyp === 'einzeln' ? 'single' : satz.blockTyp ?? 'single',
            satz.runde ?? null, satz.gruppeKey ?? null, satz.satzTyp ?? 'normal',
            satz.completedIso ?? null],
        );
      }
      try {
        await jobEinreihen(db, req.userId, 'strength_activity', s.clientId, {
          startIso: s.startIso,
          name: s.name,
          dauerMin: s.dauerS != null ? Math.max(1, Math.round(s.dauerS / 60)) : 45,
        });
      } catch {
        /* Queue-Fehler blockiert den Sync nicht. */
      }
      gespeichert += 1;
    }
    senden(res, 200, { gespeichert });
  }));

  const cardioSchema = z.object({
    aktivitaeten: z.array(z.object({
      clientId: z.string().min(6).max(80),
      typ: z.enum(['laufen', 'radfahren', 'wandern', 'sonstiges']),
      startIso: z.string(),
      dauerS: z.number().int().min(0),
      distanzM: z.number().min(0),
      kcal: z.number().int().min(0).nullish(),
      hfAvg: z.number().int().min(0).nullish(),
      hfMax: z.number().int().min(0).nullish(),
      notizen: z.string().max(4000).nullish(),
      updatedIso: z.string().max(80).nullish(),
      routeClientId: z.string().min(1).max(80).nullish(),
      garminActivityId: z.string().min(1).max(100).nullish(),
      track: z.array(z.tuple([z.number(), z.number(), z.number().nullish()])).max(20000),
    })).max(20),
  });

  app.post('/api/sync/cardio', auth, schreibLimit, asyncRoute(async (req: AuthRequest, res) => {
    const geparst = cardioSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Cardio-Daten unvollständig oder ungültig.');
      return;
    }
    let gespeichert = 0;
    for (const a of geparst.data.aktivitaeten) {
      // F7-Konfliktregel: älterer Push / Tombstone verliert, kein Upsert.
      if (await pruefeSyncKonflikt(db, {
        tabelle: 'cardio_aktivitaeten', entityType: 'cardio',
        userId: req.userId, clientId: a.clientId, updatedIso: a.updatedIso ?? null,
      }) !== 'speichern') continue;
      await db.query(
        `INSERT INTO cardio_aktivitaeten (
           user_id, client_id, typ, start_ts, dauer_s, distanz_m, kcal, hf_avg, hf_max,
           notizen, track, updated_at, deleted_at, route_client_id, garmin_activity_id
         ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,COALESCE($12, now()),NULL,$13,$14)
         ON CONFLICT (user_id, client_id) DO UPDATE SET (
           typ, start_ts, dauer_s, distanz_m, kcal, hf_avg, hf_max, notizen, track,
           updated_at, deleted_at, route_client_id, garmin_activity_id
         ) = (
           EXCLUDED.typ, EXCLUDED.start_ts, EXCLUDED.dauer_s, EXCLUDED.distanz_m,
           EXCLUDED.kcal, EXCLUDED.hf_avg, EXCLUDED.hf_max, EXCLUDED.notizen,
           EXCLUDED.track, EXCLUDED.updated_at, NULL,
           EXCLUDED.route_client_id, EXCLUDED.garmin_activity_id
         ) WHERE cardio_aktivitaeten.updated_at IS NULL
           OR EXCLUDED.updated_at > cardio_aktivitaeten.updated_at`,
        [req.userId, a.clientId, a.typ, a.startIso, a.dauerS, a.distanzM,
          a.kcal ?? null, a.hfAvg ?? null, a.hfMax ?? null, a.notizen ?? null,
          JSON.stringify(a.track), a.updatedIso ?? null,
          a.routeClientId ?? null, a.garminActivityId ?? null],
      );
      try {
        await jobEinreihen(db, req.userId, 'cardio_activity', a.clientId, {
          typ: a.typ,
          startIso: a.startIso,
          name: 'Cardio (' + a.clientId.slice(0, 6) + ')',
          distanzKm: a.distanzM > 0 ? Math.round(a.distanzM / 10) / 100 : 0,
          dauerMin: a.dauerS > 0 ? Math.max(1, Math.round(a.dauerS / 60)) : 0,
        });
      } catch {
        /* Queue-Fehler blockiert den Sync nicht. */
      }
      gespeichert += 1;
    }
    senden(res, 200, { gespeichert });
  }));

  const ernahrungSchema = z.object({
    eintraege: z.array(z.object({
      clientId: z.string().min(6).max(80),
      datum: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
      mahlzeit: z.enum(['fruehstueck', 'mittag', 'abend', 'snack']),
      name: z.string().min(1).max(200),
      gramm: z.number().min(0).nullish(),
      kcal: z.number().min(0),
      eiweiss: z.number().min(0).nullish(),
      kohlenhydrate: z.number().min(0).nullish(),
      fett: z.number().min(0).nullish(),
      foodId: z.number().int().positive().nullish(),
      portionAmount: z.number().min(0).nullish(),
      portionUnit: z.string().max(30).nullish(),
      ballaststoffe: z.number().min(0).nullish(),
      zucker: z.number().min(0).nullish(),
      salz: z.number().min(0).nullish(),
      rezeptClientId: z.string().min(1).max(80).nullish(),
      quelle: z.string().min(1).max(80).nullish(),
      kiKonfidenz: z.number().min(0).max(1).nullish(),
      kiHinweis: z.string().max(4000).nullish(),
      updatedIso: z.string().max(80).nullish(),
    })).max(100),
  });

  app.post('/api/sync/ernaehrung', auth, schreibLimit, asyncRoute(async (req: AuthRequest, res) => {
    const geparst = ernahrungSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Ernährungseinträge unvollständig oder ungültig.');
      return;
    }
    let gespeichert = 0;
    for (const e of geparst.data.eintraege) {
      // F7-Konfliktregel: älterer Push / Tombstone verliert, kein Upsert.
      if (await pruefeSyncKonflikt(db, {
        tabelle: 'tagebuch', entityType: 'diary',
        userId: req.userId, clientId: e.clientId, updatedIso: e.updatedIso ?? null,
      }) !== 'speichern') continue;
      await db.query(
        `INSERT INTO tagebuch (
           user_id, client_id, datum, mahlzeit, name, gramm, kcal, eiweiss,
           kohlenhydrate, fett, food_id, portion_amount, portion_unit,
           ballaststoffe, zucker, salz, updated_at, deleted_at,
           rezept_client_id, quelle, ki_konfidenz, ki_hinweis
         ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,
                   COALESCE($17, now()),NULL,$18,$19,$20,$21)
         ON CONFLICT (user_id, client_id) DO UPDATE SET (
           datum, mahlzeit, name, gramm, kcal, eiweiss, kohlenhydrate, fett,
           food_id, portion_amount, portion_unit, ballaststoffe, zucker, salz,
           updated_at, deleted_at, rezept_client_id, quelle, ki_konfidenz, ki_hinweis
         ) = (
           EXCLUDED.datum, EXCLUDED.mahlzeit, EXCLUDED.name, EXCLUDED.gramm,
           EXCLUDED.kcal, EXCLUDED.eiweiss, EXCLUDED.kohlenhydrate, EXCLUDED.fett,
           EXCLUDED.food_id, EXCLUDED.portion_amount, EXCLUDED.portion_unit,
           EXCLUDED.ballaststoffe, EXCLUDED.zucker, EXCLUDED.salz,
           EXCLUDED.updated_at, NULL, EXCLUDED.rezept_client_id, EXCLUDED.quelle,
           EXCLUDED.ki_konfidenz, EXCLUDED.ki_hinweis
         ) WHERE tagebuch.updated_at IS NULL
           OR EXCLUDED.updated_at > tagebuch.updated_at`,
        [req.userId, e.clientId, e.datum, e.mahlzeit, e.name, e.gramm ?? null,
          e.kcal, e.eiweiss ?? null, e.kohlenhydrate ?? null, e.fett ?? null,
          e.foodId ?? null, e.portionAmount ?? null, e.portionUnit ?? null,
          e.ballaststoffe ?? null, e.zucker ?? null, e.salz ?? null,
          e.updatedIso ?? null, e.rezeptClientId ?? null, e.quelle ?? 'manuell',
          e.kiKonfidenz ?? null, e.kiHinweis ?? null],
      );
      try {
        await jobEinreihen(db, req.userId, 'nutrition', e.clientId, {
          datum: e.datum,
          mahlzeit: e.mahlzeit,
          name: e.name,
          kcal: e.kcal,
          eiweiss: e.eiweiss ?? null,
          kohlenhydrate: e.kohlenhydrate ?? null,
          fett: e.fett ?? null,
        });
      } catch {
        /* Queue-Fehler blockiert den Sync nicht. */
      }
      gespeichert += 1;
    }
    senden(res, 200, { gespeichert });
  }));

  const koerperSchema = z.object({
    datum: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
    gewichtKg: z.number().min(20).max(400).optional(),
    wasserMl: z.number().int().min(0).max(20000).optional(),
  });

  app.post('/api/koerper', auth, schreibLimit, asyncRoute(async (req: AuthRequest, res) => {
    const geparst = koerperSchema.safeParse(req.body);
    if (!geparst.success || [geparst.data.gewichtKg, geparst.data.wasserMl].every((wert) => wert === undefined)) {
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
    try {
      if (geparst.data.gewichtKg !== undefined) {
        await jobEinreihen(db, req.userId, 'weigh_in', geparst.data.datum, {
          gewichtKg: geparst.data.gewichtKg,
          datum: geparst.data.datum,
        });
      }
      if (geparst.data.wasserMl !== undefined) {
        await jobEinreihen(db, req.userId, 'hydration', geparst.data.datum, {
          wasserMl: geparst.data.wasserMl,
          datum: geparst.data.datum,
        });
      }
    } catch {
      /* Queue-Fehler blockiert den Sync nicht. */
    }
    senden(res, 200, { ok: true });
  }));

  /* -------------------------------------- Neue Entitäten 1.5.0 (Backup) */

  const supplementSchema = z.object({
    supplements: z.array(z.object({
      clientId: z.string().min(6).max(80),
      name: z.string().min(1).max(200),
      dosisMg: z.number().min(0).max(100000).nullish(),
      aktiv: z.boolean(),
      geloescht: z.boolean().nullish(),
      updatedIso: z.string().max(80).nullish(),
    })).max(100),
    logs: z.array(z.object({
      supplementClientId: z.string().min(6).max(80),
      tagYmd: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
      genommen: z.boolean(),
      updatedIso: z.string().max(80).nullish(),
    })).max(1000),
  });

  app.post('/api/sync/supplements', auth, schreibLimit, asyncRoute(async (req: AuthRequest, res) => {
    const geparst = supplementSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Supplement-Daten unvollständig oder ungültig.');
      return;
    }
    let gespeichert = 0;
    for (const sup of geparst.data.supplements) {
      await db.query(
        `INSERT INTO supplements (
           user_id, client_id, name, dosis_mg, aktiv, updated_at, deleted_at
         ) VALUES ($1,$2,$3,$4,$5,COALESCE($6, now()),$7)
         ON CONFLICT (user_id, client_id) DO UPDATE SET
           name = EXCLUDED.name, dosis_mg = EXCLUDED.dosis_mg, aktiv = EXCLUDED.aktiv,
           updated_at = COALESCE(EXCLUDED.updated_at, now()), deleted_at = EXCLUDED.deleted_at`,
        [req.userId, sup.clientId, sup.name, sup.dosisMg ?? null, sup.aktiv,
          sup.updatedIso ?? null, sup.geloescht ? new Date().toISOString() : null],
      );
      gespeichert += 1;
    }
    for (const log of geparst.data.logs) {
      await db.query(
        `INSERT INTO supplement_logs (
           user_id, supplement_id, tag_ymd, genommen, updated_at
         ) SELECT $1, s.id, $2, $3, COALESCE($4, now()) FROM supplements s
         WHERE s.user_id = $1 AND s.client_id = $5 AND s.deleted_at IS NULL
         ON CONFLICT (user_id, supplement_id, tag_ymd) DO UPDATE SET
           genommen = EXCLUDED.genommen, updated_at = COALESCE(EXCLUDED.updated_at, now())`,
        [req.userId, log.tagYmd, log.genommen, log.updatedIso ?? null, log.supplementClientId],
      );
      gespeichert += 1;
    }
    senden(res, 200, { gespeichert });
  }));

  const umfaengeSchema = z.object({
    eintraege: z.array(z.object({
      tagYmd: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
      bauchCm: z.number().min(0).max(300).nullish(),
      brustCm: z.number().min(0).max(300).nullish(),
      bizepsCm: z.number().min(0).max(300).nullish(),
      oberschenkelCm: z.number().min(0).max(300).nullish(),
      wadeCm: z.number().min(0).max(300).nullish(),
      halsCm: z.number().min(0).max(300).nullish(),
      kfaProzent: z.number().min(0).max(70).nullish(),
      updatedIso: z.string().max(80).nullish(),
    })).max(400),
  });

  app.post('/api/sync/umfaenge', auth, schreibLimit, asyncRoute(async (req: AuthRequest, res) => {
    const geparst = umfaengeSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Umfangsdaten unvollständig oder ungültig.');
      return;
    }
    let gespeichert = 0;
    for (const u of geparst.data.eintraege) {
      await db.query(
        `INSERT INTO koerper_umfaenge (
           user_id, tag_ymd, bauch_cm, brust_cm, bizeps_cm, oberschenkel_cm,
           wade_cm, hals_cm, kfa_prozent, updated_at
         ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,COALESCE($10, now()))
         ON CONFLICT (user_id, tag_ymd) DO UPDATE SET
           bauch_cm = COALESCE(EXCLUDED.bauch_cm, koerper_umfaenge.bauch_cm),
           brust_cm = COALESCE(EXCLUDED.brust_cm, koerper_umfaenge.brust_cm),
           bizeps_cm = COALESCE(EXCLUDED.bizeps_cm, koerper_umfaenge.bizeps_cm),
           oberschenkel_cm = COALESCE(EXCLUDED.oberschenkel_cm, koerper_umfaenge.oberschenkel_cm),
           wade_cm = COALESCE(EXCLUDED.wade_cm, koerper_umfaenge.wade_cm),
           hals_cm = COALESCE(EXCLUDED.hals_cm, koerper_umfaenge.hals_cm),
           kfa_prozent = COALESCE(EXCLUDED.kfa_prozent, koerper_umfaenge.kfa_prozent),
           updated_at = COALESCE(EXCLUDED.updated_at, now())`,
        [req.userId, u.tagYmd, u.bauchCm ?? null, u.brustCm ?? null, u.bizepsCm ?? null,
          u.oberschenkelCm ?? null, u.wadeCm ?? null, u.halsCm ?? null,
          u.kfaProzent ?? null, u.updatedIso ?? null],
      );
      if (u.kfaProzent != null) {
        try {
          const g = await db.query(
            'SELECT gewicht_kg FROM koerper WHERE user_id = $1 AND gewicht_kg IS NOT NULL ORDER BY datum DESC LIMIT 1',
            [req.userId],
          );
          const gewicht = g.rows[0]?.gewicht_kg;
          if (gewicht !== undefined && gewicht !== null) {
            await jobEinreihen(db, req.userId, 'body_composition', u.tagYmd, {
              gewichtKg: Number(gewicht),
              kfaProzent: u.kfaProzent,
            });
          }
        } catch {
          /* Queue-Fehler blockiert den Sync nicht. */
        }
      }
      gespeichert += 1;
    }
    senden(res, 200, { gespeichert });
  }));

  const verletzungsSchema = z.object({
    eintraege: z.array(z.object({
      clientId: z.string().min(6).max(80),
      bereich: z.string().min(1).max(100),
      vonYmd: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
      bisYmd: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).nullish(),
      notiz: z.string().max(4000).nullish(),
      geloescht: z.boolean().nullish(),
      updatedIso: z.string().max(80).nullish(),
    })).max(100),
  });

  app.post('/api/sync/verletzungen', auth, schreibLimit, asyncRoute(async (req: AuthRequest, res) => {
    const geparst = verletzungsSchema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Verletzungsdaten unvollständig oder ungültig.');
      return;
    }
    let gespeichert = 0;
    for (const v of geparst.data.eintraege) {
      await db.query(
        `INSERT INTO verletzungen (
           user_id, client_id, bereich, von_ymd, bis_ymd, notiz, updated_at, deleted_at
         ) VALUES ($1,$2,$3,$4,$5,$6,COALESCE($7, now()),$8)
         ON CONFLICT (user_id, client_id) DO UPDATE SET
           bereich = EXCLUDED.bereich, von_ymd = EXCLUDED.von_ymd,
           bis_ymd = EXCLUDED.bis_ymd, notiz = EXCLUDED.notiz,
           updated_at = COALESCE(EXCLUDED.updated_at, now()), deleted_at = EXCLUDED.deleted_at`,
        [req.userId, v.clientId, v.bereich, v.vonYmd, v.bisYmd ?? null,
          v.notiz ?? null, v.updatedIso ?? null,
          v.geloescht ? new Date().toISOString() : null],
      );
      gespeichert += 1;
    }
    senden(res, 200, { gespeichert });
  }));

  /* ------------------------------------------- Garmin Write-Back Status */

  app.get('/api/garmin/writeback', auth, asyncRoute(async (req: AuthRequest, res) => {
    senden(res, 200, await writebackUebersicht(db, req.userId));
  }));

  app.post('/api/garmin/writeback', auth, schreibLimit, asyncRoute(async (req: AuthRequest, res) => {
    const ergebnis = await verarbeiteUserJobs(konfig, db, req.userId);
    senden(res, 200, { ok: true, ...ergebnis, uebersicht: await writebackUebersicht(db, req.userId) });
  }));

  /* ----------------------------------------------- KFA-Foto-Schätzung */

  app.post('/api/vision/kfa', auth, visionLimitIp, visionLimitNutzer, schreibLimit, asyncRoute(async (req: AuthRequest, res) => {
    const schema = z.object({
      bildBase64: z.string().min(100).max(20_000_000),
      mimeType: z.enum(ERLAUBTE_BILD_MIME_TYPES).optional(),
      groesseCm: z.number().positive().max(300).nullish(),
      gewichtKg: z.number().positive().max(500).nullish(),
      alter: z.number().positive().max(120).nullish(),
      geschlecht: z.string().max(40).nullish(),
    });
    const geparst = schema.safeParse(req.body);
    if (!geparst.success) {
      fehler(res, 'Foto oder Körperangaben sind ungültig.');
      return;
    }
    if (!konfig.vision.key) {
      fehler(res, 'Foto-Analyse ist auf dem Server nicht konfiguriert (VISION_API_KEY fehlt).', 503);
      return;
    }
    let mimeType: BildMimeType;
    try {
      mimeType = pruefeBildBase64(geparst.data.bildBase64, geparst.data.mimeType);
    } catch (e) {
      fehler(res, e instanceof Error ? e.message : 'Foto konnte nicht gelesen werden.');
      return;
    }
    try {
      const ergebnis = await analysiereKfaFoto(geparst.data.bildBase64, konfig, {
        groesseCm: geparst.data.groesseCm ?? undefined,
        gewichtKg: geparst.data.gewichtKg ?? undefined,
        alter: geparst.data.alter ?? undefined,
        geschlecht: geparst.data.geschlecht ?? undefined,
      }, mimeType);
      senden(res, 200, ergebnis);
    } catch (e) {
      fehler(res, e instanceof Error ? e.message : 'Analyse fehlgeschlagen.', 502);
    }
  }));

  registriereSync21({ app, db, auth, schreibLimit });

  registriereSyncV2({ app, db, auth, schreibLimit });

  registrierePullUndExport({ app, db, auth });

  registriereRouting({
    app,
    auth,
    limit: routingLimit,
    konfig: konfig.routing ?? {
      url: 'http://vrtx-valhalla:8002',
      allowedHosts: ['vrtx-valhalla'],
      timeoutMs: 20000,
    },
    fetchImpl: routingFetch,
  });

  registriereStrava({
    app,
    konfig,
    db,
    auth,
    schreibLimit,
    fetchImpl: stravaFetch,
  });

  registriereErnaehrungKi({
    app,
    auth,
    limit: kiLimit,
    konfig,
    fetchImpl: kiFetch,
    abhaengigkeiten: kiAbhaengigkeiten,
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
