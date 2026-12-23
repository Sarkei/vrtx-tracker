/**
 * Postgres-Zugriff und Migration. Alle Aufrufer arbeiten gegen das schmale
 * DbClient-Interface, damit Tests einen Fake-Pool einschleusen können.
 */
import { Pool } from 'pg';
import { liesKonfig } from './config.js';

/**
 * Schmaler Ergebnistyp statt pg.QueryResult, damit Test-Fakes ohne die
 * pg-eigenen Pflichtfelder (command, oid, fields) zuweisbar bleiben.
 */
export type AbfrageErgebnis = { rows: any[]; rowCount: number };

export type DbClient = {
  query: (text: string, params?: unknown[]) => Promise<AbfrageErgebnis>;
};

export function erstellePool(): Pool {
  const k = liesKonfig();
  return new Pool({
    host: k.pg.host,
    port: k.pg.port,
    user: k.pg.user,
    password: k.pg.password,
    database: k.pg.database,
    max: 10,
  });
}

const SCHEMA_VERSION = 1;

export async function migration(db: DbClient): Promise<void> {
  await db.query(`CREATE TABLE IF NOT EXISTS meta (schluessel text primary key, wert text)`);
  const hat = await db.query(`SELECT wert FROM meta WHERE schluessel = 'schema_version'`);
  const aktuell = Number(hat.rows[0]?.wert ?? 0);
  if (aktuell >= SCHEMA_VERSION) return;

  await db.query(`
    CREATE TABLE IF NOT EXISTS users (
      id serial primary key,
      email text not null unique,
      passwort_hash text not null,
      created_at timestamptz not null default now()
    );
    CREATE TABLE IF NOT EXISTS garmin_tokens (
      user_id integer primary key references users(id) on delete cascade,
      tokens_enc text not null,
      aktualisiert timestamptz not null default now()
    );
    CREATE TABLE IF NOT EXISTS garmin_tage (
      user_id integer not null references users(id) on delete cascade,
      datum date not null,
      daten_bis text,
      schritte integer, distanz_m integer, etagen integer,
      kcal_aktiv integer, kcal_gesamt integer, kcal_ruhe integer,
      hf_ruhe integer, hf_min integer, hf_max integer,
      stress_avg integer, stress_max integer,
      body_battery_max integer, body_battery_min integer,
      spo2_tag numeric, atem_tag numeric, hrv numeric, hrv_status text,
      vo2max numeric, fitness_alter integer, gewicht_kg numeric,
      readiness integer, readiness_level text,
      training_status text, fitness_trend numeric,
      aktualisiert timestamptz not null default now(),
      primary key (user_id, datum)
    );
    CREATE TABLE IF NOT EXISTS garmin_schlaf (
      user_id integer not null references users(id) on delete cascade,
      datum date not null,
      dauer_s integer, score integer, qualitaet text,
      tief_s integer, leicht_s integer, rem_s integer, wach_s integer,
      schlaf_stress numeric, schlaf_hf numeric,
      spo2_nacht numeric, atem_nacht numeric,
      aktualisiert timestamptz not null default now(),
      primary key (user_id, datum)
    );
    CREATE TABLE IF NOT EXISTS garmin_aktivitaeten (
      user_id integer not null references users(id) on delete cascade,
      garmin_id text not null,
      name text, typ text,
      start_ts timestamptz, dauer_s integer, distanz_m integer, kcal integer,
      primary key (user_id, garmin_id)
    );
    CREATE TABLE IF NOT EXISTS eigene_lebensmittel (
      id serial primary key,
      user_id integer not null references users(id) on delete cascade,
      name text not null, marke text, barcode text,
      kcal100 numeric not null, eiweiss100 numeric, kohlen100 numeric, fett100 numeric,
      portion_g numeric,
      created_at timestamptz not null default now(),
      updated_at timestamptz not null default now()
    );
    CREATE TABLE IF NOT EXISTS tagebuch (
      id serial primary key,
      user_id integer not null references users(id) on delete cascade,
      client_id text not null unique,
      datum date not null, mahlzeit text not null,
      name text not null, gramm numeric,
      kcal numeric not null, eiweiss numeric, kohlenhydrate numeric, fett numeric,
      created_at timestamptz not null default now()
    );
    CREATE TABLE IF NOT EXISTS trainings_sess (
      id serial primary key,
      user_id integer not null references users(id) on delete cascade,
      client_id text not null unique,
      name text not null, plan_tag text,
      start_ts timestamptz not null, end_ts timestamptz, dauer_s integer,
      notizen text,
      created_at timestamptz not null default now()
    );
    CREATE TABLE IF NOT EXISTS trainings_saetze (
      id serial primary key,
      sess_id integer not null references trainings_sess(id) on delete cascade,
      uebung text not null, satz_nr integer not null,
      wiederholungen integer, gewicht_kg numeric, rpe numeric, dauer_s integer, erledigt boolean
    );
    CREATE TABLE IF NOT EXISTS cardio_aktivitaeten (
      id serial primary key,
      user_id integer not null references users(id) on delete cascade,
      client_id text not null unique,
      typ text not null,
      start_ts timestamptz not null, dauer_s integer, distanz_m integer,
      kcal integer, hf_avg integer, hf_max integer,
      notizen text, track jsonb,
      created_at timestamptz not null default now()
    );
    CREATE TABLE IF NOT EXISTS koerper (
      user_id integer not null references users(id) on delete cascade,
      datum date not null,
      gewicht_kg numeric, wasser_ml integer,
      aktualisiert timestamptz not null default now(),
      primary key (user_id, datum)
    );
  `);
  await db.query(
    `INSERT INTO meta (schluessel, wert) VALUES ('schema_version', $1)
     ON CONFLICT (schluessel) DO UPDATE SET wert = $1`,
    [String(SCHEMA_VERSION)],
  );
}
