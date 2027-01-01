import { test } from 'node:test';
import assert from 'node:assert/strict';
import { erstelleApp } from '../src/server.ts';
import type { Konfig } from '../src/config.ts';
import { FakeDb } from './fake-db.ts';

const konfig: Konfig = {
  port: 0,
  jwtSecret: 'pull-export-secret',
  pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: 'x' },
  vision: { url: 'http://invalid', key: null, modell: 'm' },
  version: 'test',
  sha: 'test',
};

const ALT = '2026-12-29T10:00:00.000Z';
const MITTE = '2026-12-30T10:00:00.000Z';
const NEU = '2026-12-31T10:00:00.000Z';
const GEHEIM_TOKEN = 'garmin-token-darf-nicht-im-export-stehen';

type PullAntwort = {
  status: string;
  serverZeit: string;
  seit: string;
  angefragtSeit: string | null;
  daten: Record<string, Array<Record<string, unknown>>>;
};

type ExportAntwort = {
  format: string;
  konto: Record<string, unknown>;
  daten: Record<string, Array<Record<string, unknown>>>;
};

/** Zwei Nutzer (IDs 1 und 2) mit eigenen, fremden, alten und gelöschten Zeilen. */
function dbSeeden(db: FakeDb): void {
  db.tabellen.set('trainings_sess', [
    { id: 10, user_id: 1, client_id: 'session-f4-eigen', name: 'Eigen neu', created_at: ALT, updated_at: NEU, deleted_at: null },
    { id: 11, user_id: 2, client_id: 'session-f4-fremd', name: 'Fremd', created_at: ALT, updated_at: NEU, deleted_at: null },
    { id: 12, user_id: 1, client_id: 'session-f4-alt', name: 'Eigen alt', created_at: ALT, updated_at: ALT, deleted_at: null },
    { id: 13, user_id: 1, client_id: 'session-f4-geloescht', name: 'Eigen geloescht', created_at: ALT, updated_at: NEU, deleted_at: NEU },
  ]);
  db.tabellen.set('trainings_saetze', [
    { id: 100, sess_id: 10, uebung: 'Bankdruecken', satz_nr: 1 },
    { id: 101, sess_id: 11, uebung: 'Fremd-Uebung', satz_nr: 1 },
    { id: 102, sess_id: 13, uebung: 'Satz der geloeschten Session', satz_nr: 1 },
  ]);
  db.tabellen.set('tagebuch', [
    { id: 20, user_id: 1, client_id: 'diary-f4-eigen', name: 'Haferflocken', created_at: ALT, updated_at: NEU, deleted_at: null },
    { id: 21, user_id: 2, client_id: 'diary-f4-fremd', name: 'Fremdes Essen', created_at: ALT, updated_at: NEU, deleted_at: null },
  ]);
  db.tabellen.set('koerper', [
    { user_id: 1, datum: '2026-12-31', gewicht_kg: 82, aktualisiert: NEU },
    { user_id: 2, datum: '2026-12-31', gewicht_kg: 99, aktualisiert: NEU },
  ]);
  db.syncTombstones.set('1|session|session-f4-geloescht', NEU);
  db.syncTombstones.set('1|diary|diary-f4-alt-geloescht', ALT);
  db.syncTombstones.set('2|session|session-f4-fremd', NEU);
}

async function mitServer(
  fn: (basis: string, db: FakeDb, token1: string, token2: string) => Promise<void>,
): Promise<void> {
  const db = new FakeDb();
  const app = erstelleApp(konfig, db);
  const server = app.listen(0);
  await new Promise<void>((resolve) => server.once('listening', resolve));
  const adresse = server.address();
  const port = typeof adresse === 'object' && adresse ? adresse.port : 0;
  const basis = 'http://127.0.0.1:' + port;
  try {
    const registrieren = async (email: string): Promise<string> => {
      const reg = await fetch(basis + '/api/auth/register', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email, passwort: 'super-geheim-9' }),
      });
      assert.equal(reg.status, 201);
      return ((await reg.json()) as { token: string }).token;
    };
    const token1 = await registrieren('eins@vrtx.test');
    const token2 = await registrieren('zwei@vrtx.test');
    dbSeeden(db);
    await fn(basis, db, token1, token2);
  } finally {
    server.close();
  }
}

function get(basis: string, pfad: string, token?: string): Promise<Response> {
  return fetch(basis + pfad, {
    headers: token ? { Authorization: 'Bearer ' + token } : {},
  });
}

test('F4 Pull und Export ohne Token antworten 401', async () => {
  await mitServer(async (basis) => {
    assert.equal((await get(basis, '/api/sync/pull')).status, 401);
    assert.equal((await get(basis, '/api/konto/export')).status, 401);
    assert.equal((await get(basis, '/api/sync/pull', 'ungueltiges-token')).status, 401);
    assert.equal((await get(basis, '/api/konto/export', 'ungueltiges-token')).status, 401);
  });
});

test('F4 Pull ohne seit liefert nur eigene Daten inkl. Deletes, Tombstones und Kindzeilen', async () => {
  await mitServer(async (basis, _db, token1) => {
    const res = await get(basis, '/api/sync/pull', token1);
    assert.equal(res.status, 200);
    const antwort = (await res.json()) as PullAntwort;
    assert.equal(antwort.status, 'ok');
    assert.equal(antwort.angefragtSeit, null);
    assert.ok(Number.isFinite(Date.parse(antwort.serverZeit)));
    assert.equal(antwort.seit, antwort.serverZeit);

    const sessions = antwort.daten.sessions!;
    assert.deepEqual(
      sessions.map((s) => s.client_id).sort(),
      ['session-f4-alt', 'session-f4-eigen', 'session-f4-geloescht'],
    );
    // Gelöschte Datensätze bleiben mit deleted_at sichtbar.
    const geloescht = sessions.find((s) => s.client_id === 'session-f4-geloescht');
    assert.equal(geloescht?.deleted_at, NEU);
    // Kindzeilen hängen an der eigenen Session, fremde Sätze fehlen.
    const eigen = sessions.find((s) => s.client_id === 'session-f4-eigen');
    const saetze = eigen?.saetze as Array<Record<string, unknown>>;
    assert.equal(saetze.length, 1);
    assert.equal(saetze[0]?.uebung, 'Bankdruecken');

    assert.deepEqual(antwort.daten.tagebuch!.map((t) => t.client_id), ['diary-f4-eigen']);
    assert.equal(antwort.daten.koerper!.length, 1);
    assert.equal(antwort.daten.koerper![0]?.gewicht_kg, 82);

    // Tombstones: beide eigenen (neu und alt), nicht der fremde.
    const tombstones = antwort.daten.tombstones!;
    assert.deepEqual(
      tombstones.map((t) => t.entity_id).sort(),
      ['diary-f4-alt-geloescht', 'session-f4-geloescht'],
    );
    assert.ok(tombstones.every((t) => t.user_id === 1 && t.entity_type && t.deleted_at));

    // Fremde Daten tauchen nirgends in der Antwort auf.
    assert.ok(!JSON.stringify(antwort).includes('fremd'));
  });
});

test('F4 Pull mit seit liefert nur Änderungen nach dem Zeitpunkt', async () => {
  await mitServer(async (basis, _db, token1) => {
    const res = await get(basis, '/api/sync/pull?seit=' + encodeURIComponent(MITTE), token1);
    assert.equal(res.status, 200);
    const antwort = (await res.json()) as PullAntwort;
    assert.equal(antwort.angefragtSeit, MITTE);
    assert.ok(Date.parse(antwort.seit) > Date.parse(MITTE));

    // Die alte Session (updated_at = ALT) fehlt, neue und gelöschte sind da.
    assert.deepEqual(
      antwort.daten.sessions!.map((s) => s.client_id).sort(),
      ['session-f4-eigen', 'session-f4-geloescht'],
    );
    // Alter Tombstone fehlt, neuer ist enthalten.
    assert.deepEqual(
      antwort.daten.tombstones!.map((t) => t.entity_id),
      ['session-f4-geloescht'],
    );
    assert.equal(antwort.daten.tagebuch!.length, 1);
  });
});

test('F4 Pull mit ungültigem seit antwortet 400', async () => {
  await mitServer(async (basis, _db, token1) => {
    const res = await get(basis, '/api/sync/pull?seit=kein-datum', token1);
    assert.equal(res.status, 400);
  });
});

test('F4 Export enthält eigene Daten, aber weder Passwort-Hash noch Garmin-Token', async () => {
  await mitServer(async (basis, db, token1, token2) => {
    db.tokens.set(1, GEHEIM_TOKEN);
    db.garminTokenAktualisiert.set(1, NEU);
    const hash = String(db.users.get(1)?.passwort_hash);
    assert.ok(hash.length > 10);

    const res = await get(basis, '/api/konto/export', token1);
    assert.equal(res.status, 200);
    assert.match(res.headers.get('content-type') ?? '', /application\/json/);
    assert.match(
      res.headers.get('content-disposition') ?? '',
      /attachment; filename="vrtx-export-\d{4}-\d{2}-\d{2}\.json"/,
    );
    const rohtext = await res.text();
    const antwort = JSON.parse(rohtext) as ExportAntwort;
    assert.equal(antwort.format, 'vrtx-konto-export');
    assert.equal(antwort.konto.email, 'eins@vrtx.test');
    assert.equal(antwort.konto.id, 1);
    // Garmin-Verknüpfung nur vermerkt, Token nie im Klartext/verschlüsselt.
    assert.equal(antwort.konto.garminVerbunden, true);
    assert.equal(antwort.konto.garminTokensAktualisiert, NEU);
    assert.ok(!('passwort_hash' in antwort.konto));
    assert.ok(!rohtext.includes('passwort_hash'));
    assert.ok(!rohtext.includes(hash));
    assert.ok(!rohtext.includes(GEHEIM_TOKEN));
    assert.ok(!rohtext.includes('tokens_enc'));

    // Vollständiger eigener Stand, keine fremden Daten.
    assert.equal(antwort.daten.sessions!.length, 3);
    assert.equal(antwort.daten.tombstones!.length, 2);
    assert.ok(!rohtext.includes('fremd'));
    const eigen = antwort.daten.sessions!.find((s) => s.client_id === 'session-f4-eigen');
    assert.equal((eigen?.saetze as unknown[]).length, 1);

    // Zweiter Nutzer: kein Garmin vermerkt, nur seine eigenen Daten.
    const res2 = await get(basis, '/api/konto/export', token2);
    assert.equal(res2.status, 200);
    const antwort2 = (await res2.json()) as ExportAntwort;
    assert.equal(antwort2.konto.garminVerbunden, false);
    assert.deepEqual(
      antwort2.daten.sessions!.map((s) => s.client_id),
      ['session-f4-fremd'],
    );
  });
});
