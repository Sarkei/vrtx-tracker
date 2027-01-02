import { test } from 'node:test';
import assert from 'node:assert/strict';
import { tagWirdUebersprungen } from '../src/garmin-sync-fenster.ts';

const HEUTE = '2027-01-02';
const GESTERN = '2027-01-01';
const JETZT = Date.parse('2027-01-02T12:00:00Z');
const STUNDE_MS = 60 * 60_000;

test('Gestern wird trotz frischer Zeile nicht übersprungen', () => {
  assert.equal(
    tagWirdUebersprungen(GESTERN, JETZT - STUNDE_MS, JETZT, HEUTE, GESTERN),
    false,
  );
});

test('Heute wird trotz frischer Zeile nicht übersprungen', () => {
  assert.equal(
    tagWirdUebersprungen(HEUTE, JETZT - STUNDE_MS, JETZT, HEUTE, GESTERN),
    false,
  );
});

test('Vorgestern wird bei einer Zeile jünger als 24 Stunden übersprungen', () => {
  assert.equal(
    tagWirdUebersprungen('2026-12-31', JETZT - STUNDE_MS, JETZT, HEUTE, GESTERN),
    true,
  );
});

test('Vorgestern wird nach mehr als 24 Stunden wieder geholt', () => {
  assert.equal(
    tagWirdUebersprungen('2026-12-31', JETZT - 25 * STUNDE_MS, JETZT, HEUTE, GESTERN),
    false,
  );
});

test('Bei ungültigem Aktualisierungszeitpunkt wird vorgestern nicht übersprungen', () => {
  assert.equal(
    tagWirdUebersprungen('2026-12-31', Number.NaN, JETZT, HEUTE, GESTERN),
    false,
  );
});
