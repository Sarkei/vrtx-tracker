import { test } from 'node:test';
import assert from 'node:assert/strict';
import { types } from 'pg';
import { migration, SCHEMA_VERSION, type DbClient } from '../src/db.ts';

class MigrationsDb implements DbClient {
  version: number;
  queries: string[] = [];
  constructor(version: number) { this.version = version; }
  async query(text: string, params: unknown[] = []): Promise<{ rows: any[]; rowCount: number }> {
    const sql = text.trim().replace(/\s+/g, ' ');
    this.queries.push(sql);
    if (sql.startsWith('SELECT wert FROM meta')) {
      return { rows: this.version === 0 ? [] : [{ wert: String(this.version) }], rowCount: this.version === 0 ? 0 : 1 };
    }
    if (sql.startsWith('INSERT INTO meta')) {
      this.version = Number(params[0]);
      return { rows: [], rowCount: 1 };
    }
    return { rows: [], rowCount: 0 };
  }
}

test('Postgres DATE bleibt als Kalendertag ohne ISO-Zeitstempel lesbar', () => {
  const parser = types.getTypeParser(1082);
  assert.equal(parser('2026-12-28'), '2026-12-28');
});

test('Migration aktualisiert Bestandsdaten von Version 1 auf 3 additiv', async () => {
  const db = new MigrationsDb(1);
  await migration(db);
  assert.equal(db.version, 4);
  assert.equal(SCHEMA_VERSION, 4);
  assert.ok(db.queries.some((sql) => sql.includes('ALTER COLUMN passwort_hash DROP NOT NULL')));
  assert.ok(db.queries.some((sql) => sql.includes('ADD COLUMN IF NOT EXISTS auth_provider')));
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS training_vorlagen')));
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS mahlzeiten_vorlagen')));
  assert.ok(db.queries.some((sql) => sql.includes('CREATE UNIQUE INDEX IF NOT EXISTS tagebuch_user_client')));
  assert.ok(!db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS users')));
});

test('Migration Version 2 auf 3 erhält Bestandsdaten und ergänzt Sync-Tombstones', async () => {
  const db = new MigrationsDb(2);
  await migration(db);
  assert.equal(db.version, 4);
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS sync_tombstones')));
  assert.ok(db.queries.some((sql) => sql.includes('ADD COLUMN IF NOT EXISTS ballaststoffe')));
  assert.ok(!db.queries.some((sql) => sql.includes('ALTER COLUMN passwort_hash DROP NOT NULL')));
});

test('Migration durchläuft bei einer neuen Datenbank Basis und Version 4', async () => {
  const db = new MigrationsDb(0);
  await migration(db);
  assert.equal(db.version, 4);
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS users')));
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS trainings_sess')));
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS garmin_sync_status')));
});

test('Migration ist bei aktuellem Schema ein No-op außer der Versionsabfrage', async () => {
  const db = new MigrationsDb(4);
  await migration(db);
  assert.equal(db.version, 4);
  assert.ok(!db.queries.some((sql) => sql.startsWith('ALTER TABLE')));
  assert.ok(!db.queries.some((sql) => sql.startsWith('CREATE TABLE IF NOT EXISTS users')));
});
