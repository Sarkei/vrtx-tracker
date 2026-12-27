import { test } from 'node:test';
import assert from 'node:assert/strict';
import { erstelleApp } from '../src/server.ts';
import type { Konfig } from '../src/config.ts';
import { FakeDb } from './fake-db.ts';

const konfig: Konfig = {
  port: 0,
  jwtSecret: 'sync-v2-secret',
  pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: 'x' },
  vision: { url: 'http://invalid', key: null, modell: 'm' },
  version: 'test',
  sha: 'test',
};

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
      body: JSON.stringify({ email: 'sync2@vrtx.test', passwort: 'super-geheim-9' }),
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

test('Sync v2: Trainingsvorlage mit allen Satzfeldern wird nutzerbezogen gespeichert', async () => {
  await mitServer(async (basis, db, token) => {
    const res = await post(basis, token, '/api/sync/trainingsvorlagen', {
      vorlagen: [{
        clientId: 'template-0001',
        name: 'Ganzkörper',
        estimatedMinutes: 45,
        uebungen: [{
          name: 'Kniebeuge', muscleGroup: 'Beine', sortIndex: 0,
          targetSets: 4, repsMin: 6, repsMax: 10, weightKg: 80,
          rpe: 8, restSec: 150, notes: 'Kontrolliert',
        }],
      }],
    });
    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), { gespeichert: 1 });
    const insert = db.queries.find((q) => q.text.includes('INSERT INTO training_vorlagen ('));
    assert.ok(insert);
    assert.match(insert.text, /ON CONFLICT \(user_id, client_id\)/);
    assert.equal(insert.params[0], 1);
    const kind = db.queries.find((q) => q.text.includes('INSERT INTO training_vorlagen_uebungen'));
    assert.ok(kind);
    assert.equal(kind.params[9], 150);
    assert.equal(kind.params[10], 'Kontrolliert');
  });
});

test('Sync v2: Mahlzeitenvorlage erhält Portionen und Mikro-Nährstoffe', async () => {
  await mitServer(async (basis, db, token) => {
    const res = await post(basis, token, '/api/sync/mahlzeitenvorlagen', {
      vorlagen: [{
        clientId: 'meal-000001', name: 'Frühstück', mahlzeit: 'fruehstueck',
        items: [{
          name: 'Haferflocken', gramm: 80, portionAmount: 2, portionUnit: 'Portion',
          kcal: 300, eiweiss: 10, kohlenhydrate: 50, fett: 6,
          ballaststoffe: 8, zucker: 1, salz: 0.1, sortIndex: 0,
        }],
      }],
    });
    assert.equal(res.status, 200);
    const kind = db.queries.find((q) => q.text.includes('INSERT INTO mahlzeiten_vorlagen_items'));
    assert.ok(kind);
    assert.equal(kind.params[3], 2);
    assert.equal(kind.params[9], 8);
    assert.equal(kind.params[10], 1);
    assert.equal(kind.params[11], 0.1);
  });
});

test('Sync v2: Löschaufträge sind auf Nutzer und Entity begrenzt', async () => {
  await mitServer(async (basis, db, token) => {
    const res = await post(basis, token, '/api/sync/loeschungen', {
      loeschungen: [{ entityType: 'diary', entityId: 'entry-0001', deletedIso: '2026-12-27T10:00:00Z' }],
    });
    assert.equal(res.status, 200);
    const update = db.queries.find((q) => q.text.includes('UPDATE tagebuch SET deleted_at'));
    assert.ok(update);
    assert.match(update.text, /WHERE user_id = \$1 AND client_id = \$2/);
    assert.deepEqual(update.params, [1, 'entry-0001', '2026-12-27T10:00:00Z']);

    const ungueltig = await post(basis, token, '/api/sync/loeschungen', {
      loeschungen: [{ entityType: 'fremd', entityId: 'entry-0001', deletedIso: '2026-12-27' }],
    });
    assert.equal(ungueltig.status, 400);
  });
});

test('Bestands-Sync: leere Satzliste löscht auch serverseitige Alt-Sätze', async () => {
  await mitServer(async (basis, db, token) => {
    const res = await post(basis, token, '/api/sync/training', {
      sessions: [{
        clientId: 'session-0001', name: 'Leer', startIso: '2026-12-27T10:00:00Z',
        feedbackJson: '{"readiness":80}', saetze: [],
      }],
    });
    assert.equal(res.status, 200);
    const insert = db.queries.find((q) => q.text.includes('INSERT INTO trainings_sess'));
    assert.ok(insert);
    assert.match(insert.text, /ON CONFLICT \(user_id, client_id\)/);
    assert.ok(db.queries.some((q) => q.text.includes('DELETE FROM trainings_saetze WHERE sess_id = $1')));
  });
});
