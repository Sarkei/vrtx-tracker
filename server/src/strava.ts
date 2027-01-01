/**
 * Paket 2: Strava-Anbindung (serverseitig).
 *
 * Die Anbindung ist vollständig dormant, solange keine Strava-Credentials
 * konfiguriert sind (konfig.strava === null): Status meldet
 * konfiguriert=false, auth-url/upload antworten 503. Es gibt bewusst
 * KEINE hartkodierte Domain — die Callback-URL kommt aus der
 * Konfiguration (STRAVA_CALLBACK_URL).
 *
 * Ablauf: Die App holt per GET /api/strava/auth-url eine Autorisierungs-
 * URL (mit serverseitig erzeugtem, nur als SHA-256-Hash gespeichertem
 * State, 15 Minuten gültig, Einmalnutzung). Strava leitet den Browser
 * auf GET /api/strava/callback (kein JWT — Absicherung über den State);
 * dort werden Code gegen Tokens getauscht und die Tokens verschlüsselt
 * gespeichert (AES-256-GCM wie bei garmin-store.ts). Der Upload baut aus
 * dem gespeicherten Track (bzw. der Route) eine GPX-Datei nach der
 * Dart-Vorlage in lib/core/backup.dart und lädt sie per multipart an
 * Stravas Upload-Endpunkt. Vor einem Upload wird ein ablaufendes
 * Access-Token per Refresh-Token erneuert.
 *
 * Alle Strava-HTTP-Aufrufe laufen über ein injizierbares fetch, damit
 * Tests nie echte Strava-Calls machen.
 */
import { createHash, randomBytes } from 'node:crypto';
import type { Express, Request, RequestHandler, Response } from 'express';
import { z } from 'zod';
import type { Konfig } from './config.js';
import type { DbClient } from './db.js';
import { verschluesseln, entschluesseln } from './krypto.js';
import { asyncRoute } from './auth.js';
import { decodePolyline6 } from './routing.js';

type AuthRequest = Request & { userId?: number };

const STRAVA_TOKEN_URL = 'https://www.strava.com/oauth/token';
const STRAVA_UPLOAD_URL = 'https://www.strava.com/api/v3/uploads';
const STRAVA_AUTHORIZE_URL = 'https://www.strava.com/oauth/authorize';
const STATE_GUELTIG_MS = 15 * 60_000;
/** Token wird erneuert, wenn es in weniger als so vielen Sekunden abläuft. */
const TOKEN_PUFFER_S = 60;

/* ---------------------------------------------------------------- Helfer */

function senden(res: Response, status: number, daten: unknown): void {
  res.status(status).json(daten);
}

function fehler(res: Response, meldung: string, status = 400): void {
  senden(res, status, { fehler: meldung });
}

function htmlSeite(res: Response, status: number, titel: string, text: string): void {
  res.status(status).type('html').send(
    '<!DOCTYPE html>\n<html lang="de"><head><meta charset="utf-8">' +
    `<title>${titel}</title></head><body><h1>${titel}</h1><p>${text}</p></body></html>`,
  );
}

/* ------------------------------------------------------------ Fehlertyp */

/** Fehler eines Strava-API-Aufrufs mit dem Status, den die Route
 *  durchreichen soll: 429 bleibt 429, alles andere wird 502. */
export class StravaFehler extends Error {
  status: number;
  constructor(meldung: string, status: number) {
    super(meldung);
    this.status = status;
  }
}

function statusDurchreichen(stravaStatus: number): number {
  return stravaStatus === 429 ? 429 : 502;
}

/* ---------------------------------------------------------- Token-Store */

export interface StravaTokens {
  accessToken: string;
  refreshToken: string;
  /** Ablauf des Access-Tokens als Unix-Zeit in Sekunden. */
  expiresAt: number;
  athleteId: string | null;
}

export async function stravaTokensLaden(
  db: DbClient,
  userId: number,
  secret: string,
  encryptionKey?: string | null,
): Promise<StravaTokens | null> {
  const r = await db.query(
    'SELECT tokens_enc FROM strava_tokens WHERE user_id = $1',
    [userId],
  );
  const enc = r.rows[0]?.tokens_enc;
  if (typeof enc !== 'string') return null;
  try {
    const daten = JSON.parse(entschluesseln(enc, secret, encryptionKey)) as Partial<StravaTokens>;
    if (
      typeof daten.accessToken !== 'string' ||
      typeof daten.refreshToken !== 'string' ||
      typeof daten.expiresAt !== 'number'
    ) {
      return null;
    }
    return {
      accessToken: daten.accessToken,
      refreshToken: daten.refreshToken,
      expiresAt: daten.expiresAt,
      athleteId: typeof daten.athleteId === 'string' ? daten.athleteId : null,
    };
  } catch {
    return null;
  }
}

export async function stravaTokensSpeichern(
  db: DbClient,
  userId: number,
  tokens: StravaTokens,
  secret: string,
  encryptionKey?: string | null,
): Promise<void> {
  const enc = verschluesseln(JSON.stringify(tokens), secret, encryptionKey);
  await db.query(
    `INSERT INTO strava_tokens (user_id, tokens_enc, athlete_id, aktualisiert)
     VALUES ($1, $2, $3, now())
     ON CONFLICT (user_id) DO UPDATE SET
       tokens_enc = $2, athlete_id = $3, aktualisiert = now()`,
    [userId, enc, tokens.athleteId],
  );
}

export async function stravaTokensLoeschen(db: DbClient, userId: number): Promise<void> {
  await db.query('DELETE FROM strava_tokens WHERE user_id = $1', [userId]);
}

/* ---------------------------------------------------------- OAuth-State */

function stateHash(state: string): string {
  return createHash('sha256').update(state).digest('hex');
}

/** Erzeugt einen State (32 Zufallsbytes); gespeichert wird nur sein Hash. */
export async function stravaStateErzeugen(db: DbClient, userId: number): Promise<string> {
  const state = randomBytes(32).toString('base64url');
  const ablauf = new Date(Date.now() + STATE_GUELTIG_MS).toISOString();
  await db.query(
    'INSERT INTO strava_oauth_states (state_hash, user_id, ablauf) VALUES ($1, $2, $3)',
    [stateHash(state), userId, ablauf],
  );
  return state;
}

/**
 * Prüft einen State und verbraucht ihn (Zeile wird in jedem Fall
 * gelöscht — Einmalnutzung). Gibt die userId zurück oder null, wenn der
 * State unbekannt oder abgelaufen ist.
 */
export async function stravaStateVerbrauchen(
  db: DbClient,
  state: string,
): Promise<number | null> {
  const hash = stateHash(state);
  const r = await db.query(
    'SELECT user_id, ablauf FROM strava_oauth_states WHERE state_hash = $1',
    [hash],
  );
  await db.query('DELETE FROM strava_oauth_states WHERE state_hash = $1', [hash]);
  const zeile = r.rows[0];
  if (!zeile) return null;
  const ablaufMs = zeile.ablauf instanceof Date
    ? zeile.ablauf.getTime()
    : Date.parse(String(zeile.ablauf ?? ''));
  if (!Number.isFinite(ablaufMs) || ablaufMs < Date.now()) return null;
  return typeof zeile.user_id === 'number' ? zeile.user_id : null;
}

/* --------------------------------------------------------- Strava-HTTP */

type FetchFn = typeof fetch;

interface StravaTokenAntwort {
  access_token?: unknown;
  refresh_token?: unknown;
  expires_at?: unknown;
  athlete?: { id?: unknown } | null;
}

function tokensAusAntwort(
  daten: StravaTokenAntwort,
  bisherigeAthleteId: string | null,
): StravaTokens {
  if (
    typeof daten.access_token !== 'string' ||
    typeof daten.refresh_token !== 'string' ||
    typeof daten.expires_at !== 'number'
  ) {
    throw new StravaFehler('Strava lieferte eine unvollständige Token-Antwort.', 502);
  }
  const athleteIdRoh = daten.athlete?.id;
  return {
    accessToken: daten.access_token,
    refreshToken: daten.refresh_token,
    expiresAt: daten.expires_at,
    athleteId: athleteIdRoh != null ? String(athleteIdRoh) : bisherigeAthleteId,
  };
}

async function tokenAnfrage(
  fetchImpl: FetchFn,
  konfig: NonNullable<Konfig['strava']>,
  felder: Record<string, string>,
  bisherigeAthleteId: string | null,
): Promise<StravaTokens> {
  let antwort: Awaited<ReturnType<FetchFn>>;
  try {
    antwort = await fetchImpl(STRAVA_TOKEN_URL, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        client_id: konfig.clientId,
        client_secret: konfig.clientSecret,
        ...felder,
      }).toString(),
    });
  } catch {
    throw new StravaFehler('Strava ist derzeit nicht erreichbar.', 502);
  }
  if (!antwort.ok) {
    throw new StravaFehler(
      'Strava hat die Anmeldung abgelehnt.',
      statusDurchreichen(antwort.status),
    );
  }
  const daten = (await antwort.json().catch(() => ({}))) as StravaTokenAntwort;
  return tokensAusAntwort(daten, bisherigeAthleteId);
}

/** Tauscht einen OAuth-Code gegen Tokens (grant_type=authorization_code). */
export function stravaTokenTausch(
  fetchImpl: FetchFn,
  konfig: NonNullable<Konfig['strava']>,
  code: string,
): Promise<StravaTokens> {
  return tokenAnfrage(fetchImpl, konfig, { code, grant_type: 'authorization_code' }, null);
}

/** Erneuert Tokens per Refresh-Token (grant_type=refresh_token). */
export function stravaTokenErneuern(
  fetchImpl: FetchFn,
  konfig: NonNullable<Konfig['strava']>,
  refreshToken: string,
  athleteId: string | null,
): Promise<StravaTokens> {
  return tokenAnfrage(
    fetchImpl,
    konfig,
    { refresh_token: refreshToken, grant_type: 'refresh_token' },
    athleteId,
  );
}

export interface StravaUploadErgebnis {
  uploadId: number | null;
  status: string | null;
}

/** Lädt eine GPX-Datei als neue Strava-Aktivität hoch (multipart). */
export async function stravaAktivitaetHochladen(
  fetchImpl: FetchFn,
  accessToken: string,
  daten: {
    gpx: string;
    name: string;
    beschreibung?: string | null;
    sportTyp?: string | null;
    externalId?: string | null;
  },
): Promise<StravaUploadErgebnis> {
  const formular = new FormData();
  formular.append('file', new Blob([daten.gpx], { type: 'application/gpx+xml' }), 'vrtx.gpx');
  formular.append('name', daten.name);
  formular.append('data_type', 'gpx');
  if (daten.beschreibung) formular.append('description', daten.beschreibung);
  if (daten.sportTyp) formular.append('sport_type', daten.sportTyp);
  if (daten.externalId) formular.append('external_id', daten.externalId);
  let antwort: Awaited<ReturnType<FetchFn>>;
  try {
    antwort = await fetchImpl(STRAVA_UPLOAD_URL, {
      method: 'POST',
      headers: { Authorization: `Bearer ${accessToken}` },
      body: formular,
    });
  } catch {
    throw new StravaFehler('Strava ist derzeit nicht erreichbar.', 502);
  }
  if (!antwort.ok) {
    throw new StravaFehler(
      antwort.status === 429
        ? 'Strava-Limit erreicht. Bitte später erneut versuchen.'
        : 'Strava hat den Upload abgelehnt.',
      statusDurchreichen(antwort.status),
    );
  }
  const roh = (await antwort.json().catch(() => ({}))) as { id?: unknown; status?: unknown };
  return {
    uploadId: typeof roh.id === 'number' ? roh.id : null,
    status: typeof roh.status === 'string' ? roh.status : null,
  };
}

/* ------------------------------------------------------------------ GPX */

/**
 * GPX-Erzeugung nach der Dart-Vorlage (lib/core/backup.dart,
 * gpxAusPunkten/punkteAusTrack): GPX 1.1, ein Track/Segment, Koordinaten
 * mit 6 Nachkommastellen, Höhe (falls vorhanden und ≠ 0) mit einer
 * Nachkommastelle als ele. Track-Einträge sind [lat, lng] bzw.
 * [lat, lng, hoeheM] oder Objekte mit lat/lon; Zeiten tragen die
 * Einträge nicht, deshalb wird kein time geschrieben.
 */
export interface GpxPunkt {
  lat: number;
  lng: number;
  hoeheM?: number | null;
}

function xmlEscapen(text: string): string {
  return text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');
}

function alsZahl(wert: unknown): number | null {
  return typeof wert === 'number' && Number.isFinite(wert) ? wert : null;
}

/** Liest Punkte aus einem Cardio-Track (JSON-Text oder dekodierte Liste). */
export function punkteAusTrack(roh: unknown): GpxPunkt[] {
  let wert: unknown = roh;
  if (typeof wert === 'string') {
    const text = wert.trim();
    if (!text) return [];
    try {
      wert = JSON.parse(text) as unknown;
    } catch {
      return [];
    }
  }
  if (!Array.isArray(wert)) return [];
  const punkte: GpxPunkt[] = [];
  for (const eintrag of wert) {
    if (Array.isArray(eintrag)) {
      if (eintrag.length < 2) continue;
      const lat = alsZahl(eintrag[0]);
      const lng = alsZahl(eintrag[1]);
      if (lat == null || lng == null) continue;
      const hoehe = eintrag.length >= 3 ? alsZahl(eintrag[2]) : null;
      punkte.push({ lat, lng, hoeheM: hoehe === 0 ? null : hoehe });
    } else if (eintrag != null && typeof eintrag === 'object') {
      const obj = eintrag as Record<string, unknown>;
      const lat = alsZahl(obj.lat ?? obj.latitude);
      const lng = alsZahl(obj.lon ?? obj.longitude ?? obj.lng);
      if (lat == null || lng == null) continue;
      punkte.push({ lat, lng });
    }
  }
  return punkte;
}

/** Erzeugt einen GPX-1.1-Text aus Punkten (Spiegel der Dart-Vorlage). */
export function gpxAusPunkten(name: string, punkte: GpxPunkt[]): string {
  if (punkte.length === 0) {
    throw new StravaFehler('Für den GPX-Export wird mindestens ein Punkt benötigt.', 400);
  }
  const zeilen: string[] = [
    '<?xml version="1.0" encoding="UTF-8"?>',
    '<gpx version="1.1" creator="VRTX Tracker" xmlns="http://www.topografix.com/GPX/1/1">',
    '  <trk>',
    `    <name>${xmlEscapen(name)}</name>`,
    '    <trkseg>',
  ];
  for (const punkt of punkte) {
    const lat = punkt.lat.toFixed(6);
    const lon = punkt.lng.toFixed(6);
    if (punkt.hoeheM == null) {
      zeilen.push(`      <trkpt lat="${lat}" lon="${lon}"/>`);
    } else {
      zeilen.push(`      <trkpt lat="${lat}" lon="${lon}">`);
      zeilen.push(`        <ele>${punkt.hoeheM.toFixed(1)}</ele>`);
      zeilen.push('      </trkpt>');
    }
  }
  zeilen.push('    </trkseg>', '  </trk>', '</gpx>');
  return zeilen.join('\n');
}

/** GPX aus einem gespeicherten Cardio-Track. */
export function gpxAusTrack(name: string, track: unknown): string {
  return gpxAusPunkten(name, punkteAusTrack(track));
}

/** Strava-Sporttyp aus dem internen Cardio-Typ (Bestand: laufen,
 *  radfahren, wandern, sonstiges). */
export function stravaSportTyp(typ: unknown): string {
  switch (String(typ ?? '').toLowerCase()) {
    case 'laufen':
      return 'Run';
    case 'radfahren':
    case 'rad':
      return 'Ride';
    case 'wandern':
      return 'Hike';
    default:
      return 'Workout';
  }
}

/* ---------------------------------------------------------------- Routen */

export function registriereStrava(args: {
  app: Express;
  konfig: Konfig;
  db: DbClient;
  auth: RequestHandler;
  schreibLimit: RequestHandler;
  fetchImpl?: FetchFn;
}): void {
  const { app, konfig, db, auth, schreibLimit } = args;
  const fetchImpl = args.fetchImpl ?? fetch;
  const stravaKonfig = konfig.strava ?? null;

  app.get('/api/strava/status', auth, asyncRoute(async (req: AuthRequest, res) => {
    if (!stravaKonfig) {
      senden(res, 200, { konfiguriert: false, verbunden: false });
      return;
    }
    const tokens = await stravaTokensLaden(
      db, req.userId ?? 0, konfig.jwtSecret, konfig.encryptionKey,
    );
    senden(res, 200, {
      konfiguriert: true,
      verbunden: tokens != null,
      ...(tokens?.athleteId ? { athleteId: tokens.athleteId } : {}),
    });
  }));

  app.get('/api/strava/auth-url', auth, asyncRoute(async (req: AuthRequest, res) => {
    if (!stravaKonfig) {
      fehler(res, 'Strava ist nicht konfiguriert.', 503);
      return;
    }
    const state = await stravaStateErzeugen(db, req.userId ?? 0);
    const url = new URL(STRAVA_AUTHORIZE_URL);
    url.searchParams.set('client_id', stravaKonfig.clientId);
    url.searchParams.set('redirect_uri', stravaKonfig.callbackUrl);
    url.searchParams.set('response_type', 'code');
    url.searchParams.set('scope', 'activity:write,activity:read_all');
    url.searchParams.set('approval_prompt', 'auto');
    url.searchParams.set('state', state);
    senden(res, 200, { url: url.toString() });
  }));

  // Kein JWT: Strava leitet den Browser hierher. Die Absicherung läuft
  // über den Einmal-State aus der auth-url-Route.
  app.get('/api/strava/callback', asyncRoute(async (req, res) => {
    if (!stravaKonfig) {
      htmlSeite(res, 503, 'Strava nicht konfiguriert',
        'Die Strava-Anbindung ist auf diesem Server nicht eingerichtet.');
      return;
    }
    const code = typeof req.query.code === 'string' ? req.query.code : '';
    const state = typeof req.query.state === 'string' ? req.query.state : '';
    if (!code || !state) {
      htmlSeite(res, 400, 'Verbindung fehlgeschlagen',
        'Der Anmeldevorgang war unvollständig. Bitte in der App erneut versuchen.');
      return;
    }
    const userId = await stravaStateVerbrauchen(db, state);
    if (userId == null) {
      htmlSeite(res, 400, 'Verbindung fehlgeschlagen',
        'Der Anmeldelink ist ungültig oder abgelaufen. Bitte in der App erneut versuchen.');
      return;
    }
    try {
      const tokens = await stravaTokenTausch(fetchImpl, stravaKonfig, code);
      await stravaTokensSpeichern(db, userId, tokens, konfig.jwtSecret, konfig.encryptionKey);
    } catch {
      htmlSeite(res, 502, 'Verbindung fehlgeschlagen',
        'Strava konnte die Anmeldung nicht bestätigen. Bitte später erneut versuchen.');
      return;
    }
    htmlSeite(res, 200, 'Mit Strava verbunden',
      'Mit Strava verbunden — du kannst dieses Fenster schließen und zur App zurückkehren.');
  }));

  app.post('/api/strava/trennen', auth, asyncRoute(async (req: AuthRequest, res) => {
    await stravaTokensLoeschen(db, req.userId ?? 0);
    senden(res, 200, { ok: true });
  }));

  const uploadSchema = z.object({ clientId: z.string().min(1).max(80) });

  app.post('/api/strava/upload', auth, schreibLimit, asyncRoute(async (req: AuthRequest, res) => {
    if (!stravaKonfig) {
      fehler(res, 'Strava ist nicht konfiguriert.', 503);
      return;
    }
    const geparst = uploadSchema.safeParse(req.body ?? {});
    if (!geparst.success) {
      fehler(res, 'clientId fehlt oder ist ungültig.');
      return;
    }
    const userId = req.userId ?? 0;
    const clientId = geparst.data.clientId;
    let tokens = await stravaTokensLaden(db, userId, konfig.jwtSecret, konfig.encryptionKey);
    if (!tokens) {
      fehler(res, 'Strava ist nicht verbunden.', 409);
      return;
    }

    let gpx: string;
    let name: string;
    let sportTyp: string | null = null;
    const akt = await db.query(
      `SELECT typ, start_ts, track FROM cardio_aktivitaeten
       WHERE user_id = $1 AND client_id = $2 AND deleted_at IS NULL`,
      [userId, clientId],
    );
    const aktivitaet = akt.rows[0];
    if (aktivitaet) {
      const punkte = punkteAusTrack(aktivitaet.track);
      if (punkte.length === 0) {
        fehler(res, 'Die Aktivität hat keinen Track zum Hochladen.', 400);
        return;
      }
      const typText = String(aktivitaet.typ ?? 'sonstiges');
      const startText = aktivitaet.start_ts != null
        ? new Date(String(aktivitaet.start_ts)).toISOString().slice(0, 10)
        : '';
      name = `VRTX ${typText}${startText ? ` ${startText}` : ''}`;
      sportTyp = stravaSportTyp(aktivitaet.typ);
      gpx = gpxAusPunkten(name, punkte);
    } else {
      const rou = await db.query(
        `SELECT name, shape FROM cardio_routen
         WHERE user_id = $1 AND client_id = $2 AND deleted_at IS NULL`,
        [userId, clientId],
      );
      const route = rou.rows[0];
      if (!route) {
        fehler(res, 'Aktivität oder Route nicht gefunden.', 404);
        return;
      }
      const shape = typeof route.shape === 'string' ? route.shape.trim() : '';
      let punkte: GpxPunkt[] = [];
      if (shape) {
        try {
          punkte = decodePolyline6(shape).map((p) => ({ lat: p.lat, lng: p.lon }));
        } catch {
          punkte = [];
        }
      }
      if (punkte.length === 0) {
        fehler(res, 'Die Route hat keine Punkte zum Hochladen.', 400);
        return;
      }
      name = typeof route.name === 'string' && route.name.trim()
        ? route.name.trim()
        : 'VRTX Route';
      gpx = gpxAusPunkten(name, punkte);
    }

    try {
      if (tokens.expiresAt < Math.floor(Date.now() / 1000) + TOKEN_PUFFER_S) {
        tokens = await stravaTokenErneuern(
          fetchImpl, stravaKonfig, tokens.refreshToken, tokens.athleteId,
        );
        await stravaTokensSpeichern(db, userId, tokens, konfig.jwtSecret, konfig.encryptionKey);
      }
      const ergebnis = await stravaAktivitaetHochladen(fetchImpl, tokens.accessToken, {
        gpx,
        name,
        sportTyp,
        externalId: clientId,
      });
      senden(res, 200, { uploadId: ergebnis.uploadId, status: ergebnis.status });
    } catch (e) {
      if (e instanceof StravaFehler) {
        fehler(res, e.message, e.status);
        return;
      }
      throw e;
    }
  }));
}
