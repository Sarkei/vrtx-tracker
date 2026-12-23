/**
 * Route-Smoke: alle Kernrouten gegen eine Fake-DB, ohne Postgres.
 * Das Muster stammt aus dem Bestandsprojekt (Phase 0, Route-Smoke-Test).
 */
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { erstelleApp } from '../src/server.ts';
import type { DbClient } from '../src/db.ts';
import type { Konfig } from '../src/config.ts';

interface FakeZeile {
  [spalte: string]: unknown;
}

class FakeDb implements DbClient {
  users = new Map<string, FakeZeile>();
  inserts: string[] = [];

  async query(text: string, _params?: unknown[]): Promise<{ rows: FakeZeile[]; rowCount: number }> {
    const sql = text.trim();
    this.inserts.push(sql.slice(0, 60));
    if (sql.startsWith('INSERT INTO users')) {
      const email = String(_params?.[0] ?? '');
      this.users.set(email, { id: 1, email, passwort_hash: _params?.[1] });
      return { rows: [{ id: 1 }], rowCount: 1 };
    }
    if (sql.startsWith('SELECT id, passwort_hash FROM users')) {
      const zeile = this.users.get(String(_params?.[0] ?? ''));
      return { rows: zeile ? [zeile] : [], rowCount: zeile ? 1 : 0 };
    }
    if (sql.startsWith('SELECT tokens_enc FROM garmin_tokens')) {
      return { rows: [], rowCount: 0 };
    }
    if (sql.startsWith('INSERT INTO trainings_sess')) {
      return { rows: [{ id: 7 }], rowCount: 1 };
    }
    if (sql.startsWith('SELECT') && sql.includes('eigene_lebensmittel')) {
      return { rows: [], rowCount: 0 };
    }
    return { rows: [], rowCount: 0 };
  }
}

const konfig: Konfig = {
  port: 0,
  jwtSecret: 'smoke-secret',
  pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: 'x' },
  vision: { url: 'http://invalid', key: null, modell: 'm' },
  version: 'smoke',
  sha: 'testscha',
};

async function mitServer<T>(fn: (basis: string) => Promise<T>): Promise<T> {
  const db = new FakeDb();
  const app = erstelleApp(konfig, db);
  const server = app.listen(0);
  await new Promise<void>((erf) => server.once('listening', erf));
  const adresse = server.address();
  const port = typeof adresse === 'object' && adresse ? adresse.port : 0;
  try {
    return await fn(`http://127.0.0.1:${port}`);
  } finally {
    server.close();
  }
}

test('Smoke: Ping liefert Version und SHA', async () => {
  await mitServer(async (basis) => {
    const res = await fetch(`${basis}/api/ping`);
    assert.equal(res.status, 200);
    const daten = (await res.json()) as { ok: boolean; version: string; sha: string };
    assert.equal(daten.ok, true);
    assert.equal(daten.version, 'smoke');
    assert.equal(daten.sha, 'testscha');
  });
});

test('Smoke: unbekannter Endpunkt antwortet 404', async () => {
  await mitServer(async (basis) => {
    const res = await fetch(`${basis}/api/gibtsnicht`);
    assert.equal(res.status, 404);
  });
});

test('Smoke: Register und Login, falsches Passwort abgewiesen', async () => {
  await mitServer(async (basis) => {
    const reg = await fetch(`${basis}/api/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'tim@vrtx.test', passwort: 'super-geheim-9' }),
    });
    assert.equal(reg.status, 201);
    const { token } = (await reg.json()) as { token: string };
    assert.ok(token.length > 20);

    const loginOk = await fetch(`${basis}/api/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'tim@vrtx.test', passwort: 'super-geheim-9' }),
    });
    assert.equal(loginOk.status, 200);

    const loginFalsch = await fetch(`${basis}/api/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'tim@vrtx.test', passwort: 'falsch-falsch' }),
    });
    assert.equal(loginFalsch.status, 401);

    const ohneAuth = await fetch(`${basis}/api/garmin/status`);
    assert.equal(ohneAuth.status, 401);

    const status = await fetch(`${basis}/api/garmin/status`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    assert.equal(status.status, 200);
    const daten = (await status.json()) as { verbunden: boolean };
    assert.equal(daten.verbunden, false);
  });
});

test('Smoke: Register ohne Passwort abgewiesen', async () => {
  await mitServer(async (basis) => {
    const res = await fetch(`${basis}/api/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'x@y.de', passwort: 'kurz' }),
    });
    assert.equal(res.status, 400);
  });
});

test('Smoke: Training-Sync speichert Session mit Sätzen', async () => {
  await mitServer(async (basis) => {
    const reg = await fetch(`${basis}/api/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'sync@vrtx.test', passwort: 'super-geheim-9' }),
    });
    const { token } = (await reg.json()) as { token: string };
    const res = await fetch(`${basis}/api/sync/training`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
      body: JSON.stringify({
        sessions: [
          {
            clientId: 'test-session-1',
            name: 'Oberkörper',
            startIso: '2026-12-23T18:00:00+01:00',
            saetze: [
              { uebung: 'Bankdrücken', satzNr: 1, wiederholungen: 8, gewichtKg: 80 },
            ],
          },
        ],
      }),
    });
    assert.equal(res.status, 200);
    const daten = (await res.json()) as { gespeichert: number };
    assert.equal(daten.gespeichert, 1);
  });
});

test('Smoke: unvollständiger Cardio-Push abgewiesen', async () => {
  await mitServer(async (basis) => {
    const reg = await fetch(`${basis}/api/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'cardio@vrtx.test', passwort: 'super-geheim-9' }),
    });
    const { token } = (await reg.json()) as { token: string };
    const res = await fetch(`${basis}/api/sync/cardio`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
      body: JSON.stringify({ aktivitaeten: [{ clientId: 'x' }] }),
    });
    assert.equal(res.status, 400);
  });
});

test('Smoke: Foto-Analyse ohne Key antwortet 503', async () => {
  await mitServer(async (basis) => {
    const reg = await fetch(`${basis}/api/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'foto@vrtx.test', passwort: 'super-geheim-9' }),
    });
    const { token } = (await reg.json()) as { token: string };
    const res = await fetch(`${basis}/api/ernaehrung/foto`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
      body: JSON.stringify({ bildBase64: 'a'.repeat(500) }),
    });
    assert.equal(res.status, 503);
  });
});

test('Smoke: Garmin-Login unverbunden abgewiesen', async () => {
  await mitServer(async (basis) => {
    const reg = await fetch(`${basis}/api/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'garmin@vrtx.test', passwort: 'super-geheim-9' }),
    });
    const { token } = (await reg.json()) as { token: string };
    const res = await fetch(`${basis}/api/garmin/sync`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
      body: JSON.stringify({}),
    });
    assert.equal(res.status, 409);
  });
});
