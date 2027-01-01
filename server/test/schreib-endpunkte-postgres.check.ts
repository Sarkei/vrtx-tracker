/**
 * Postgres-Integrationstest für die schreibenden Ernährungs-Endpunkte.
 *
 * Gegen eine ECHTE Postgres-Datenbank (keine Fake-DB): Die Fake-DB-Tests
 * prüfen nur die aufgezeichneten SQL-Texte; Fehler wie falsche Spalten-/
 * Platzhalterzahlen (Regressionen F2 und F5 aus dem Review zu 2.1.0) sieht
 * nur ein echter Server. Dieser Check fährt deshalb die App mit einem
 * echten pg-Pool und prüft die Datensätze danach per SELECT.
 *
 * Ablauf: Schema der Test-DB wird zurückgesetzt und migriert, ein
 * Testnutzer wird per API registriert, dann:
 *  (a) POST /api/ernaehrung/lebensmittel muss 201 liefern und der
 *      Datensatz muss in eigene_lebensmittel stehen.
 *  (b) POST /api/sync/mahlzeitenvorlagen mit einem Item, dessen foodId
 *      auf das Lebensmittel aus (a) zeigt, muss 200 liefern und das Item
 *      muss inkl. food_id in mahlzeiten_vorlagen_items stehen.
 *
 * Sicherheitsregel wie beim Migrations-Check: Die Verbindung kommt aus
 * VRTX_TEST_PG_URL und der Datenbankname muss "test" enthalten — der Check
 * löscht das komplette public-Schema und darf nie auf eine Produktiv-DB
 * zeigen. Durch den Schema-Reset ist er idempotent wiederholbar.
 *
 * Aufruf: npm run test:postgres (führt Migrations- und diesen Check aus)
 * oder einzeln: VRTX_TEST_PG_URL=postgres://… node --import tsx test/schreib-endpunkte-postgres.check.ts
 */
import assert from 'node:assert/strict';
import { Client, Pool } from 'pg';
import { migration } from '../src/db.ts';
import { erstelleApp } from '../src/server.ts';
import type { Konfig } from '../src/config.ts';

const url = process.env.VRTX_TEST_PG_URL;
if (!url) throw new Error('VRTX_TEST_PG_URL fehlt.');

const client = new Client({ connectionString: url });
await client.connect();

let pool: Pool | undefined;
let server: ReturnType<ReturnType<typeof erstelleApp>['listen']> | undefined;
try {
  const dbName = await client.query('SELECT current_database() AS name');
  const name = String(dbName.rows[0]?.name ?? '');
  assert.ok(
    name.includes('test'),
    `Sicherheitsstopp: Datenbank "${name}" ist keine Test-Datenbank (Name muss "test" enthalten).`,
  );

  // Idempotenz: bei jedem Lauf mit leerem, migriertem Schema starten.
  await client.query('DROP SCHEMA public CASCADE');
  await client.query('CREATE SCHEMA public');
  await migration(client);

  pool = new Pool({ connectionString: url });
  const konfig: Konfig = {
    port: 0,
    jwtSecret: 'postgres-check-secret',
    pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: name },
    vision: { url: 'http://invalid', key: null, modell: 'm' },
    version: 'postgres-check',
    sha: 'check',
  };
  const app = erstelleApp(konfig, pool);
  const srv = app.listen(0);
  server = srv;
  await new Promise<void>((erf) => srv.once('listening', erf));
  const adresse = srv.address();
  const port = typeof adresse === 'object' && adresse ? adresse.port : 0;
  assert.ok(port > 0, 'Testserver hat keinen Port.');
  const basis = `http://127.0.0.1:${port}`;

  async function post(pfad: string, body: unknown, token?: string): Promise<Response> {
    return fetch(basis + pfad, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
      },
      body: JSON.stringify(body),
    });
  }

  // Testnutzer per API anlegen (eindeutig, falls der Schema-Reset je entfällt).
  const lauf = `${Date.now()}-${Math.floor(Math.random() * 1_000_000)}`;
  const email = `schreib-check-${lauf}@test.invalid`;
  const reg = await post('/api/auth/register', { email, passwort: 'super-geheim-9' });
  assert.equal(reg.status, 201, `Registrierung: HTTP ${reg.status}`);
  const { token } = (await reg.json()) as { token: string };
  assert.ok(token, 'Registrierung lieferte kein Token.');
  const nutzer = await client.query('SELECT id FROM users WHERE email = $1', [email]);
  const userId = nutzer.rows[0]?.id as number;
  assert.equal(typeof userId, 'number');

  // (a) Eigenes Lebensmittel anlegen — Regression F2 (kaputtes INSERT).
  const lmAntwort = await post('/api/ernaehrung/lebensmittel', {
    name: 'Check-Joghurt',
    marke: 'Eigenmarke',
    barcode: '4000417025005',
    kcal100: 95,
    eiweiss100: 5,
    kohlen100: 8,
    fett100: 4,
    ballaststoffe100: 0.5,
    zucker100: 7,
    salz100: 0.1,
    portionG: 150,
    portionLabel: 'Becher',
  }, token);
  const lmText = await lmAntwort.text();
  assert.equal(lmAntwort.status, 201, `Lebensmittel anlegen: HTTP ${lmAntwort.status} — ${lmText}`);
  const lmBody = JSON.parse(lmText) as { lebensmittel?: { id?: number } };
  const foodId = lmBody.lebensmittel?.id;
  assert.equal(typeof foodId, 'number', 'Antwort enthält keine Lebensmittel-ID.');

  const lmZeilen = await client.query(
    'SELECT id, name, kcal100 FROM eigene_lebensmittel WHERE user_id = $1 AND name = $2',
    [userId, 'Check-Joghurt'],
  );
  assert.equal(lmZeilen.rows.length, 1, 'Lebensmittel steht nicht in eigene_lebensmittel.');
  assert.equal(lmZeilen.rows[0]?.id, foodId);
  assert.equal(Number(lmZeilen.rows[0]?.kcal100), 95);

  // (b) Mahlzeitenvorlage mit Item synchronisieren — Regression F5
  // (fehlende food_id-Spalte im Items-INSERT, kaputtes Eltern-INSERT).
  const syncAntwort = await post('/api/sync/mahlzeitenvorlagen', {
    vorlagen: [{
      clientId: `meal-check-${lauf}`,
      name: 'Check-Frühstück',
      mahlzeit: 'fruehstueck',
      items: [{
        foodId,
        name: 'Check-Joghurt',
        gramm: 150,
        portionAmount: 1,
        portionUnit: 'Becher',
        kcal: 143,
        eiweiss: 7.5,
        kohlenhydrate: 12,
        fett: 6,
        ballaststoffe: 0.8,
        zucker: 10.5,
        salz: 0.15,
        sortIndex: 0,
      }],
    }],
  }, token);
  const syncText = await syncAntwort.text();
  assert.equal(syncAntwort.status, 200, `Mahlzeitenvorlagen-Sync: HTTP ${syncAntwort.status} — ${syncText}`);

  const itemZeilen = await client.query(
    `SELECT i.food_id, i.name, i.gramm
       FROM mahlzeiten_vorlagen_items i
       JOIN mahlzeiten_vorlagen v ON v.id = i.vorlage_id
      WHERE v.user_id = $1 AND v.client_id = $2`,
    [userId, `meal-check-${lauf}`],
  );
  assert.equal(itemZeilen.rows.length, 1, 'Vorlagen-Item steht nicht in mahlzeiten_vorlagen_items.');
  assert.equal(itemZeilen.rows[0]?.food_id, foodId, 'food_id des Items zeigt nicht auf das Lebensmittel aus (a).');
  assert.equal(itemZeilen.rows[0]?.name, 'Check-Joghurt');
  assert.equal(Number(itemZeilen.rows[0]?.gramm), 150);

  console.log(JSON.stringify({
    datenbank: name,
    lebensmittel: { status: 201, id: foodId },
    mahlzeitenvorlage: { status: 200, items: itemZeilen.rows.length, foodId },
  }));
} finally {
  server?.close();
  await pool?.end();
  await client.end();
}
