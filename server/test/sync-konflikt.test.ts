import { test } from 'node:test';
import assert from 'node:assert/strict';
import { erstelleApp } from '../src/server.ts';
import type { Konfig } from '../src/config.ts';
import { entscheideSyncKonflikt, zeitInMs } from '../src/sync-konflikt.ts';
import { FakeDb } from './fake-db.ts';

const konfig: Konfig = {
  port: 0,
  jwtSecret: 'sync-konflikt-secret',
  pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: 'x' },
  vision: { url: 'http://invalid', key: null, modell: 'm' },
  version: 'test',
  sha: 'test',
};

const ALT = Date.parse('2026-12-29T10:00:00Z');
const MITTE = Date.parse('2026-12-30T10:00:00Z');
const NEU = Date.parse('2026-12-31T10:00:00Z');

test('F7 Entscheidung: älterer Push verliert gegen neueren Bestand', () => {
  assert.equal(entscheideSyncKonflikt({
    eingehendMs: ALT, bestandUpdatedMs: MITTE, bestandDeletedMs: null, tombstoneMs: null,
  }), 'bestand-neuer');
  // Gleich alt ist nicht strikt neuer und verliert ebenfalls.
  assert.equal(entscheideSyncKonflikt({
    eingehendMs: MITTE, bestandUpdatedMs: MITTE, bestandDeletedMs: null, tombstoneMs: null,
  }), 'bestand-neuer');
});

test('F7 Entscheidung: Tombstone gewinnt gegen alten Push, kein Wiederbeleben', () => {
  assert.equal(entscheideSyncKonflikt({
    eingehendMs: ALT, bestandUpdatedMs: null, bestandDeletedMs: null, tombstoneMs: MITTE,
  }), 'tombstone');
  assert.equal(entscheideSyncKonflikt({
    eingehendMs: MITTE, bestandUpdatedMs: null, bestandDeletedMs: null, tombstoneMs: MITTE,
  }), 'tombstone');
  // Gelöschter Bestand ohne separaten Tombstone verhält sich gleich.
  assert.equal(entscheideSyncKonflikt({
    eingehendMs: ALT, bestandUpdatedMs: MITTE, bestandDeletedMs: MITTE, tombstoneMs: null,
  }), 'tombstone');
});

test('F7 Entscheidung: neuerer Push gewinnt gegen Bestand', () => {
  assert.equal(entscheideSyncKonflikt({
    eingehendMs: NEU, bestandUpdatedMs: MITTE, bestandDeletedMs: null, tombstoneMs: null,
  }), 'speichern');
  assert.equal(entscheideSyncKonflikt({
    eingehendMs: NEU, bestandUpdatedMs: null, bestandDeletedMs: null, tombstoneMs: null,
  }), 'speichern');
});

test('F7 Entscheidung: echt neuerer Push nach Delete gewinnt gegen Tombstone', () => {
  assert.equal(entscheideSyncKonflikt({
    eingehendMs: NEU, bestandUpdatedMs: MITTE, bestandDeletedMs: MITTE, tombstoneMs: MITTE,
  }), 'speichern');
});

test('F7 zeitInMs liest Date, ISO-Text und verwirft Ungültiges', () => {
  assert.equal(zeitInMs(new Date(NEU)), NEU);
  assert.equal(zeitInMs('2026-12-31T10:00:00Z'), NEU);
  assert.equal(zeitInMs(null), null);
  assert.equal(zeitInMs('kein-datum'), null);
  assert.equal(zeitInMs({}), null);
});

async function mitServer(fn: (basis: string, db: FakeDb, token: string) => Promise<void>): Promise<void> {
  const db = new FakeDb();
  const app = erstelleApp(konfig, db);
  const server = app.listen(0);
  await new Promise<void>((resolve) => server.once('listening', resolve));
  const adresse = server.address();
  const port = typeof adresse === 'object' && adresse ? adresse.port : 0;
  const basis = 'http://127.0.0.1:' + port;
  try {
    const reg = await fetch(basis + '/api/auth/register', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'konflikt@vrtx.test', passwort: 'super-geheim-9' }),
    });
    const { token } = (await reg.json()) as { token: string };
    await fn(basis, db, token);
  } finally {
    server.close();
  }
}

function post(basis: string, token: string, pfad: string, body: unknown): Promise<Response> {
  return fetch(basis + pfad, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + token },
    body: JSON.stringify(body),
  });
}

function vorlage(clientId: string, updatedIso: string): unknown {
  return {
    vorlagen: [{
      clientId, name: 'Vorlage ' + clientId, estimatedMinutes: 45,
      updatedIso, uebungen: [],
    }],
  };
}

test('F7 Route: älterer Push verliert gegen neueren Bestand (kein Upsert)', async () => {
  await mitServer(async (basis, db, token) => {
    db.syncBestand.set('training_vorlagen|1|template-f7-alt', {
      updated_at: '2026-12-30T10:00:00Z', deleted_at: null,
    });
    const res = await post(basis, token, '/api/sync/trainingsvorlagen',
      vorlage('template-f7-alt', '2026-12-29T10:00:00Z'));
    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), { gespeichert: 0 });
    assert.ok(!db.queries.some((q) => q.text.includes('INSERT INTO training_vorlagen (')));
  });
});

test('F7 Route: Tombstone gewinnt gegen alten Push (kein Wiederbeleben)', async () => {
  await mitServer(async (basis, db, token) => {
    db.syncTombstones.set('1|readiness_check|ready-f7-alt', '2026-12-30T10:00:00Z');
    db.syncBestand.set('readiness_checks|1|ready-f7-alt', {
      updated_at: '2026-12-30T10:00:00Z', deleted_at: '2026-12-30T10:00:00Z',
    });
    const res = await post(basis, token, '/api/sync/readiness', {
      checks: [{
        clientId: 'ready-f7-alt', tagYmd: '2026-12-29', score: 55,
        updatedIso: '2026-12-29T10:00:00Z',
      }],
      loeschungen: [],
    });
    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), { gespeichert: 0, geloescht: 0 });
    assert.ok(!db.queries.some((q) => q.text.includes('INSERT INTO readiness_checks')));
  });
});

test('F7 Route: neuerer Push gewinnt gegen Bestand, Upsert trägt SQL-Guard', async () => {
  await mitServer(async (basis, db, token) => {
    db.syncBestand.set('training_vorlagen|1|template-f7-neu', {
      updated_at: '2026-12-29T10:00:00Z', deleted_at: null,
    });
    const res = await post(basis, token, '/api/sync/trainingsvorlagen',
      vorlage('template-f7-neu', '2026-12-31T10:00:00Z'));
    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), { gespeichert: 1 });
    const insert = db.queries.find((q) => q.text.includes('INSERT INTO training_vorlagen ('));
    assert.ok(insert);
    assert.match(insert.text,
      /WHERE training_vorlagen\.updated_at IS NULL\s+OR EXCLUDED\.updated_at > training_vorlagen\.updated_at/);
  });
});

test('F7 Route: echt neuerer Push nach Delete gewinnt gegen Tombstone', async () => {
  await mitServer(async (basis, db, token) => {
    db.syncTombstones.set('1|day_template|day-f7-neu', '2026-12-30T10:00:00Z');
    db.syncBestand.set('tages_vorlagen|1|day-f7-neu', {
      updated_at: '2026-12-30T10:00:00Z', deleted_at: '2026-12-30T10:00:00Z',
    });
    const res = await post(basis, token, '/api/sync/tagesvorlagen', {
      vorlagen: [{
        clientId: 'day-f7-neu', name: 'Wiederbelebt',
        updatedIso: '2026-12-31T10:00:00Z', items: [],
      }],
      loeschungen: [],
    });
    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), { gespeichert: 1, geloescht: 0 });
    assert.ok(db.queries.some((q) => q.text.includes('INSERT INTO tages_vorlagen (')));
  });
});

test('F7 Route: Legacy-Training — älterer Push verliert, neuerer gewinnt', async () => {
  await mitServer(async (basis, db, token) => {
    db.syncBestand.set('trainings_sess|1|session-f7-01', {
      updated_at: '2026-12-30T10:00:00Z', deleted_at: null,
    });
    const session = (updatedIso: string): unknown => ({
      sessions: [{
        clientId: 'session-f7-01', name: 'Einheit',
        startIso: '2026-12-27T10:00:00Z', updatedIso, saetze: [],
      }],
    });
    const alt = await post(basis, token, '/api/sync/training', session('2026-12-29T10:00:00Z'));
    assert.equal(alt.status, 200);
    assert.deepEqual(await alt.json(), { gespeichert: 0 });
    assert.ok(!db.queries.some((q) => q.text.includes('INSERT INTO trainings_sess')));

    const neu = await post(basis, token, '/api/sync/training', session('2026-12-31T10:00:00Z'));
    assert.equal(neu.status, 200);
    assert.deepEqual(await neu.json(), { gespeichert: 1 });
    const insert = db.queries.find((q) => q.text.includes('INSERT INTO trainings_sess'));
    assert.ok(insert);
    assert.match(insert.text,
      /WHERE trainings_sess\.updated_at IS NULL\s+OR EXCLUDED\.updated_at > trainings_sess\.updated_at/);
  });
});
