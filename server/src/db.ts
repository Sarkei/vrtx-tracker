/**
 * Postgres-Zugriff und versionierte Migrationen. Alle Aufrufer arbeiten gegen
 * das schmale DbClient-Interface, damit Tests einen Fake-Pool einschleusen können.
 */
import { Pool, types } from 'pg';
import { liesKonfig } from './config.js';

// PostgreSQL DATE ist ein Kalendertag ohne Zeitzone. Als Text bleibt er
// in JSON eindeutig JJJJ-MM-TT statt als ISO-Zeitstempel zu erscheinen.
types.setTypeParser(1082, (wert: string) => wert);

export type AbfrageErgebnis = { rows: any[]; rowCount: number };

export type DbClient = {
  query: (text: string, params?: unknown[]) => Promise<AbfrageErgebnis>;
};

type TransaktionsClient = DbClient & { release: () => void };
type VerbindungsDb = DbClient & { connect: () => Promise<TransaktionsClient> };

/**
 * Führt zusammengehörige Schreibzugriffe auf derselben Verbindung atomar aus.
 * Die Antwort darf erst nach erfolgreichem COMMIT gesendet werden.
 */
export async function inTransaktion<T>(
  db: DbClient,
  arbeit: (client: DbClient) => Promise<T>,
): Promise<T> {
  const verbindung = db as VerbindungsDb;
  if (typeof verbindung.connect !== 'function') {
    throw new Error('Transaktion benötigt eine verbindungsbasierte Datenbank.');
  }
  const client = await verbindung.connect();
  let begonnen = false;
  try {
    await client.query('BEGIN');
    begonnen = true;
    const ergebnis = await arbeit(client);
    await client.query('COMMIT');
    return ergebnis;
  } catch (fehler) {
    if (begonnen) {
      try {
        await client.query('ROLLBACK');
      } catch {
        // Der ursprüngliche Fachfehler bleibt die relevante Fehlerursache.
      }
    }
    throw fehler;
  } finally {
    client.release();
  }
}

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

export const SCHEMA_VERSION = 8;

async function versionSetzen(db: DbClient, version: number): Promise<void> {
  await db.query(
    `INSERT INTO meta (schluessel, wert) VALUES ('schema_version', $1)
     ON CONFLICT (schluessel) DO UPDATE SET wert = $1`,
    [String(version)],
  );
}

async function basisSchema(db: DbClient): Promise<void> {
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
}

/**
 * Migration 2 ist additiv und erhält alle Bestandskonten und Trainingsdaten.
 * Frischinstallationen durchlaufen bewusst denselben Pfad wie Bestandsysteme.
 */
export async function migration(db: DbClient): Promise<void> {
  await db.query(`CREATE TABLE IF NOT EXISTS meta (schluessel text primary key, wert text)`);
  const hat = await db.query(`SELECT wert FROM meta WHERE schluessel = 'schema_version'`);
  let aktuell = Number(hat.rows[0]?.wert ?? 0);

  if (aktuell === 0) {
    await basisSchema(db);
    await versionSetzen(db, 1);
    aktuell = 1;
  }

  if (aktuell < 2) {
    await db.query('ALTER TABLE users ALTER COLUMN passwort_hash DROP NOT NULL');
    await db.query(`ALTER TABLE users ADD COLUMN IF NOT EXISTS auth_provider text not null default 'password'`);
    await db.query(`ALTER TABLE users ADD COLUMN IF NOT EXISTS display_name text not null default ''`);
    await db.query('ALTER TABLE users ADD COLUMN IF NOT EXISTS onboarding_completed boolean not null default false');
    await db.query('ALTER TABLE users ADD COLUMN IF NOT EXISTS onboarding_version integer not null default 0');
    await db.query(`ALTER TABLE users ADD COLUMN IF NOT EXISTS profile_json jsonb not null default '{}'::jsonb`);
    await db.query('ALTER TABLE users ADD COLUMN IF NOT EXISTS garmin_email text');
    await db.query(`CREATE UNIQUE INDEX IF NOT EXISTS users_garmin_email_eindeutig
      ON users (garmin_email) WHERE garmin_email IS NOT NULL`);
    await versionSetzen(db, 2);
  }

  if (aktuell < 3) {
    await db.query(`
      ALTER TABLE trainings_sess ADD COLUMN IF NOT EXISTS feedback_json jsonb;
      ALTER TABLE trainings_sess ADD COLUMN IF NOT EXISTS updated_at timestamptz;
      ALTER TABLE trainings_sess ADD COLUMN IF NOT EXISTS deleted_at timestamptz;
      ALTER TABLE trainings_saetze ADD COLUMN IF NOT EXISTS client_id text;
      ALTER TABLE trainings_saetze ADD COLUMN IF NOT EXISTS template_exercise_id integer;
      ALTER TABLE trainings_saetze ADD COLUMN IF NOT EXISTS rest_sec integer not null default 90;
      ALTER TABLE trainings_saetze ADD COLUMN IF NOT EXISTS notes text;
      ALTER TABLE trainings_saetze ADD COLUMN IF NOT EXISTS updated_at timestamptz;
      ALTER TABLE cardio_aktivitaeten ADD COLUMN IF NOT EXISTS updated_at timestamptz;
      ALTER TABLE cardio_aktivitaeten ADD COLUMN IF NOT EXISTS deleted_at timestamptz;
      ALTER TABLE tagebuch ADD COLUMN IF NOT EXISTS food_id integer;
      ALTER TABLE tagebuch ADD COLUMN IF NOT EXISTS portion_amount numeric;
      ALTER TABLE tagebuch ADD COLUMN IF NOT EXISTS portion_unit text;
      ALTER TABLE tagebuch ADD COLUMN IF NOT EXISTS ballaststoffe numeric;
      ALTER TABLE tagebuch ADD COLUMN IF NOT EXISTS zucker numeric;
      ALTER TABLE tagebuch ADD COLUMN IF NOT EXISTS salz numeric;
      ALTER TABLE tagebuch ADD COLUMN IF NOT EXISTS updated_at timestamptz;
      ALTER TABLE tagebuch ADD COLUMN IF NOT EXISTS deleted_at timestamptz;
      ALTER TABLE eigene_lebensmittel ADD COLUMN IF NOT EXISTS ballaststoffe100 numeric;
      ALTER TABLE eigene_lebensmittel ADD COLUMN IF NOT EXISTS zucker100 numeric;
      ALTER TABLE eigene_lebensmittel ADD COLUMN IF NOT EXISTS salz100 numeric;
      ALTER TABLE eigene_lebensmittel ADD COLUMN IF NOT EXISTS portion_label text;
      ALTER TABLE eigene_lebensmittel ADD COLUMN IF NOT EXISTS deleted_at timestamptz;
      ALTER TABLE garmin_aktivitaeten ADD COLUMN IF NOT EXISTS hf_avg integer;
      ALTER TABLE garmin_aktivitaeten ADD COLUMN IF NOT EXISTS hf_max integer;
      ALTER TABLE garmin_aktivitaeten ADD COLUMN IF NOT EXISTS details jsonb;
      ALTER TABLE garmin_aktivitaeten ADD COLUMN IF NOT EXISTS updated_at timestamptz not null default now();
      ALTER TABLE trainings_sess DROP CONSTRAINT IF EXISTS trainings_sess_client_id_key;
      ALTER TABLE cardio_aktivitaeten DROP CONSTRAINT IF EXISTS cardio_aktivitaeten_client_id_key;
      ALTER TABLE tagebuch DROP CONSTRAINT IF EXISTS tagebuch_client_id_key;
      CREATE UNIQUE INDEX IF NOT EXISTS trainings_sess_user_client ON trainings_sess(user_id, client_id);
      CREATE UNIQUE INDEX IF NOT EXISTS cardio_user_client ON cardio_aktivitaeten(user_id, client_id);
      CREATE UNIQUE INDEX IF NOT EXISTS tagebuch_user_client ON tagebuch(user_id, client_id);
      CREATE TABLE IF NOT EXISTS training_vorlagen (
        id serial primary key,
        user_id integer not null references users(id) on delete cascade,
        client_id text not null,
        name text not null,
        description text,
        focus text,
        estimated_minutes integer not null default 45,
        created_at timestamptz not null default now(),
        updated_at timestamptz not null default now(),
        deleted_at timestamptz,
        unique(user_id, client_id)
      );
      CREATE TABLE IF NOT EXISTS training_vorlagen_uebungen (
        id serial primary key,
        vorlage_id integer not null references training_vorlagen(id) on delete cascade,
        name text not null,
        muscle_group text,
        sort_index integer not null default 0,
        target_sets integer not null default 3,
        reps_min integer not null default 8,
        reps_max integer not null default 12,
        weight_kg numeric,
        rpe numeric,
        rest_sec integer not null default 90,
        notes text
      );
      CREATE TABLE IF NOT EXISTS mahlzeiten_vorlagen (
        id serial primary key,
        user_id integer not null references users(id) on delete cascade,
        client_id text not null,
        name text not null,
        mahlzeit text not null,
        created_at timestamptz not null default now(),
        updated_at timestamptz not null default now(),
        deleted_at timestamptz,
        unique(user_id, client_id)
      );
      CREATE TABLE IF NOT EXISTS mahlzeiten_vorlagen_items (
        id serial primary key,
        vorlage_id integer not null references mahlzeiten_vorlagen(id) on delete cascade,
        food_id integer,
        name text not null,
        gramm numeric,
        portion_amount numeric,
        portion_unit text,
        kcal numeric not null,
        eiweiss numeric,
        kohlenhydrate numeric,
        fett numeric,
        ballaststoffe numeric,
        zucker numeric,
        salz numeric,
        sort_index integer not null default 0
      );
      CREATE TABLE IF NOT EXISTS sync_tombstones (
        user_id integer not null references users(id) on delete cascade,
        entity_type text not null,
        entity_id text not null,
        deleted_at timestamptz not null default now(),
        primary key(user_id, entity_type, entity_id)
      );
      CREATE TABLE IF NOT EXISTS garmin_sync_status (
        user_id integer primary key references users(id) on delete cascade,
        last_run timestamptz not null default now(),
        last_success timestamptz,
        report jsonb not null default '[]'::jsonb,
        fehler text
      );
    `);
    await versionSetzen(db, 3);
  }

  if (aktuell < 4) {
    await db.query(`
      CREATE TABLE IF NOT EXISTS supplements (
        id serial primary key,
        user_id integer not null references users(id) on delete cascade,
        client_id text not null,
        name text not null,
        dosis_mg numeric,
        aktiv boolean not null default true,
        updated_at timestamptz not null default now(),
        deleted_at timestamptz,
        unique(user_id, client_id)
      );
      CREATE TABLE IF NOT EXISTS supplement_logs (
        id serial primary key,
        user_id integer not null references users(id) on delete cascade,
        supplement_id integer not null references supplements(id) on delete cascade,
        tag_ymd text not null,
        genommen boolean not null default false,
        updated_at timestamptz not null default now(),
        unique(user_id, supplement_id, tag_ymd)
      );
      CREATE TABLE IF NOT EXISTS koerper_umfaenge (
        id serial primary key,
        user_id integer not null references users(id) on delete cascade,
        tag_ymd text not null,
        bauch_cm numeric,
        brust_cm numeric,
        bizeps_cm numeric,
        oberschenkel_cm numeric,
        wade_cm numeric,
        hals_cm numeric,
        kfa_prozent numeric,
        updated_at timestamptz not null default now(),
        unique(user_id, tag_ymd)
      );
      CREATE TABLE IF NOT EXISTS verletzungen (
        id serial primary key,
        user_id integer not null references users(id) on delete cascade,
        client_id text not null,
        bereich text not null,
        von_ymd text not null,
        bis_ymd text,
        notiz text,
        updated_at timestamptz not null default now(),
        deleted_at timestamptz,
        unique(user_id, client_id)
      );
      CREATE TABLE IF NOT EXISTS garmin_write_jobs (
        id serial primary key,
        user_id integer not null references users(id) on delete cascade,
        typ text not null,
        dedup_id text not null,
        payload jsonb not null default '{}'::jsonb,
        status text not null default 'offen',
        versuche integer not null default 0,
        fehler text,
        erstellt timestamptz not null default now(),
        erledigt timestamptz,
        unique(user_id, typ, dedup_id)
      );
      CREATE INDEX IF NOT EXISTS garmin_write_jobs_aktiv
        ON garmin_write_jobs (user_id, status, id);
    `);
    await versionSetzen(db, 4);
  }

  if (aktuell < 5) {
    await db.query(`
      CREATE TABLE IF NOT EXISTS tages_vorlagen (
        id serial primary key,
        user_id integer not null references users(id) on delete cascade,
        client_id text not null,
        name text not null,
        created_at timestamptz not null default now(),
        updated_at timestamptz not null default now(),
        deleted_at timestamptz,
        unique(user_id, client_id)
      );
      CREATE TABLE IF NOT EXISTS tages_vorlagen_items (
        id serial primary key,
        vorlage_id integer not null references tages_vorlagen(id) on delete cascade,
        food_id integer,
        mahlzeit text not null,
        name text not null,
        gramm numeric,
        portion_amount numeric,
        portion_unit text,
        kcal numeric not null,
        eiweiss numeric,
        kohlenhydrate numeric,
        fett numeric,
        ballaststoffe numeric,
        zucker numeric,
        salz numeric,
        sort_index integer not null default 0
      );
      CREATE INDEX IF NOT EXISTS tages_vorlagen_items_vorlage
        ON tages_vorlagen_items (vorlage_id, sort_index);
    `);
    await versionSetzen(db, 5);
  }

  if (aktuell < 6) {
    await db.query(`
      ALTER TABLE training_vorlagen_uebungen ADD COLUMN IF NOT EXISTS block_client_id text;
      ALTER TABLE training_vorlagen_uebungen ADD COLUMN IF NOT EXISTS block_typ text not null default 'single';
      ALTER TABLE training_vorlagen_uebungen ADD COLUMN IF NOT EXISTS block_position integer not null default 0;
      ALTER TABLE training_vorlagen_uebungen ADD COLUMN IF NOT EXISTS gruppe_key text;
      ALTER TABLE training_vorlagen_uebungen ADD COLUMN IF NOT EXISTS satz_typ text not null default 'normal';
      ALTER TABLE training_vorlagen_uebungen ADD COLUMN IF NOT EXISTS work_sec integer;
      ALTER TABLE training_vorlagen_uebungen ADD COLUMN IF NOT EXISTS interval_sec integer;
      ALTER TABLE training_vorlagen_uebungen ADD COLUMN IF NOT EXISTS rounds integer;
      ALTER TABLE training_vorlagen_uebungen ADD COLUMN IF NOT EXISTS duration_min numeric;
      ALTER TABLE training_vorlagen_uebungen ADD COLUMN IF NOT EXISTS coach_text text;
      ALTER TABLE trainings_sess ADD COLUMN IF NOT EXISTS struktur_json jsonb;
      ALTER TABLE trainings_saetze ADD COLUMN IF NOT EXISTS block_client_id text;
      ALTER TABLE trainings_saetze ADD COLUMN IF NOT EXISTS block_typ text not null default 'single';
      ALTER TABLE trainings_saetze ADD COLUMN IF NOT EXISTS runde integer;
      ALTER TABLE trainings_saetze ADD COLUMN IF NOT EXISTS gruppe_key text;
      ALTER TABLE trainings_saetze ADD COLUMN IF NOT EXISTS satz_typ text not null default 'normal';
      ALTER TABLE trainings_saetze ADD COLUMN IF NOT EXISTS completed_at timestamptz;
      ALTER TABLE cardio_aktivitaeten ADD COLUMN IF NOT EXISTS route_client_id text;
      ALTER TABLE cardio_aktivitaeten ADD COLUMN IF NOT EXISTS garmin_activity_id text;
      ALTER TABLE mahlzeiten_vorlagen ADD COLUMN IF NOT EXISTS portionen numeric not null default 1;
      ALTER TABLE mahlzeiten_vorlagen ADD COLUMN IF NOT EXISTS anleitung text;
      ALTER TABLE mahlzeiten_vorlagen ADD COLUMN IF NOT EXISTS quelle text not null default 'manuell';
      ALTER TABLE mahlzeiten_vorlagen ADD COLUMN IF NOT EXISTS ki_konfidenz numeric;
      ALTER TABLE mahlzeiten_vorlagen ADD COLUMN IF NOT EXISTS ki_hinweis text;
      ALTER TABLE tagebuch ADD COLUMN IF NOT EXISTS rezept_client_id text;
      ALTER TABLE tagebuch ADD COLUMN IF NOT EXISTS quelle text not null default 'manuell';
      ALTER TABLE tagebuch ADD COLUMN IF NOT EXISTS ki_konfidenz numeric;
      ALTER TABLE tagebuch ADD COLUMN IF NOT EXISTS ki_hinweis text;
      ALTER TABLE mahlzeiten_vorlagen_items ADD COLUMN IF NOT EXISTS quelle text not null default 'manuell';
      ALTER TABLE mahlzeiten_vorlagen_items ADD COLUMN IF NOT EXISTS ki_konfidenz numeric;
      ALTER TABLE mahlzeiten_vorlagen_items ADD COLUMN IF NOT EXISTS ki_hinweis text;

      CREATE TABLE IF NOT EXISTS cardio_plaene (
        id serial primary key,
        user_id integer not null references users(id) on delete cascade,
        client_id text not null,
        name text not null,
        typ text not null,
        tag_ymd text,
        zieldistanz_m numeric,
        zieldauer_s integer,
        intensitaet_json jsonb,
        status text not null default 'geplant',
        quelle text not null default 'manuell',
        readiness_hinweis text,
        created_at timestamptz not null default now(),
        updated_at timestamptz not null default now(),
        deleted_at timestamptz,
        unique(user_id, client_id)
      );
      CREATE TABLE IF NOT EXISTS cardio_routen (
        id serial primary key,
        user_id integer not null references users(id) on delete cascade,
        client_id text not null,
        name text not null,
        profil text not null,
        start_und_ziel_koordinaten jsonb,
        waypoints_json jsonb,
        ziel_distanz_m numeric,
        tatsaechliche_distanz_m numeric,
        dauer_s integer,
        shape text,
        manoever_json jsonb,
        attribution text not null default 'OpenStreetMap contributors',
        created_at timestamptz not null default now(),
        updated_at timestamptz not null default now(),
        deleted_at timestamptz,
        unique(user_id, client_id)
      );
      CREATE TABLE IF NOT EXISTS readiness_checks (
        id serial primary key,
        user_id integer not null references users(id) on delete cascade,
        client_id text not null,
        tag_ymd text not null,
        schlaf_dauer_s integer,
        schlaf_qualitaet integer,
        symptome_json jsonb,
        stress integer,
        muskelkater integer,
        score integer,
        empfehlung text,
        erklaerung text,
        nutzer_entscheidung text,
        created_at timestamptz not null default now(),
        updated_at timestamptz not null default now(),
        deleted_at timestamptz,
        unique(user_id, client_id)
      );
      CREATE INDEX IF NOT EXISTS cardio_plaene_user_tag ON cardio_plaene(user_id, tag_ymd);
      CREATE INDEX IF NOT EXISTS cardio_routen_user_profil ON cardio_routen(user_id, profil);
      CREATE INDEX IF NOT EXISTS readiness_checks_user_tag ON readiness_checks(user_id, tag_ymd);
    `);
    await versionSetzen(db, 6);
  }

  if (aktuell < 7) {
    // F6 (Auth-Lebenszyklus): Token-Version je Nutzer (Default 0 — alle
    // bestehenden Access-Tokens ohne tv-Claim zählen als Version 0 und
    // bleiben bis zu ihrem Ablauf gültig) und Refresh-Tokens, serverseitig
    // nur als SHA-256-Hash gespeichert. Rein additiv, keine Bestandsdaten
    // werden verändert.
    await db.query(`
      ALTER TABLE users ADD COLUMN IF NOT EXISTS token_version integer not null default 0;
      CREATE TABLE IF NOT EXISTS refresh_tokens (
        id serial primary key,
        user_id integer not null references users(id) on delete cascade,
        token_hash text not null unique,
        erstellt timestamptz not null default now(),
        ablauf timestamptz not null,
        widerrufen boolean not null default false
      );
      CREATE INDEX IF NOT EXISTS refresh_tokens_user ON refresh_tokens (user_id);
    `);
    await versionSetzen(db, 7);
  }

  if (aktuell < 8) {
    // Paket 2 (Strava-Anbindung): Strava-Tokens je Nutzer (verschlüsselt,
    // wie garmin_tokens) und kurzlebige OAuth-States für den
    // Browser-Redirect — serverseitig wird nur der SHA-256-Hash des
    // State-Werts gespeichert. Rein additiv.
    await db.query(`
      CREATE TABLE IF NOT EXISTS strava_tokens (
        user_id integer primary key references users(id) on delete cascade,
        tokens_enc text not null,
        athlete_id text,
        aktualisiert timestamptz not null default now()
      );
      CREATE TABLE IF NOT EXISTS strava_oauth_states (
        state_hash text primary key,
        user_id integer not null references users(id) on delete cascade,
        ablauf timestamptz not null,
        erstellt timestamptz not null default now()
      );
    `);
    await versionSetzen(db, 8);
  }
}
