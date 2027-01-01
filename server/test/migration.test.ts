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

test('Migration aktualisiert Bestandsdaten von Version 1 auf 8 additiv', async () => {
  const db = new MigrationsDb(1);
  await migration(db);
  assert.equal(db.version, 8);
  assert.equal(SCHEMA_VERSION, 8);
  assert.ok(db.queries.some((sql) => sql.includes('ALTER COLUMN passwort_hash DROP NOT NULL')));
  assert.ok(db.queries.some((sql) => sql.includes('ADD COLUMN IF NOT EXISTS auth_provider')));
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS training_vorlagen')));
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS mahlzeiten_vorlagen')));
  assert.ok(db.queries.some((sql) => sql.includes('CREATE UNIQUE INDEX IF NOT EXISTS tagebuch_user_client')));
  assert.ok(!db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS users')));
});

test('Migration Version 2 auf 8 erhält Bestandsdaten und ergänzt Sync-Tombstones', async () => {
  const db = new MigrationsDb(2);
  await migration(db);
  assert.equal(db.version, 8);
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS sync_tombstones')));
  assert.ok(db.queries.some((sql) => sql.includes('ADD COLUMN IF NOT EXISTS ballaststoffe')));
  assert.ok(!db.queries.some((sql) => sql.includes('ALTER COLUMN passwort_hash DROP NOT NULL')));
});

test('Migration durchläuft bei einer neuen Datenbank Basis und Version 8', async () => {
  const db = new MigrationsDb(0);
  await migration(db);
  assert.equal(db.version, 8);
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS users')));
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS trainings_sess')));
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS garmin_sync_status')));
});

test('Migration Version 4 auf 8 ergänzt Tagesvorlagen und Schema-6-Felder additiv', async () => {
  const db = new MigrationsDb(4);
  await migration(db);
  assert.equal(db.version, 8);
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS tages_vorlagen')));
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS tages_vorlagen_items')));
  assert.ok(db.queries.some((sql) => sql.includes('CREATE INDEX IF NOT EXISTS tages_vorlagen_items_vorlage')));
  assert.ok(db.queries.some((sql) => sql.includes('ADD COLUMN IF NOT EXISTS block_typ')));
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS cardio_plaene')));
  assert.ok(!db.queries.some((sql) => sql.includes('DROP TABLE')));
  assert.ok(!db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS users')));
});

test('Migration Version 5 auf 8 erhält Bestandszeilen und legt alle neuen Entitäten an', async () => {
  const db = new MigrationsDb(5);
  await migration(db);
  assert.equal(db.version, 8);
  for (const fragment of [
    'ADD COLUMN IF NOT EXISTS struktur_json',
    'ADD COLUMN IF NOT EXISTS completed_at',
    'ADD COLUMN IF NOT EXISTS route_client_id',
    'ADD COLUMN IF NOT EXISTS portionen',
    'ADD COLUMN IF NOT EXISTS rezept_client_id',
    'ADD COLUMN IF NOT EXISTS ki_konfidenz',
    'ADD COLUMN IF NOT EXISTS ki_hinweis',
    'CREATE TABLE IF NOT EXISTS cardio_plaene',
    'CREATE TABLE IF NOT EXISTS cardio_routen',
    'CREATE TABLE IF NOT EXISTS readiness_checks',
  ]) {
    assert.ok(db.queries.some((sql) => sql.includes(fragment)), fragment);
  }
  assert.ok(!db.queries.some((sql) => sql.includes('DROP TABLE')));
  assert.ok(!db.queries.some((sql) => sql.includes('DELETE FROM')));
});

test('Migration Version 6 auf 8 ergänzt Token-Version und Refresh-Tokens additiv', async () => {
  const db = new MigrationsDb(6);
  await migration(db);
  assert.equal(db.version, 8);
  assert.ok(db.queries.some((sql) => sql.includes('ADD COLUMN IF NOT EXISTS token_version')));
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS refresh_tokens')));
  assert.ok(!db.queries.some((sql) => sql.includes('DROP TABLE')));
  assert.ok(!db.queries.some((sql) => sql.includes('DELETE FROM')));
});

test('Migration Version 7 auf 8 ergänzt Strava-Tabellen additiv', async () => {
  const db = new MigrationsDb(7);
  await migration(db);
  assert.equal(db.version, 8);
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS strava_tokens')));
  assert.ok(db.queries.some((sql) => sql.includes('CREATE TABLE IF NOT EXISTS strava_oauth_states')));
  assert.ok(!db.queries.some((sql) => sql.includes('DROP TABLE')));
  assert.ok(!db.queries.some((sql) => sql.includes('DELETE FROM')));
});

test('Migration ist bei Schema 8 ein No-op außer der Versionsabfrage', async () => {
  const db = new MigrationsDb(8);
  await migration(db);
  assert.equal(db.version, 8);
  assert.ok(!db.queries.some((sql) => sql.startsWith('ALTER TABLE')));
  assert.ok(!db.queries.some((sql) => sql.startsWith('CREATE TABLE IF NOT EXISTS users')));
});
