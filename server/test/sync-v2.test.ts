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

test('Sync v2: Tagesvorlage speichert vier Mahlzeiten mit Portionen und Mikro-Nährstoffen', async () => {
  await mitServer(async (basis, db, token) => {
    const mahlzeiten = ['fruehstueck', 'mittag', 'abend', 'snack'];
    const res = await post(basis, token, '/api/sync/tagesvorlagen', {
      vorlagen: [{
        clientId: 'day-template-0001',
        name: 'Voller Tag',
        updatedIso: '2026-12-28T10:00:00.000Z',
        items: mahlzeiten.map((mahlzeit, index) => ({
          foodId: 7,
          mahlzeit,
          name: 'Eintrag ' + index,
          gramm: 125.5,
          portionAmount: 1.5,
          portionUnit: 'Portion',
          kcal: 300 + index,
          eiweiss: 12.5,
          kohlenhydrate: 30.25,
          fett: 8.75,
          ballaststoffe: 4.5,
          zucker: 3.25,
          salz: 0.75,
          sortIndex: index,
        })),
      }],
      loeschungen: [],
    });
    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), { gespeichert: 1, geloescht: 0 });
    const insert = db.queries.find((q) => q.text.includes('INSERT INTO tages_vorlagen ('));
    assert.ok(insert);
    assert.match(insert.text, /ON CONFLICT \(user_id, client_id\)/);
    assert.equal(insert.params[0], 1);
    const items = db.queries.filter((q) => q.text.includes('INSERT INTO tages_vorlagen_items'));
    assert.equal(items.length, 4);
    assert.deepEqual(items.map((q) => q.params[2]), mahlzeiten);
    const erstes = items[0];
    assert.ok(erstes);
    assert.equal(erstes.params[0], 13);
    assert.equal(erstes.params[1], 7);
    assert.equal(erstes.params[5], 1.5);
    assert.equal(erstes.params[6], 'Portion');
    assert.equal(erstes.params[8], 12.5);
    assert.equal(erstes.params[11], 4.5);
    assert.equal(erstes.params[12], 3.25);
    assert.equal(erstes.params[13], 0.75);
  });
});

test('Sync v2: Tagesvorlagen-Löschung nutzt eigenen Tombstone und authentifizierten Nutzer', async () => {
  await mitServer(async (basis, db) => {
    const reg = await fetch(basis + '/api/auth/register', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'anderer@vrtx.test', passwort: 'super-geheim-9' }),
    });
    const { token: andererToken } = (await reg.json()) as { token: string };
    const res = await post(basis, andererToken, '/api/sync/tagesvorlagen', {
      vorlagen: [],
      loeschungen: [{ clientId: 'day-template-0001', deletedIso: '2026-12-28T11:00:00Z' }],
    });
    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), { gespeichert: 0, geloescht: 1 });
    const tombstone = db.queries.find((q) =>
      q.text.includes('INSERT INTO sync_tombstones') && q.text.includes("'day_template'"));
    assert.ok(tombstone);
    assert.deepEqual(tombstone.params, [2, 'day-template-0001', '2026-12-28T11:00:00Z']);
    const update = db.queries.find((q) => q.text.includes('UPDATE tages_vorlagen SET deleted_at'));
    assert.ok(update);
    assert.match(update.text, /WHERE user_id = \$1 AND client_id = \$2/);
    assert.deepEqual(update.params, [2, 'day-template-0001', '2026-12-28T11:00:00Z']);
    const items = db.queries.find((q) => q.text.includes('DELETE FROM tages_vorlagen_items'));
    assert.ok(items);
    assert.match(items.text, /WHERE user_id = \$1 AND client_id = \$2/);
    assert.deepEqual(items.params, [2, 'day-template-0001']);
  });
});

test('Sync v2: Tagesvorlagen validieren Mahlzeiten und generischer Endpunkt lehnt day_template ab', async () => {
  await mitServer(async (basis, db, token) => {
    const ungueltig = await post(basis, token, '/api/sync/tagesvorlagen', {
      vorlagen: [{
        clientId: 'day-template-0001',
        name: 'Ungültig',
        items: [{ mahlzeit: 'fremd', name: 'Eintrag', kcal: 100, sortIndex: 0 }],
      }],
      loeschungen: [],
    });
    assert.equal(ungueltig.status, 400);
    assert.ok(!db.queries.some((q) => q.text.includes('INSERT INTO tages_vorlagen (')));

    const generisch = await post(basis, token, '/api/sync/loeschungen', {
      loeschungen: [{
        entityType: 'day_template',
        entityId: 'day-template-0001',
        deletedIso: '2026-12-28T11:00:00Z',
      }],
    });
    assert.equal(generisch.status, 400);
  });
});

test('Sync v2: Ein Item-Fehler rollt die gesamte Tagesvorlagen-Transaktion zurück', async () => {
  await mitServer(async (basis, db, token) => {
    db.failure = (sql) => sql.startsWith('INSERT INTO tages_vorlagen_items');
    const originalConsoleError = console.error;
    console.error = () => {};
    let res: Response;
    try {
      res = await post(basis, token, '/api/sync/tagesvorlagen', {
        vorlagen: [{
          clientId: 'day-template-rollback',
          name: 'Rollback-Probe',
          items: [{ mahlzeit: 'mittag', name: 'Eintrag', kcal: 100, sortIndex: 0 }],
        }],
        loeschungen: [],
      });
    } finally {
      console.error = originalConsoleError;
    }
    assert.equal(res.status, 500);
    const befehle = db.queries.map((q) => q.text.trim())
      .filter((q) => q === 'BEGIN' || q === 'COMMIT' || q === 'ROLLBACK');
    assert.deepEqual(befehle, ['BEGIN', 'ROLLBACK']);
    assert.equal(db.connects, 1);
    assert.equal(db.releases, 1);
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
