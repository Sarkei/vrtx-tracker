import { test } from 'node:test';
import assert from 'node:assert/strict';
import { erstelleApp } from '../src/server.ts';
import type { Konfig } from '../src/config.ts';
import { FakeDb } from './fake-db.ts';

const konfig: Konfig = {
  port: 0,
  jwtSecret: 'sync-21-secret',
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
      body: JSON.stringify({ email: 'sync21@vrtx.test', passwort: 'super-geheim-9' }),
    });
    const { token } = (await reg.json()) as { token: string };
    await fn(basis, db, token);
  } finally {
    server.close();
  }
}

function post(basis: string, token: string | null, pfad: string, body: unknown): Promise<Response> {
  return fetch(basis + pfad, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: 'Bearer ' + token } : {}),
    },
    body: JSON.stringify(body),
  });
}

test('Sync 2.1 speichert Pläne, Routen und Readiness transaktional und nutzerbezogen', async () => {
  await mitServer(async (basis, db, token) => {
    const plan = await post(basis, token, '/api/sync/cardio-plaene', {
      plaene: [{
        clientId: 'plan-000001', name: 'Lockere Runde', typ: 'laufen',
        tagYmd: '2026-12-31', zieldistanzM: 5000, zieldauerS: 1800,
        intensitaetJson: JSON.stringify({ stufe: 2 }), status: 'geplant',
        quelle: 'generator', readinessHinweis: 'Bei schlechter Tagesform reduzieren',
      }],
      loeschungen: [],
    });
    assert.equal(plan.status, 200);
    assert.deepEqual(await plan.json(), { gespeichert: 1, geloescht: 0 });
    const planInsert = db.queries.find((q) => q.text.includes('INSERT INTO cardio_plaene'));
    assert.ok(planInsert);
    assert.equal(planInsert.params[0], 1);
    assert.equal(planInsert.params[5], 5000);

    const route = await post(basis, token, '/api/sync/cardio-routen', {
      routen: [{
        clientId: 'route-00001', name: 'Feierabendrunde', profil: 'gravel',
        startUndZielKoordinaten: { start: { lat: 47.1, lon: 11.1 }, ziel: { lat: 47.2, lon: 11.2 } },
        waypointsJson: [], zielDistanzM: 10000, tatsaechlicheDistanzM: 10250,
        dauerS: 1800, shape: 'abc', manoeverJson: [{ instruction: 'Rechts abbiegen' }],
        attribution: '© OpenStreetMap-Mitwirkende, ODbL',
      }],
      loeschungen: [],
    });
    assert.equal(route.status, 200);
    const routeInsert = db.queries.find((q) => q.text.includes('INSERT INTO cardio_routen'));
    assert.ok(routeInsert);
    assert.equal(routeInsert.params[0], 1);
    assert.equal(routeInsert.params[7], 10250);

    const readiness = await post(basis, token, '/api/sync/readiness', {
      checks: [{
        clientId: 'ready-0001', tagYmd: '2026-12-31', schlafDauerS: 21600,
        schlafQualitaet: 2, symptomeJson: ['husten'], stress: 4, muskelkater: 2,
        score: 42, empfehlung: 'verschieben', erklaerung: 'Infektanzeichen',
        nutzerEntscheidung: 'offen',
      }],
      loeschungen: [],
    });
    assert.equal(readiness.status, 200);
    const readinessInsert = db.queries.find((q) => q.text.includes('INSERT INTO readiness_checks'));
    assert.ok(readinessInsert);
    assert.equal(readinessInsert.params[0], 1);
    assert.equal(readinessInsert.params[8], 42);
    const transaktionen = db.queries.map((q) => q.text.trim())
      .filter((q) => q === 'BEGIN' || q === 'COMMIT' || q === 'ROLLBACK');
    assert.deepEqual(transaktionen, ['BEGIN', 'COMMIT', 'BEGIN', 'COMMIT', 'BEGIN', 'COMMIT']);
  });
});

test('Sync 2.1 validiert JSON, Profile und Authentifizierung vor dem Schreiben', async () => {
  await mitServer(async (basis, db, token) => {
    const unauth = await post(basis, null, '/api/sync/cardio-plaene', { plaene: [], loeschungen: [] });
    assert.equal(unauth.status, 401);
    const invalidJson = await post(basis, token, '/api/sync/cardio-plaene', {
      plaene: [{ clientId: 'plan-000001', name: 'Test', typ: 'laufen', intensitaetJson: '{kaputt' }],
      loeschungen: [],
    });
    assert.equal(invalidJson.status, 400);
    const invalidRoute = await post(basis, token, '/api/sync/cardio-routen', {
      routen: [{ clientId: 'route-00001', name: 'Test', profil: 'auto' }],
      loeschungen: [],
    });
    assert.equal(invalidRoute.status, 400);
    const invalidUpdated = await post(basis, token, '/api/sync/cardio-plaene', {
      plaene: [{
        clientId: 'plan-000001', name: 'Test', typ: 'laufen',
        updatedIso: 'kein-datum',
      }],
      loeschungen: [],
    });
    assert.equal(invalidUpdated.status, 400);
    const invalidDeleted = await post(basis, token, '/api/sync/readiness', {
      checks: [],
      loeschungen: [{ clientId: 'ready-0001', deletedIso: 'kein-datum' }],
    });
    assert.equal(invalidDeleted.status, 400);
    assert.ok(!db.queries.some((q) => q.text.includes('INSERT INTO cardio_plaene')));
    assert.ok(!db.queries.some((q) => q.text.includes('INSERT INTO cardio_routen')));
  });
});

test('Sync 2.1 löscht nur eigene Entitäten und rollt Fehler zurück', async () => {
  await mitServer(async (basis, db, token) => {
    const deleted = await post(basis, token, '/api/sync/readiness', {
      checks: [],
      loeschungen: [{ clientId: 'ready-0001', deletedIso: '2026-12-31T10:00:00Z' }],
    });
    assert.equal(deleted.status, 200);
    const tombstone = db.queries.find((q) => q.text.includes('INSERT INTO sync_tombstones'));
    assert.ok(tombstone);
    assert.deepEqual(tombstone.params, [1, 'readiness_check', 'ready-0001', '2026-12-31T10:00:00Z']);
    const update = db.queries.find((q) => q.text.includes('UPDATE readiness_checks SET deleted_at'));
    assert.ok(update);
    assert.match(update.text, /WHERE user_id = \$1 AND client_id = \$2/);

    db.failure = (sql) => sql.startsWith('INSERT INTO cardio_plaene');
    const originalConsoleError = console.error;
    console.error = () => {};
    let failed: Response;
    try {
      failed = await post(basis, token, '/api/sync/cardio-plaene', {
        plaene: [{ clientId: 'plan-000002', name: 'Rollback', typ: 'laufen' }],
        loeschungen: [],
      });
    } finally {
      console.error = originalConsoleError;
    }
    assert.equal(failed.status, 500);
    const lastTransactions = db.queries.map((q) => q.text.trim())
      .filter((q) => q === 'BEGIN' || q === 'COMMIT' || q === 'ROLLBACK');
    assert.equal(lastTransactions.at(-1), 'ROLLBACK');
  });
});
