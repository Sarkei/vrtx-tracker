/**
 * Live-Smoke (Vollprüfung, Gate vor jedem Release — siehe PRUEFUNG.md):
 * Startet den echten Server (Fake-DB statt Postgres) plus einen lokalen
 * KI-Stub als Mistral-Ersatz und läuft die Kernrouten einmal real durch:
 * Auth, Konto-Lebenszyklus, Sync-Pull, Export, Ernährung (Foto/Text mit
 * Stub-Upstream), Garmin-Status, Strava dormant. Ausgabe: Route → Status.
 * OFF-abhängige Routen (Suche/Barcode) sind bewusst nicht Teil des Walks
 * (Netzwerk); sie sind per Unit-Tests auf die Normalisierung abgedeckt.
 */
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createServer, type Server } from 'node:http';
import { erstelleApp } from '../src/server.ts';
import type { Konfig } from '../src/config.ts';
import { FakeDb } from './fake-db.ts';

// Echte 8x8-PNG (100 Base64-Zeichen = Schema-Minimum der Foto-Route).
const BILD =
  'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAEUlEQVR4nGM4ISeHFTEMLQkAkL9BAbKfPiIAAAAASUVORK5CYII=';

/** Lokaler Mistral-Ersatz: Vision-Anfragen (mit image_url) bekommen ein
 * Gericht, Text-Anfragen eine geschätzte Lebensmittel-Liste. */
function kiStubStarten(): Promise<{ server: Server; url: string }> {
  const server = createServer((req, res) => {
    let body = '';
    req.on('data', (chunk) => (body += chunk));
    req.on('end', () => {
      const istVision = body.includes('image_url');
      const inhalt = istVision
        ? {
            gerichte: [
              {
                name: 'Pizza Margherita',
                menge_g: 450,
                kcal: 1050,
                eiweiss_g: 45,
                kohlenhydrate_g: 110,
                fett_g: 45,
              },
            ],
            hinweis: 'Stub-Antwort',
          }
        : {
            lebensmittel: [
              {
                name: 'Spaghetti Bolognese',
                gramm: 380,
                portionAmount: null,
                portionUnit: null,
                kcal: 640,
                eiweiss: 28,
                kohlenhydrate: 78,
                fett: 22,
                ballaststoffe: null,
                zucker: null,
                salz: null,
                konfidenz: 0.45,
                hinweis: null,
                mengeGeschaetzt: true,
              },
            ],
            hinweis: 'Stub-Antwort',
          };
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(
        JSON.stringify({
          choices: [{ message: { content: JSON.stringify(inhalt) } }],
        }),
      );
    });
  });
  return new Promise((resolve) => {
    server.listen(0, '127.0.0.1', () => {
      const adresse = server.address();
      const port = typeof adresse === 'object' && adresse ? adresse.port : 0;
      resolve({ server, url: `http://127.0.0.1:${port}/v1/chat/completions` });
    });
  });
}

test('Live-Smoke: alle Kernrouten antworten wie erwartet', async () => {
  const stub = await kiStubStarten();
  const konfig: Konfig = {
    port: 0,
    jwtSecret: 'live-smoke-secret',
    pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: 'x' },
    vision: { url: stub.url, key: 'stub-key', modell: 'stub-modell' },
    version: 'live-smoke',
    sha: 'live-smoke',
    textAi: {
      url: stub.url,
      key: 'stub-key',
      modell: 'stub-modell',
      timeoutMs: 5000,
      allowedHosts: ['127.0.0.1'],
    },
  };
  const app = erstelleApp(konfig, new FakeDb());
  const server = app.listen(0);
  await new Promise<void>((erf) => server.once('listening', erf));
  const adresse = server.address();
  const basis = `http://127.0.0.1:${typeof adresse === 'object' && adresse ? adresse.port : 0}`;
  const ergebnisse: Array<[string, number]> = [];
  const post = async (
    pfad: string,
    body: unknown,
    token?: string,
  ): Promise<{ status: number; daten: Record<string, unknown> }> => {
    const res = await fetch(basis + pfad, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
      },
      body: JSON.stringify(body),
    });
    ergebnisse.push([`POST ${pfad}`, res.status]);
    return {
      status: res.status,
      daten: (await res.json().catch(() => ({}))) as Record<string, unknown>,
    };
  };
  const get = async (
    pfad: string,
    token?: string,
  ): Promise<{ status: number; daten: Record<string, unknown> }> => {
    const res = await fetch(basis + pfad, {
      headers: token ? { Authorization: `Bearer ${token}` } : {},
    });
    ergebnisse.push([`GET ${pfad}`, res.status]);
    return {
      status: res.status,
      daten: (await res.json().catch(() => ({}))) as Record<string, unknown>,
    };
  };

  try {
    // Auth + Konto
    const reg = await post('/api/auth/register', {
      email: 'smoke@vrtx.test',
      passwort: 'super-geheim-9',
    });
    assert.equal(reg.status, 201);
    const token = String(reg.daten.token ?? '');
    assert.ok(token.length > 20);
    const login = await post('/api/auth/login', {
      email: 'smoke@vrtx.test',
      passwort: 'super-geheim-9',
    });
    assert.equal(login.status, 200);
    const me = await get('/api/auth/me', token);
    assert.equal(me.status, 200);

    // Garmin (unverbunden) + Strava (dormant)
    const gStatus = await get('/api/garmin/status', token);
    assert.equal(gStatus.status, 200);
    assert.equal(gStatus.daten.verbunden, false);
    const gSync = await post('/api/garmin/sync', { tage: 7 }, token);
    assert.equal(gSync.status, 409);
    const gReihe = await get(
      '/api/garmin/reihe?von=2026-12-01&bis=2026-12-31',
      token,
    );
    assert.equal(gReihe.status, 200);
    const sStatus = await get('/api/strava/status', token);
    assert.equal(sStatus.status, 200);
    assert.equal(sStatus.daten.konfiguriert, false);
    const sAuth = await get('/api/strava/auth-url', token);
    assert.equal(sAuth.status, 503);

    // Ernährung: Foto (Stub-Vision) + Text (Stub, mit Schätzung)
    const foto = await post(
      '/api/ernaehrung/foto',
      { bildBase64: BILD, mimeType: 'image/png' },
      token,
    );
    assert.equal(foto.status, 200);
    const gerichte = foto.daten.gerichte as Array<{ name: string }>;
    assert.equal(gerichte[0]?.name, 'Pizza Margherita');
    const text = await post(
      '/api/ernaehrung/text',
      { text: 'Spaghetti Bolognese' },
      token,
    );
    assert.equal(text.status, 200);
    const lebensmittel = text.daten.lebensmittel as Array<{
      name: string;
      mengeGeschaetzt?: boolean;
      kcal: number;
    }>;
    assert.equal(lebensmittel[0]?.name, 'Spaghetti Bolognese');
    assert.equal(lebensmittel[0]?.mengeGeschaetzt, true);
    assert.equal(lebensmittel[0]?.kcal, 640);

    // Eigenes Lebensmittel anlegen + listen
    const eigenes = await post(
      '/api/ernaehrung/lebensmittel',
      { name: 'Smoke-Hafer', kcal100: 370, eiweiss100: 13 },
      token,
    );
    assert.ok(eigenes.status < 300, `eigenes Lebensmittel: ${eigenes.status}`);
    const liste = await get('/api/ernaehrung/lebensmittel', token);
    assert.equal(liste.status, 200);

    // Sync-Pull + Konto-Export
    const pull = await get('/api/sync/pull?seit=2020-01-01T00:00:00.000Z', token);
    assert.equal(pull.status, 200);
    const exportRes = await fetch(`${basis}/api/konto/export`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    ergebnisse.push(['GET /api/konto/export', exportRes.status]);
    assert.equal(exportRes.status, 200);
    await exportRes.arrayBuffer();

    // Passwort ändern + mit neuem Passwort einloggen
    const pw = await post(
      '/api/auth/passwort',
      { passwort: 'neu-geheim-10', aktuellesPasswort: 'super-geheim-9' },
      token,
    );
    assert.equal(pw.status, 200);
    const loginNeu = await post('/api/auth/login', {
      email: 'smoke@vrtx.test',
      passwort: 'neu-geheim-10',
    });
    assert.equal(loginNeu.status, 200);
    // Der Passwortwechsel widerruft alte Access-Tokens (Token-Version) —
    // fuer die Loeschung zaehlt nur der frische Login.
    const tokenNeu = String(loginNeu.daten.token ?? '');
    assert.ok(tokenNeu.length > 20);

    // Konto löschen (mit Passwort-Bestätigung)
    const del = await fetch(`${basis}/api/konto`, {
      method: 'DELETE',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${tokenNeu}`,
      },
      body: JSON.stringify({ passwort: 'neu-geheim-10' }),
    });
    ergebnisse.push(['DELETE /api/konto', del.status]);
    assert.equal(del.status, 200);
    const loginTot = await post('/api/auth/login', {
      email: 'smoke@vrtx.test',
      passwort: 'neu-geheim-10',
    });
    assert.equal(loginTot.status, 401);
  } finally {
    server.close();
    stub.server.close();
    // Ergebnisliste kompakt ausgeben (Gate-Nachweis in PRUEFUNG.md).
    for (const [route, status] of ergebnisse) {
      console.log(`  ${route} -> ${status}`);
    }
  }
});
