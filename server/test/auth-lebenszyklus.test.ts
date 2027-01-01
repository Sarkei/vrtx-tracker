import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomBytes } from 'crypto';
import { erstelleApp } from '../src/server.ts';
import { liesKonfig, type Konfig } from '../src/config.ts';
import { ACCESS_TOKEN_TTL_SEK, jwtVerify } from '../src/jwt.ts';
import {
  entschluesseln,
  schluesselAusEncryptionKey,
  verschluesseln,
} from '../src/krypto.ts';
import { tokensLaden, tokensSpeichern } from '../src/garmin-store.ts';
import type { GarminDienste } from '../src/garmin.js';
import { FakeDb } from './fake-db.ts';

const konfig: Konfig = {
  port: 0,
  jwtSecret: 'auth-lebenszyklus-test-secret',
  pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: 'x' },
  vision: { url: 'http://invalid', key: null, modell: 'm' },
  version: 'test',
  sha: 'test',
};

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

async function mitServer<T>(db: FakeDb, fn: (basis: string) => Promise<T>): Promise<T> {
  const app = erstelleApp(konfig, db, garminFake);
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
): Promise<{ status: number; daten: any }> {
  const response = await fetch(`${basis}${pfad}`, {
    method: methode,
    headers: {
      ...(body !== undefined ? { 'Content-Type': 'application/json' } : {}),
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    ...(body !== undefined ? { body: JSON.stringify(body) } : {}),
  });
  return { status: response.status, daten: await response.json() };
}

async function registrieren(basis: string, email: string): Promise<any> {
  const r = await anfrage(basis, 'POST', '/api/auth/register', {
    email, passwort: 'sicheres-passwort',
  });
  assert.equal(r.status, 201);
  return r.daten;
}

test('F6 Refresh-Flow: Login gibt Refresh-Token aus, Refresh rotiert, altes Token wird ungültig', async () => {
  const db = new FakeDb();
  await mitServer(db, async (basis) => {
    const login = await registrieren(basis, 'refresh@example.de');
    assert.ok(typeof login.refreshToken === 'string' && login.refreshToken.length >= 20);
    // Serverseitig liegt nur der Hash, nie das Klartext-Token.
    assert.equal(db.refreshTokens.size, 1);
    assert.ok(![...db.refreshTokens.keys()].includes(login.refreshToken));

    const erneuert = await anfrage(basis, 'POST', '/api/auth/refresh', {
      refreshToken: login.refreshToken,
    });
    assert.equal(erneuert.status, 200);
    assert.ok(erneuert.daten.token);
    assert.ok(erneuert.daten.refreshToken);
    assert.notEqual(erneuert.daten.refreshToken, login.refreshToken);

    // Das rotierte (alte) Refresh-Token ist ungültig.
    const alt = await anfrage(basis, 'POST', '/api/auth/refresh', {
      refreshToken: login.refreshToken,
    });
    assert.equal(alt.status, 401);

    // Das neue Access-Token funktioniert.
    const me = await anfrage(basis, 'GET', '/api/auth/me', undefined, erneuert.daten.token);
    assert.equal(me.status, 200);
  });
});

test('F6 Refresh-Reuse widerruft alle Refresh-Tokens des Nutzers', async () => {
  const db = new FakeDb();
  await mitServer(db, async (basis) => {
    const login = await registrieren(basis, 'reuse@example.de');
    const erneuert = await anfrage(basis, 'POST', '/api/auth/refresh', {
      refreshToken: login.refreshToken,
    });
    assert.equal(erneuert.status, 200);

    // Angreifer spielt das bereits rotierte Token erneut vor.
    const reuse = await anfrage(basis, 'POST', '/api/auth/refresh', {
      refreshToken: login.refreshToken,
    });
    assert.equal(reuse.status, 401);

    // Danach ist auch das legitime Nachfolge-Token widerrufen.
    const folge = await anfrage(basis, 'POST', '/api/auth/refresh', {
      refreshToken: erneuert.daten.refreshToken,
    });
    assert.equal(folge.status, 401);
  });
});

test('F6 Logout widerruft das Refresh-Token, unbekannte Tokens bleiben ohne Orakel', async () => {
  const db = new FakeDb();
  await mitServer(db, async (basis) => {
    const login = await registrieren(basis, 'logout@example.de');
    const logout = await anfrage(basis, 'POST', '/api/auth/logout', {
      refreshToken: login.refreshToken,
    });
    assert.equal(logout.status, 200);
    const danach = await anfrage(basis, 'POST', '/api/auth/refresh', {
      refreshToken: login.refreshToken,
    });
    assert.equal(danach.status, 401);

    const unbekannt = await anfrage(basis, 'POST', '/api/auth/logout', {
      refreshToken: 'voellig-unbekanntes-token-123456',
    });
    assert.equal(unbekannt.status, 200);
  });
});

test('F6 Access-Token läuft nach 7 Tagen ab und trägt die Token-Version', async () => {
  const db = new FakeDb();
  await mitServer(db, async (basis) => {
    const login = await registrieren(basis, 'ttl@example.de');
    const payload = jwtVerify(login.token, konfig.jwtSecret);
    assert.ok(payload);
    assert.equal(payload.exp - payload.iat, ACCESS_TOKEN_TTL_SEK);
    assert.equal(ACCESS_TOKEN_TTL_SEK, 7 * 24 * 60 * 60);
    assert.equal(payload.tv, 0);
  });
});

test('F6 Token-Version: Passwortwechsel entwertet alte Access- und Refresh-Tokens', async () => {
  const db = new FakeDb();
  await mitServer(db, async (basis) => {
    const login = await registrieren(basis, 'version@example.de');
    const vorher = await anfrage(basis, 'GET', '/api/auth/me', undefined, login.token);
    assert.equal(vorher.status, 200);

    const wechsel = await anfrage(basis, 'POST', '/api/auth/passwort', {
      passwort: 'neues-sicheres-passwort',
      aktuellesPasswort: 'sicheres-passwort',
    }, login.token);
    assert.equal(wechsel.status, 200);
    assert.ok(wechsel.daten.token);
    assert.notEqual(wechsel.daten.token, login.token);

    // Altes Access-Token: Version 0 gegen DB-Version 1 → 401.
    const alt = await anfrage(basis, 'GET', '/api/auth/me', undefined, login.token);
    assert.equal(alt.status, 401);
    // Altes Refresh-Token wurde ebenfalls widerrufen.
    const altRefresh = await anfrage(basis, 'POST', '/api/auth/refresh', {
      refreshToken: login.refreshToken,
    });
    assert.equal(altRefresh.status, 401);
    // Das frische Token aus der Passwort-Antwort funktioniert (Version 1).
    const neu = await anfrage(basis, 'GET', '/api/auth/me', undefined, wechsel.daten.token);
    assert.equal(neu.status, 200);
    const payload = jwtVerify(wechsel.daten.token, konfig.jwtSecret);
    assert.equal(payload?.tv, 1);
  });
});

test('F6 Krypto-Fallback: mit Alt-Key verschlüsselter Wert bleibt mit ENCRYPTION_KEY lesbar', () => {
  const jwtSecret = 'jwt-secret-altbestand';
  const encryptionKey = 'neuer-getrennter-schluessel';
  const klartext = JSON.stringify({ access_token: 'garmin-token', expires_at: 100 });

  // Bestand: ohne ENCRYPTION_KEY verschlüsselt (Ableitung aus JWT_SECRET).
  const altVerschluesselt = verschluesseln(klartext, jwtSecret);
  // Mit gesetztem ENCRYPTION_KEY muss der Bestandswert weiter lesbar sein.
  assert.equal(entschluesseln(altVerschluesselt, jwtSecret, encryptionKey), klartext);

  // Neu-Verschlüsselung nutzt den neuen Key …
  const neuVerschluesselt = verschluesseln(klartext, jwtSecret, encryptionKey);
  assert.equal(entschluesseln(neuVerschluesselt, jwtSecret, encryptionKey), klartext);
  // … und ist mit der reinen Alt-Ableitung NICHT mehr lesbar.
  assert.throws(() => entschluesseln(neuVerschluesselt, jwtSecret));
});

test('F6 Krypto: Base64-Schlüssel mit 32 Byte wird direkt genutzt', () => {
  const roh = randomBytes(32);
  assert.ok(schluesselAusEncryptionKey(roh.toString('base64')).equals(roh));
  // Andere Werte werden deterministisch per SHA-256 abgeleitet.
  assert.equal(schluesselAusEncryptionKey('passphrase').length, 32);
  assert.ok(
    schluesselAusEncryptionKey('passphrase').equals(schluesselAusEncryptionKey('passphrase')),
  );
});

test('F6 Garmin-Store: Alt-verschlüsselte Tokens bleiben mit ENCRYPTION_KEY lesbar', async () => {
  const db = new FakeDb();
  const klartext = JSON.stringify({ access_token: 'bestand' });
  // Bestand ohne ENCRYPTION_KEY speichern (Konfig ohne encryptionKey).
  await tokensSpeichern(db, 5, klartext, konfig.jwtSecret);
  // Lesen mit gesetztem ENCRYPTION_KEY fällt auf den Alt-Key zurück.
  const mitNeu = { ...konfig, encryptionKey: 'getrennter-schluessel' };
  assert.equal(await tokensLaden(db, 5, mitNeu.jwtSecret, mitNeu.encryptionKey), klartext);
  // Neu speichern nutzt den neuen Key, bleibt aber im selben Pfad lesbar.
  await tokensSpeichern(db, 5, klartext, mitNeu.jwtSecret, mitNeu.encryptionKey);
  assert.equal(await tokensLaden(db, 5, mitNeu.jwtSecret, mitNeu.encryptionKey), klartext);
});

test('F6 Konfig: JWT_SECRET unter 32 Zeichen bricht den Start ab', () => {
  const sicherung = { ...process.env };
  try {
    process.env.JWT_SECRET = 'viel-zu-kurz';
    process.env.PGPASSWORD = 'x';
    delete process.env.ENCRYPTION_KEY;
    assert.throws(() => liesKonfig(), /JWT_SECRET ist zu kurz/);

    process.env.JWT_SECRET = 'a'.repeat(64);
    const ohneKey = liesKonfig();
    assert.equal(ohneKey.encryptionKey, null);

    process.env.ENCRYPTION_KEY = 'getrennter-schluessel';
    const mitKey = liesKonfig();
    assert.equal(mitKey.encryptionKey, 'getrennter-schluessel');
  } finally {
    for (const schluessel of Object.keys(process.env)) {
      if (!(schluessel in sicherung)) delete process.env[schluessel];
    }
    Object.assign(process.env, sicherung);
  }
});
