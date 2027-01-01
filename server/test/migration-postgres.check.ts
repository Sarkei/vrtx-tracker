import assert from 'node:assert/strict';
import { Client, Pool } from 'pg';
import { inTransaktion, migration, SCHEMA_VERSION } from '../src/db.ts';
import { garminAktivitaetenLaden } from '../src/garmin-aktivitaeten.ts';

const url = process.env.VRTX_TEST_PG_URL;
if (!url) throw new Error('VRTX_TEST_PG_URL fehlt.');
const client = new Client({ connectionString: url });
await client.connect();
try {
  const dbName = await client.query('SELECT current_database() AS name');
  assert.equal(dbName.rows[0]?.name, 'vrtx_schema5_test');
  assert.ok(url.includes('/vrtx_schema5_test'));

  await client.query('DROP SCHEMA public CASCADE');
  await client.query('CREATE SCHEMA public');
  await migration(client);

  const user = await client.query(
    "INSERT INTO users (email, passwort_hash) VALUES ('schema5@test.invalid', NULL) RETURNING id",
  );
  const userId = user.rows[0]?.id;
  assert.equal(typeof userId, 'number');
  await client.query(
    'INSERT INTO training_vorlagen (user_id, client_id, name) VALUES ($1,$2,$3)',
    [userId, 'training-bestand', 'Bestandstraining'],
  );
  await client.query(
    'INSERT INTO mahlzeiten_vorlagen (user_id, client_id, name, mahlzeit) VALUES ($1,$2,$3,$4)',
    [userId, 'meal-bestand', 'Bestandsmahlzeit', 'fruehstueck'],
  );
  await client.query(
    'INSERT INTO supplements (user_id, client_id, name) VALUES ($1,$2,$3)',
    [userId, 'supplement-bestand', 'Bestandssupplement'],
  );
  await client.query(
    'INSERT INTO sync_tombstones (user_id, entity_type, entity_id) VALUES ($1,$2,$3)',
    [userId, 'diary', 'diary-bestand'],
  );

  const tabellen = [
    'users',
    'training_vorlagen',
    'mahlzeiten_vorlagen',
    'supplements',
    'sync_tombstones',
  ];
  async function zaehlen(): Promise<Record<string, number>> {
    const ergebnis: Record<string, number> = {};
    for (const tabelle of tabellen) {
      const r = await client.query('SELECT count(*)::int AS anzahl FROM ' + tabelle);
      ergebnis[tabelle] = r.rows[0]?.anzahl;
    }
    return ergebnis;
  }

  const vorher = await zaehlen();
  await client.query('DROP TABLE tages_vorlagen_items');
  await client.query('DROP TABLE tages_vorlagen');
  await client.query("UPDATE meta SET wert = '4' WHERE schluessel = 'schema_version'");

  await migration(client);

  const nachher = await zaehlen();
  assert.deepEqual(nachher, vorher);
  const version = await client.query(
    "SELECT wert FROM meta WHERE schluessel = 'schema_version'",
  );
  assert.equal(version.rows[0]?.wert, String(SCHEMA_VERSION));
  const neueTabellen = await client.query(
    "SELECT table_name FROM information_schema.tables WHERE table_schema = 'public' AND table_name IN ('tages_vorlagen','tages_vorlagen_items') ORDER BY table_name",
  );
  assert.deepEqual(
    neueTabellen.rows.map((row) => row.table_name),
    ['tages_vorlagen', 'tages_vorlagen_items'],
  );
  const spalten = await client.query(
    "SELECT column_name FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'tages_vorlagen_items' ORDER BY ordinal_position",
  );
  for (const spalte of ['food_id', 'mahlzeit', 'portion_amount', 'portion_unit', 'ballaststoffe', 'zucker', 'salz', 'sort_index']) {
    assert.ok(spalten.rows.some((row) => row.column_name === spalte));
  }
  await client.query(
    `INSERT INTO garmin_aktivitaeten (user_id, garmin_id, name, start_ts) VALUES
       ($1, 'aktiv-neu', 'Lauf', now()),
       ($1, 'aktiv-alt', 'Alter Lauf', now() - interval '400 days')`,
    [userId],
  );
  const aktiveFenster = await garminAktivitaetenLaden(client, userId, 30);
  assert.equal(aktiveFenster.fensterTage, 30);
  assert.deepEqual(aktiveFenster.aktivitaeten.map((row) => row.garmin_id), ['aktiv-neu']);
  const ungueltigesFenster = await garminAktivitaetenLaden(client, userId, 'ungueltig');
  assert.equal(ungueltigesFenster.fensterTage, 30);

  const pool = new Pool({ connectionString: url });
  try {
    await inTransaktion(pool, async (tx) => {
      const vorlage = await tx.query(
        'INSERT INTO tages_vorlagen (user_id, client_id, name) VALUES ($1, $2, $3) RETURNING id',
        [userId, 'tx-commit', 'Commit-Probe'],
      );
      await tx.query(
        'INSERT INTO tages_vorlagen_items (vorlage_id, mahlzeit, name, kcal, sort_index) VALUES ($1, $2, $3, $4, $5)',
        [vorlage.rows[0]?.id, 'mittag', 'Commit-Eintrag', 100, 0],
      );
    });
    await assert.rejects(
      inTransaktion(pool, async (tx) => {
        await tx.query(
          'INSERT INTO tages_vorlagen (user_id, client_id, name) VALUES ($1, $2, $3)',
          [userId, 'tx-rollback', 'Rollback-Probe'],
        );
        throw new Error('Erwarteter Rollback-Probe-Fehler');
      }),
      /Erwarteter Rollback-Probe-Fehler/,
    );
    const vorlagen = await pool.query(
      "SELECT client_id FROM tages_vorlagen WHERE user_id = $1 AND client_id IN ('tx-commit','tx-rollback') ORDER BY client_id",
      [userId],
    );
    assert.deepEqual(vorlagen.rows.map((row) => row.client_id), ['tx-commit']);
    const items = await pool.query(
      "SELECT count(*)::int AS anzahl FROM tages_vorlagen_items i JOIN tages_vorlagen v ON v.id = i.vorlage_id WHERE v.user_id = $1 AND v.client_id = 'tx-commit'",
      [userId],
    );
    assert.equal(items.rows[0]?.anzahl, 1);
    console.log(JSON.stringify({ transaktionCommit: 'tx-commit', transaktionRollback: 'tx-rollback entfernt', commitItems: 1 }));
  } finally {
    await pool.end();
  }

  console.log(JSON.stringify({ datenbank: dbName.rows[0].name, vorher, nachher, schemaVersion: SCHEMA_VERSION, neueTabellen: neueTabellen.rows.map((row) => row.table_name), aktivitaetenFenster: aktiveFenster.aktivitaeten.length }));
} finally {
  await client.end();
}
