import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  garminAktivitaetDetailsLaden,
  gueltigeGarminAktivitaetenId,
} from '../src/garmin-aktivitaeten.ts';
import type { DbClient } from '../src/db.ts';
import { erstelleApp } from '../src/server.ts';
import type { Konfig } from '../src/config.ts';
import { FakeDb } from './fake-db.ts';

const gespeicherteZeile = {
  user_id: 7,
  garmin_id: 'activity-1',
  name: 'Gespeicherter Lauf',
  details: {
    summaryDTO: { averageHeartRate: 142 },
    activitySamples: [{ heartRate: 140, time: '2026-12-30T10:00:00Z' }],
  },
  updated_at: '2026-12-30T11:00:00Z',
  sync_last_run: '2026-12-30T11:05:00Z',
  sync_last_success: '2026-12-30T11:04:00Z',
  sync_fehler: null,
  sync_report: Array.from({ length: 25 }, (_, index) => ({ index })),
};

test('Garmin-Details lesen nur eigene gespeicherte Samples und Sync-Metadaten', async () => {
  const aufrufe: Array<{ text: string; params: unknown[] }> = [];
  const db: DbClient = {
    async query(text: string, params: unknown[] = []) {
      aufrufe.push({ text, params });
      return { rows: [gespeicherteZeile], rowCount: 1 };
    },
  };
  const ergebnis = await garminAktivitaetDetailsLaden(db, 7, 'activity-1');
  assert.ok(ergebnis);
  assert.equal(ergebnis.live, false);
  assert.equal(ergebnis.quelle, 'Gespeicherter Garmin-Stand');
  assert.equal(ergebnis.datenStand, '2026-12-30T11:00:00Z');
  assert.equal((ergebnis.samples as unknown[]).length, 1);
  const sync = ergebnis.sync as { lastSuccess: string; letzteBerichte: unknown[] };
  assert.equal(sync.lastSuccess, '2026-12-30T11:04:00Z');
  assert.equal(sync.letzteBerichte.length, 20);
  assert.match(aufrufe[0]!.text, /WHERE a\.user_id = \$1 AND a\.garmin_id = \$2/);
  assert.deepEqual(aufrufe[0]!.params, [7, 'activity-1']);
});

test('Garmin-Details liefern null bei fehlender Aktivität und validieren IDs', async () => {
  const db: DbClient = { async query() { return { rows: [], rowCount: 0 }; } };
  assert.equal(await garminAktivitaetDetailsLaden(db, 7, 'fehlt'), null);
  assert.equal(gueltigeGarminAktivitaetenId('123456'), '123456');
  assert.equal(gueltigeGarminAktivitaetenId('activity-1'), 'activity-1');
  assert.equal(gueltigeGarminAktivitaetenId('../secret'), null);
  assert.equal(gueltigeGarminAktivitaetenId(''), null);
});

class DetailsDb extends FakeDb {
  override async query(text: string, params: unknown[] = []) {
    if (text.includes('FROM garmin_aktivitaeten a')) {
      this.queries.push({ text, params });
      const vlast = params[0] === 1 && params[1] === 'activity-1';
      return {
        rows: vlast ? [{ ...gespeicherteZeile, user_id: 1 }] : [],
        rowCount: vlast ? 1 : 0,
      };
    }
    return super.query(text, params);
  }
}

const konfig: Konfig = {
  port: 0,
  jwtSecret: 'garmin-details-test',
  pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: 'x' },
  vision: { url: 'http://invalid', key: null, modell: 'm' },
  version: 'test',
  sha: 'test',
};

test('Garmin-Detailroute verlangt Auth, validiert und liefert 404 ohne Fremdzugriff', async () => {
  const db = new DetailsDb();
  const app = erstelleApp(konfig, db);
  const server = app.listen(0);
  await new Promise<void>((resolve) => server.once('listening', resolve));
  const adresse = server.address();
  const port = typeof adresse === 'object' && adresse ? adresse.port : 0;
  const basis = 'http://127.0.0.1:' + port;
  try {
    const unauth = await fetch(basis + '/api/garmin/aktivitaeten/activity-1');
    assert.equal(unauth.status, 401);
    const reg = await fetch(basis + '/api/auth/register', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'garmin-details@vrtx.test', passwort: 'super-geheim-9' }),
    });
    const { token } = await reg.json() as { token: string };
    const headers = { Authorization: 'Bearer ' + token };
    const invalid = await fetch(basis + '/api/garmin/aktivitaeten/..%2Fsecret', { headers });
    assert.equal(invalid.status, 400);
    const missing = await fetch(basis + '/api/garmin/aktivitaeten/fremd', { headers });
    assert.equal(missing.status, 404);
    const valid = await fetch(basis + '/api/garmin/aktivitaeten/activity-1', { headers });
    assert.equal(valid.status, 200);
    const daten = await valid.json() as { live: boolean; samples: unknown[] };
    assert.equal(daten.live, false);
    assert.equal(daten.samples.length, 1);
    const abfrage = db.queries.find((q) => q.text.includes('FROM garmin_aktivitaeten a') && q.params[1] === 'activity-1');
    assert.deepEqual(abfrage?.params, [1, 'activity-1']);
  } finally {
    server.close();
  }
});
