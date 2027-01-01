import { test } from 'node:test';
import assert from 'node:assert/strict';
import { erstelleApp } from '../src/server.ts';
import type { Konfig } from '../src/config.ts';
import type { GarminDienste } from '../src/garmin.js';
import { stravaTokensSpeichern } from '../src/strava.ts';
import { FakeDb } from './fake-db.ts';

const STRAVA_KONFIG = {
  clientId: '12345',
  clientSecret: 'strava-test-secret',
  callbackUrl: 'https://beispiel.de/api/strava/callback',
};

function konfigMit(strava: Konfig['strava']): Konfig {
  return {
    port: 0,
    jwtSecret: 'strava-test-jwt-secret',
    pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: 'x' },
    vision: { url: 'http://invalid', key: null, modell: 'm' },
    strava,
    version: 'test',
    sha: 'test',
  };
}

const garminFake: GarminDienste = {
  anmelden: async () => ({ status: 'fehler', meldung: 'nicht genutzt' }),
  bestaetigeMfa: async () => ({ status: 'fehler', meldung: 'nicht genutzt' }),
  profilVorschau: async () => ({ vorschlag: {}, berichte: [] }),
  tokensGueltig: async () => true,
  tagVoll: async (_tokens: string, datum: string) => ({ date: datum }),
  historieVoll: async () => [],
  aktivitaeten: async () => ({ aktivitaeten: [], berichte: [] }),
  aktivitaetDetails: async () => ({ details: null, bericht: { endpunkt: 'Details', ok: true } }),
};

interface StravaAufruf {
  url: string;
  methode: string;
  body: unknown;
  authorization: string | null;
}

/**
 * Strava-Fetch-Mock: beantwortet Token- und Upload-Endpunkte, zeichnet
 * alle Aufrufe auf. Es findet NIE ein echter Strava-Call statt.
 */
function stravaFetchMock(optionen: {
  uploadStatus?: number;
  tokenStatus?: number;
} = {}): { fetchImpl: typeof fetch; aufrufe: StravaAufruf[] } {
  const aufrufe: StravaAufruf[] = [];
  const fetchImpl = (async (input: unknown, init?: { method?: string; body?: unknown; headers?: unknown }) => {
    const url = String(input);
    const kopf = new Headers(init?.headers as Record<string, string> | undefined);
    aufrufe.push({
      url,
      methode: init?.method ?? 'GET',
      body: init?.body,
      authorization: kopf.get('authorization'),
    });
    if (url.includes('/oauth/token')) {
      if (optionen.tokenStatus && optionen.tokenStatus !== 200) {
        return new Response(JSON.stringify({ message: 'Fehler' }), { status: optionen.tokenStatus });
      }
      const felder = new URLSearchParams(String(init?.body ?? ''));
      const erneuerung = felder.get('grant_type') === 'refresh_token';
      return new Response(JSON.stringify({
        access_token: erneuerung ? 'access-neu' : 'access-1',
        refresh_token: erneuerung ? 'refresh-neu' : 'refresh-1',
        expires_at: Math.floor(Date.now() / 1000) + 3600,
        ...(erneuerung ? {} : { athlete: { id: 4242 } }),
      }), { status: 200, headers: { 'Content-Type': 'application/json' } });
    }
    if (url.includes('/api/v3/uploads')) {
      if (optionen.uploadStatus && optionen.uploadStatus !== 200) {
        return new Response(JSON.stringify({ message: 'Fehler' }), { status: optionen.uploadStatus });
      }
      return new Response(JSON.stringify({
        id: 987,
        status: 'Your activity is still being processed.',
      }), { status: 200, headers: { 'Content-Type': 'application/json' } });
    }
    throw new Error(`Unerwarteter Fetch im Test: ${url}`);
  }) as unknown as typeof fetch;
  return { fetchImpl, aufrufe };
}

async function mitServer<T>(
  db: FakeDb,
  konfig: Konfig,
  stravaFetch: typeof fetch,
  fn: (basis: string) => Promise<T>,
): Promise<T> {
  const app = erstelleApp(konfig, db, garminFake, fetch, fetch, {}, stravaFetch);
  const server = app.listen(0);
  await new Promise<void>((resolve) => server.once('listening', resolve));
  const address = server.address();
  const port = typeof address === 'object' && address ? address.port : 0;
  try {
    return await fn(`http://127.0.0.1:${port}`);
  } finally {
    server.close();
  }
}

async function anfrage(
  basis: string,
  methode: string,
  pfad: string,
  body?: unknown,
  token?: string,
): Promise<{ status: number; daten: any; text: string }> {
  const response = await fetch(`${basis}${pfad}`, {
    method: methode,
    headers: {
      ...(body !== undefined ? { 'Content-Type': 'application/json' } : {}),
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    ...(body !== undefined ? { body: JSON.stringify(body) } : {}),
  });
  const text = await response.text();
  let daten: any = null;
  try { daten = JSON.parse(text); } catch { /* HTML-Antworten */ }
  return { status: response.status, daten, text };
}

const PASSWORT = 'sicheres-passwort';

async function registrieren(basis: string, email: string): Promise<any> {
  const r = await anfrage(basis, 'POST', '/api/auth/register', { email, passwort: PASSWORT });
  assert.equal(r.status, 201);
  return r.daten;
}

/** Voller Verbindungsfluss: auth-url holen, Callback mit dem State aufrufen. */
async function verbinden(basis: string, token: string): Promise<void> {
  const urlAntwort = await anfrage(basis, 'GET', '/api/strava/auth-url', undefined, token);
  assert.equal(urlAntwort.status, 200);
  const state = new URL(urlAntwort.daten.url as string).searchParams.get('state');
  assert.ok(state);
  const callback = await anfrage(
    basis, 'GET',
    `/api/strava/callback?code=test-code&state=${encodeURIComponent(state)}`,
  );
  assert.equal(callback.status, 200);
  assert.ok(callback.text.includes('Mit Strava verbunden'));
}

test('Strava dormant ohne Konfiguration: Status, auth-url und Upload melden nicht konfiguriert', async () => {
  const db = new FakeDb();
  const { fetchImpl } = stravaFetchMock();
  await mitServer(db, konfigMit(null), fetchImpl, async (basis) => {
    const user = await registrieren(basis, 'dormant@example.de');
    const status = await anfrage(basis, 'GET', '/api/strava/status', undefined, user.token);
    assert.equal(status.status, 200);
    assert.deepEqual(status.daten, { konfiguriert: false, verbunden: false });

    const authUrl = await anfrage(basis, 'GET', '/api/strava/auth-url', undefined, user.token);
    assert.equal(authUrl.status, 503);
    assert.equal(authUrl.daten.fehler, 'Strava ist nicht konfiguriert.');

    const upload = await anfrage(basis, 'POST', '/api/strava/upload', { clientId: 'akt-123456' }, user.token);
    assert.equal(upload.status, 503);
  });
});

test('Strava-Status: unverbunden, nach Verbindung verbunden mit Athlete-ID, Trennen löst die Verbindung', async () => {
  const db = new FakeDb();
  const { fetchImpl } = stravaFetchMock();
  await mitServer(db, konfigMit(STRAVA_KONFIG), fetchImpl, async (basis) => {
    const user = await registrieren(basis, 'status@example.de');

    const vorher = await anfrage(basis, 'GET', '/api/strava/status', undefined, user.token);
    assert.deepEqual(vorher.daten, { konfiguriert: true, verbunden: false });

    await verbinden(basis, user.token as string);

    const nachher = await anfrage(basis, 'GET', '/api/strava/status', undefined, user.token);
    assert.equal(nachher.daten.konfiguriert, true);
    assert.equal(nachher.daten.verbunden, true);
    assert.equal(nachher.daten.athleteId, '4242');

    const trennen = await anfrage(basis, 'POST', '/api/strava/trennen', undefined, user.token);
    assert.equal(trennen.status, 200);
    assert.deepEqual(trennen.daten, { ok: true });

    const getrennt = await anfrage(basis, 'GET', '/api/strava/status', undefined, user.token);
    assert.equal(getrennt.daten.verbunden, false);
  });
});

test('Strava auth-url enthält client_id, redirect_uri, Scope und State', async () => {
  const db = new FakeDb();
  const { fetchImpl } = stravaFetchMock();
  await mitServer(db, konfigMit(STRAVA_KONFIG), fetchImpl, async (basis) => {
    const user = await registrieren(basis, 'authurl@example.de');
    const antwort = await anfrage(basis, 'GET', '/api/strava/auth-url', undefined, user.token);
    assert.equal(antwort.status, 200);
    const url = new URL(antwort.daten.url as string);
    assert.equal(url.origin + url.pathname, 'https://www.strava.com/oauth/authorize');
    assert.equal(url.searchParams.get('client_id'), '12345');
    assert.equal(url.searchParams.get('redirect_uri'), 'https://beispiel.de/api/strava/callback');
    assert.equal(url.searchParams.get('response_type'), 'code');
    assert.equal(url.searchParams.get('scope'), 'activity:write,activity:read_all');
    const state = url.searchParams.get('state');
    assert.ok(state && state.length >= 32);
    // Serverseitig liegt nur der Hash des States.
    assert.equal(db.stravaStates.size, 1);
    assert.ok(![...db.stravaStates.keys()].includes(state));
  });
});

test('Strava-Callback speichert Tokens verschlüsselt und verbraucht den State', async () => {
  const db = new FakeDb();
  const { fetchImpl, aufrufe } = stravaFetchMock();
  await mitServer(db, konfigMit(STRAVA_KONFIG), fetchImpl, async (basis) => {
    const user = await registrieren(basis, 'callback@example.de');
    const urlAntwort = await anfrage(basis, 'GET', '/api/strava/auth-url', undefined, user.token);
    const state = new URL(urlAntwort.daten.url as string).searchParams.get('state')!;

    const callback = await anfrage(
      basis, 'GET',
      `/api/strava/callback?code=test-code&state=${encodeURIComponent(state)}`,
    );
    assert.equal(callback.status, 200);

    const tokenAufruf = aufrufe.find((a) => a.url.includes('/oauth/token'));
    assert.ok(tokenAufruf);
    const felder = new URLSearchParams(String(tokenAufruf.body));
    assert.equal(felder.get('grant_type'), 'authorization_code');
    assert.equal(felder.get('code'), 'test-code');
    assert.equal(felder.get('client_id'), '12345');

    const gespeichert = db.stravaTokens.get(user.user.id as number);
    assert.ok(gespeichert);
    const enc = String(gespeichert.tokens_enc);
    assert.ok(!enc.includes('access-1'), 'Access-Token darf nicht im Klartext gespeichert sein');
    assert.ok(!enc.includes('refresh-1'), 'Refresh-Token darf nicht im Klartext gespeichert sein');
    assert.equal(gespeichert.athlete_id, '4242');

    // State ist verbraucht: zweiter Callback mit demselben State → 400.
    assert.equal(db.stravaStates.size, 0);
    const zweiter = await anfrage(
      basis, 'GET',
      `/api/strava/callback?code=test-code&state=${encodeURIComponent(state)}`,
    );
    assert.equal(zweiter.status, 400);
  });
});

test('Strava-Callback mit falschem State → 400, ohne Tokens', async () => {
  const db = new FakeDb();
  const { fetchImpl, aufrufe } = stravaFetchMock();
  await mitServer(db, konfigMit(STRAVA_KONFIG), fetchImpl, async (basis) => {
    const user = await registrieren(basis, 'falsch@example.de');
    const callback = await anfrage(
      basis, 'GET',
      '/api/strava/callback?code=test-code&state=voellig-falscher-state',
    );
    assert.equal(callback.status, 400);
    assert.equal(db.stravaTokens.has(user.user.id as number), false);
    assert.equal(aufrufe.filter((a) => a.url.includes('/oauth/token')).length, 0);
  });
});

function aktivitaetSaeen(db: FakeDb, userId: number, clientId: string, track: unknown): void {
  db.tabellen.set('cardio_aktivitaeten', [{
    user_id: userId,
    client_id: clientId,
    typ: 'laufen',
    start_ts: '2027-01-01T08:00:00.000Z',
    track,
    deleted_at: null,
  }]);
}

async function tokensSaeen(db: FakeDb, userId: number, expiresAt: number): Promise<void> {
  await stravaTokensSpeichern(db, userId, {
    accessToken: 'access-alt',
    refreshToken: 'refresh-alt',
    expiresAt,
    athleteId: '4242',
  }, 'strava-test-jwt-secret');
}

test('Strava-Upload sendet GPX per multipart an den Upload-Endpunkt', async () => {
  const db = new FakeDb();
  const { fetchImpl, aufrufe } = stravaFetchMock();
  await mitServer(db, konfigMit(STRAVA_KONFIG), fetchImpl, async (basis) => {
    const user = await registrieren(basis, 'upload@example.de');
    const userId = user.user.id as number;
    await tokensSaeen(db, userId, Math.floor(Date.now() / 1000) + 3600);
    aktivitaetSaeen(db, userId, 'akt-123456', JSON.stringify([[48.1, 11.5], [48.2, 11.6, 500]]));

    const antwort = await anfrage(basis, 'POST', '/api/strava/upload', { clientId: 'akt-123456' }, user.token);
    assert.equal(antwort.status, 200);
    assert.equal(antwort.daten.uploadId, 987);

    const upload = aufrufe.find((a) => a.url.includes('/api/v3/uploads'));
    assert.ok(upload);
    assert.equal(upload.authorization, 'Bearer access-alt');
    const formular = upload.body as FormData;
    assert.equal(formular.get('data_type'), 'gpx');
    assert.equal(formular.get('sport_type'), 'Run');
    assert.ok(String(formular.get('name')).includes('laufen'));
    const datei = formular.get('file') as Blob;
    const gpx = await datei.text();
    assert.ok(gpx.includes('<trkpt lat="48.100000" lon="11.500000"/>'));
    assert.ok(gpx.includes('<trkpt lat="48.200000" lon="11.600000">'));
    assert.ok(gpx.includes('<ele>500.0</ele>'));
  });
});

test('Strava-Upload erneuert ein abgelaufenes Token vor dem Upload', async () => {
  const db = new FakeDb();
  const { fetchImpl, aufrufe } = stravaFetchMock();
  await mitServer(db, konfigMit(STRAVA_KONFIG), fetchImpl, async (basis) => {
    const user = await registrieren(basis, 'refresh@example.de');
    const userId = user.user.id as number;
    await tokensSaeen(db, userId, Math.floor(Date.now() / 1000) - 10);
    aktivitaetSaeen(db, userId, 'akt-123456', JSON.stringify([[48.1, 11.5]]));

    const antwort = await anfrage(basis, 'POST', '/api/strava/upload', { clientId: 'akt-123456' }, user.token);
    assert.equal(antwort.status, 200);

    const tokenAufruf = aufrufe.find((a) => a.url.includes('/oauth/token'));
    assert.ok(tokenAufruf);
    const felder = new URLSearchParams(String(tokenAufruf.body));
    assert.equal(felder.get('grant_type'), 'refresh_token');
    assert.equal(felder.get('refresh_token'), 'refresh-alt');

    const upload = aufrufe.find((a) => a.url.includes('/api/v3/uploads'));
    assert.equal(upload?.authorization, 'Bearer access-neu');
  });
});

test('Strava-Upload: Strava-429 wird als 429 durchgereicht', async () => {
  const db = new FakeDb();
  const { fetchImpl } = stravaFetchMock({ uploadStatus: 429 });
  await mitServer(db, konfigMit(STRAVA_KONFIG), fetchImpl, async (basis) => {
    const user = await registrieren(basis, 'limit@example.de');
    const userId = user.user.id as number;
    await tokensSaeen(db, userId, Math.floor(Date.now() / 1000) + 3600);
    aktivitaetSaeen(db, userId, 'akt-123456', JSON.stringify([[48.1, 11.5]]));

    const antwort = await anfrage(basis, 'POST', '/api/strava/upload', { clientId: 'akt-123456' }, user.token);
    assert.equal(antwort.status, 429);
  });
});

test('Strava-Upload: fremde clientId → 404, leerer Track → 400, nicht verbunden → 409', async () => {
  const db = new FakeDb();
  const { fetchImpl } = stravaFetchMock();
  await mitServer(db, konfigMit(STRAVA_KONFIG), fetchImpl, async (basis) => {
    const user = await registrieren(basis, 'fehler@example.de');
    const userId = user.user.id as number;
    const fremd = await registrieren(basis, 'fremd@example.de');
    aktivitaetSaeen(db, fremd.user.id as number, 'akt-fremd1', JSON.stringify([[48.1, 11.5]]));

    // Nicht verbunden → 409.
    const nichtVerbunden = await anfrage(basis, 'POST', '/api/strava/upload', { clientId: 'akt-fremd1' }, user.token);
    assert.equal(nichtVerbunden.status, 409);

    await tokensSaeen(db, userId, Math.floor(Date.now() / 1000) + 3600);

    // Aktivität gehört einem anderen Nutzer → 404.
    const fremde = await anfrage(basis, 'POST', '/api/strava/upload', { clientId: 'akt-fremd1' }, user.token);
    assert.equal(fremde.status, 404);

    // Eigene Aktivität mit leerem Track → 400.
    aktivitaetSaeen(db, userId, 'akt-leer12', JSON.stringify([]));
    const leer = await anfrage(basis, 'POST', '/api/strava/upload', { clientId: 'akt-leer12' }, user.token);
    assert.equal(leer.status, 400);
  });
});
