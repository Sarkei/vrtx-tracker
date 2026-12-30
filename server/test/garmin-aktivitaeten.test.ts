import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  garminAktivitaetenLaden,
  normalisiereAktivitaetenTage,
} from '../src/garmin-aktivitaeten.ts';
import type { DbClient } from '../src/db.ts';

test('Aktivitätenzeitraum normalisiert ungültige und extreme Werte', () => {
  assert.equal(normalisiereAktivitaetenTage('abc'), 30);
  assert.equal(normalisiereAktivitaetenTage(''), 30);
  assert.equal(normalisiereAktivitaetenTage(null), 30);
  assert.equal(normalisiereAktivitaetenTage(-4), 1);
  assert.equal(normalisiereAktivitaetenTage(999), 365);
  assert.equal(normalisiereAktivitaetenTage('30.9'), 30);
});

test('Aktivitätenabfrage typisiert den Tage-Parameter ausdrücklich als integer', async () => {
  const aufrufe: Array<{ text: string; params: unknown[] }> = [];
  const db: DbClient = {
    async query(text: string, params: unknown[] = []) {
      aufrufe.push({ text, params });
      return { rows: [{ garmin_id: 'neu' }], rowCount: 1 };
    },
  };
  const ergebnis = await garminAktivitaetenLaden(db, 7, '30');
  assert.equal(ergebnis.fensterTage, 30);
  assert.equal(ergebnis.aktivitaeten.length, 1);
  assert.match(aufrufe[0]!.text, /CURRENT_DATE - CAST\(\$2 AS integer\)/);
  assert.deepEqual(aufrufe[0]!.params, [7, 30]);
});
