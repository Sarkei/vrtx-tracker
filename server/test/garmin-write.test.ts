import { test } from 'node:test';
import assert from 'node:assert/strict';
import { jobEinreihen, writebackUebersicht, type WriteJobTyp } from '../src/garmin-write.ts';
import type { DbClient } from '../src/db.ts';

class MockDb implements DbClient {
  inserts: Array<{ sql: string; params: unknown[] }> = [];
  async query(text: string, params: unknown[] = []): Promise<{ rows: any[]; rowCount: number }> {
    this.inserts.push({ sql: text.replace(/\s+/g, ' '), params });
    if (text.includes('GROUP BY typ, status')) {
      return { rows: [{ typ: 'weigh_in', status: 'erledigt', anzahl: 3 }], rowCount: 1 };
    }
    if (text.includes('fehlern IS NOT NULL')) {
      return { rows: [], rowCount: 0 };
    }
    return { rows: [], rowCount: 0 };
  }
}

test('jobEinreihen schreibt Upsert mit Dedup-Schlüssel und Payload', async () => {
  const db = new MockDb();
  await jobEinreihen(db, 7, 'weigh_in', '2026-12-28', { gewichtKg: 82.5, datum: '2026-12-28' });
  const einzug = db.inserts[0]!;
  assert.ok(einzug.sql.includes('INSERT INTO garmin_write_jobs'));
  assert.ok(einzug.sql.includes('ON CONFLICT (user_id, typ, dedup_id)'));
  assert.deepEqual(einzug.params, [7, 'weigh_in', '2026-12-28', '{"gewichtKg":82.5,"datum":"2026-12-28"}']);
});

test('jobEinreihen ohne Nutzer-ID ist ein No-op', async () => {
  const db = new MockDb();
  await jobEinreihen(db, undefined, 'hydration', 'x', {});
  assert.equal(db.inserts.length, 0);
});

test('writebackUebersicht ohne Nutzer-ID ist leer', async () => {
  const db = new MockDb();
  const ergebnis = await writebackUebersicht(db, undefined);
  assert.deepEqual(ergebnis, { jobs: [], letzteFehler: [] });
});

test('writebackUebersicht liefert Status je Typ', async () => {
  const db = new MockDb();
  const ergebnis = (await writebackUebersicht(db, 7)) as Record<string, unknown>;
  assert.deepEqual(ergebnis.jobs, [{ typ: 'weigh_in', status: 'erledigt', anzahl: 3 }]);
  assert.deepEqual(ergebnis.letzteFehler, []);
});
