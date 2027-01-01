import { test } from 'node:test';
import assert from 'node:assert/strict';
import { normalisiere } from '../src/off.ts';
import { parseVisionAntwort, visionStatusFehler } from '../src/vision.ts';
import { visionKeyWarnung, type Konfig } from '../src/config.ts';
import { erstelleApp } from '../src/server.ts';
import { FakeDb } from './fake-db.ts';
import { loginFehlerText } from '../src/garmin.ts';

/** Spaltenliste eines INSERT-Statements (Text zwischen Tabellenname und VALUES). */
function insertSpalten(text: string): string[] {
  const treffer = text.match(/INSERT INTO \w+ \(([^)]*)\)/s);
  assert.ok(treffer?.[1], 'INSERT ohne Spaltenliste: ' + text);
  return treffer[1].split(',').map((s) => s.trim()).filter(Boolean);
}

/** Höchste Platzhalter-Nummer ($n) eines Statements. */
function maxPlatzhalter(text: string): number {
  const nummern = [...text.matchAll(/\$(\d+)/g)].map((m) => Number(m[1]));
  return nummern.length ? Math.max(...nummern) : 0;
}

test('OFF: Normalisierung liest kcal und Makros je 100 g', () => {
  const produkt = normalisiere({
    code: '4000417025005',
    product_name: 'Haferflocken',
    brands: 'Seitenbacher, Classic',
    serving_size: '50 g',
    nutriments: {
      'energy-kcal_100g': 372,
      proteins_100g: 13.5,
      carbohydrates_100g: 58.7,
      fat_100g: 7.1,
      fiber_100g: 10.2,
      sugars_100g: 1.1,
      salt_100g: 0.02,
    },
  });
  assert.ok(produkt);
  assert.equal(produkt?.name, 'Haferflocken');
  assert.equal(produkt?.kcal100, 372);
  assert.equal(produkt?.marke, 'Seitenbacher');
  assert.equal(produkt?.portionG, 50);
  assert.equal(produkt?.ballaststoffe100, 10.2);
  assert.equal(produkt?.zucker100, 1.1);
  assert.equal(produkt?.salz100, 0.02);
});

test('OFF: Kilojoules werden in kcal umgerechnet', () => {
  const produkt = normalisiere({
    nutriments: { energy_100g: 1556 },
    product_name: 'Riegel',
  });
  assert.ok(produkt);
  assert.ok(Math.abs((produkt?.kcal100 ?? 0) - 372) < 1);
});

test('OFF: Produkt ohne Namen und ohne kcal wird verworfen', () => {
  assert.equal(normalisiere({ nutriments: {} }), null);
});

test('Vision: saubere JSON-Antwort wird geparst', () => {
  const ergebnis = parseVisionAntwort(
    '{"gerichte":[{"name":"Haferbrei","menge_g":250,"kcal":190,"eiweiss_g":8,"kohlenhydrate_g":30,"fett_g":4}],"hinweis":"Vollkorn-Frühstück"}',
  );
  assert.equal(ergebnis.gerichte.length, 1);
  assert.equal(ergebnis.gerichte[0]?.name, 'Haferbrei');
  assert.equal(ergebnis.gerichte[0]?.kcal, 190);
});

test('Vision: Markdown-Zaun wird entfernt', () => {
  const ergebnis = parseVisionAntwort(
    '```json\n{"gerichte":[{"name":"Pasta","kcal":600}]}\n```',
  );
  assert.equal(ergebnis.gerichte[0]?.name, 'Pasta');
});

test('Vision: leere Gerichte-Liste wirft', () => {
  assert.throws(() => parseVisionAntwort('{"gerichte":[]}'));
});

test('Ernährung: Eigenes Lebensmittel anlegen — INSERT ist spalten-/platzhalter-/parameterkonsistent (F2)', async () => {
  const konfig: Konfig = {
    port: 0,
    jwtSecret: 'ernaehrung-secret',
    pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: 'x' },
    vision: { url: 'http://invalid', key: null, modell: 'm' },
    version: 'test',
    sha: 'test',
  };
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
      body: JSON.stringify({ email: 'food@vrtx.test', passwort: 'super-geheim-9' }),
    });
    const { token } = (await reg.json()) as { token: string };
    const res = await fetch(basis + '/api/ernaehrung/lebensmittel', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + token },
      body: JSON.stringify({
        name: 'Testjoghurt', marke: 'Eigenmarke', barcode: '4000417025005',
        kcal100: 95, eiweiss100: 5, kohlen100: 8, fett100: 4,
        ballaststoffe100: 0.5, zucker100: 7, salz100: 0.1,
        portionG: 150, portionLabel: 'Becher',
      }),
    });
    assert.equal(res.status, 201);
    const insert = db.queries.find((q) => q.text.includes('INSERT INTO eigene_lebensmittel'));
    assert.ok(insert, 'Kein INSERT in eigene_lebensmittel aufgezeichnet');
    const spalten = insertSpalten(insert.text);
    // Regression F2: Es waren 13 Spalten, 14 Platzhalter und 13 Parameter.
    assert.equal(spalten.length, 13);
    assert.equal(maxPlatzhalter(insert.text), spalten.length);
    assert.equal(insert.params.length, spalten.length);
  } finally {
    server.close();
  }
});

test('Vision-Key-Prüfung: JWT-artiger Key warnt, normaler Key nicht', () => {
  const jwtArtig = 'eyJ' + 'a'.repeat(60) + '.' + 'b'.repeat(30) + '.' + 'c'.repeat(30);
  const warnung = visionKeyWarnung(jwtArtig);
  assert.ok(warnung);
  assert.match(warnung, /VISION_API_KEY/);
  assert.match(warnung, /Login-Token/);
  assert.ok(!warnung.includes(jwtArtig), 'Warnung darf den Key nicht enthalten');
  assert.ok(visionKeyWarnung('x'.repeat(201)), 'Überlanger Key muss warnen');
  assert.match(visionKeyWarnung(jwtArtig, 'TEXT_AI_API_KEY') ?? '', /TEXT_AI_API_KEY/);
  assert.equal(visionKeyWarnung('a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6'), null);
  assert.equal(visionKeyWarnung(null), null);
  assert.equal(visionKeyWarnung(''), null);
});

test('Vision-Status: 401/403 benennt den API-Key, andere Status bleiben generisch', () => {
  assert.match(visionStatusFehler(401).message, /VISION_API_KEY/);
  assert.match(visionStatusFehler(403).message, /VISION_API_KEY/);
  assert.match(visionStatusFehler(500).message, /antwortete mit 500/);
  assert.match(visionStatusFehler(429).message, /antwortete mit 429/);
});

test('Garmin: Fehlerdaten werden erkannt', () => {
  assert.match(loginFehlerText({ name: 'InvalidCredentials' }), /falsch/i);
  assert.match(loginFehlerText(new Error('HTTP 429 throttled')), /gedrosselt/i);
  assert.match(loginFehlerText(new Error('Netzwerk weg')), /fehlgeschlagen/);
});
