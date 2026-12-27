import { test } from 'node:test';
import assert from 'node:assert/strict';
import { normalisiere } from '../src/off.ts';
import { parseVisionAntwort } from '../src/vision.ts';
import { loginFehlerText } from '../src/garmin.ts';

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

test('Garmin: Fehlerdaten werden erkannt', () => {
  assert.match(loginFehlerText({ name: 'InvalidCredentials' }), /falsch/i);
  assert.match(loginFehlerText(new Error('HTTP 429 throttled')), /gedrosselt/i);
  assert.match(loginFehlerText(new Error('Netzwerk weg')), /fehlgeschlagen/);
});
