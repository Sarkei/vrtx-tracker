import { test } from 'node:test';
import assert from 'node:assert/strict';
import { GarminClient, Garmin } from 'garminconnect-js';
import {
  aktivitaetDetails,
  historieVoll,
  tagVoll,
} from '../src/garmin.ts';
import {
  aktivitaetSpeichern,
  schlafSpeichern,
  syncStatusSpeichern,
  tagSpeichern,
} from '../src/garmin-store.ts';
import { hintergrundPlan } from '../src/timer.ts';
import type { DbClient } from '../src/db.ts';

const tokens = JSON.stringify({ access_token: 'test', expires_at: 9999999999 });

function clientStummschalten(t: any): void {
  t.mock.method(GarminClient.prototype, 'setTokens', () => undefined);
  t.mock.method(GarminClient.prototype, 'getTokens', () => null);
}

test('Tagabruf meldet Endpunktfehler und behält erfolgreiche Messwerte', async (t) => {
  clientStummschalten(t);
  t.mock.method(GarminClient.prototype, 'connectapi', async (url: string) => {
    if (url.includes('/usersummary/daily')) {
      return { totalSteps: 1234, hrv: { lastNightAvg: 55 } };
    }
    if (url.includes('/dailySleepData')) throw new Error('Schlaf derzeit nicht verfuegbar');
    if (url.includes('/floors/')) return [];
    throw new Error('Unerwarteter Endpunkt: ' + url);
  });

  const tag = await tagVoll(tokens, '2026-12-27', { leicht: true });
  assert.equal(tag.steps, 1234);
  assert.equal(tag.hrv, 55);
  assert.equal(tag.berichte?.find((bericht) => bericht.endpunkt === 'Tageszusammenfassung')?.ok, true);
  const schlaf = tag.berichte?.find((bericht) => bericht.endpunkt === 'Schlaf');
  assert.equal(schlaf?.ok, false);
  assert.match(schlaf?.fehler ?? '', /nicht verfuegbar/);
});

test('Inkrementelle Historie ruft ausschließlich angefragte Datumswerte ab', async () => {
  const reihe = await historieVoll(tokens, 30, undefined, new Set<string>());
  assert.deepEqual(reihe, []);
});

test('Aktivitätsdetails sind in Payload und Berichtsstatus begrenzt', async (t) => {
  clientStummschalten(t);
  let argumente: unknown[] = [];
  t.mock.method(Garmin.prototype, 'getActivityDetails', async (...args: unknown[]) => {
    argumente = args;
    return { heartRate: [{ heartRate: 140 }] };
  });
  const ergebnis = await aktivitaetDetails(tokens, '987');
  assert.deepEqual(argumente, ['987', 600, 1200]);
  assert.equal(ergebnis.bericht.ok, true);
  assert.deepEqual(ergebnis.details, { heartRate: [{ heartRate: 140 }] });
});

test('Persistierung schützt Bestandswerte und schreibt keine leeren Tage', async () => {
  const queries: Array<{ text: string; params: unknown[] }> = [];
  const db: DbClient = {
    async query(text: string, params: unknown[] = []) {
      queries.push({ text, params });
      return { rows: [], rowCount: 1 };
    },
  };
  await tagSpeichern(db, 7, { date: '2026-12-27' });
  await schlafSpeichern(db, 7, { date: '2026-12-27' });
  assert.equal(queries.length, 0);

  await tagSpeichern(db, 7, { date: '2026-12-27', steps: 0 });
  await schlafSpeichern(db, 7, { date: '2026-12-27', sleepSecs: 0 });
  assert.equal(queries.length, 2);
  assert.match(queries[0]!.text, /COALESCE\(EXCLUDED\.schritte, garmin_tage\.schritte\)/);
  assert.match(queries[1]!.text, /COALESCE\(EXCLUDED\.dauer_s, garmin_schlaf\.dauer_s\)/);
  assert.equal(queries[0]!.params[3], 0);
  assert.equal(queries[1]!.params[2], 0);
});

test('Aktivitäten und Sync-Berichte werden vollständig persistiert', async () => {
  const queries: Array<{ text: string; params: unknown[] }> = [];
  const db: DbClient = {
    async query(text: string, params: unknown[] = []) {
      queries.push({ text, params });
      return { rows: [], rowCount: 1 };
    },
  };
  await aktivitaetSpeichern(db, 7, {
    id: '987', name: 'Lauf', hfAvg: 145, hfMax: 178,
    details: { heartRate: [{ heartRate: 145 }] },
  });
  await syncStatusSpeichern(db, 7, [
    { endpunkt: 'Schlaf', ok: false, fehler: 'Timeout' },
  ], 'Teilweise fehlgeschlagen.');
  assert.equal(queries.length, 2);
  assert.match(queries[0]!.text, /hf_avg, hf_max, details/);
  assert.match(queries[0]!.text, /COALESCE\(EXCLUDED\.details, garmin_aktivitaeten\.details\)/);
  assert.equal(queries[0]!.params[8], 145);
  assert.equal(queries[0]!.params[9], 178);
  assert.match(queries[1]!.text, /INSERT INTO garmin_sync_status/);
  assert.equal(queries[1]!.params[1], false);
});

test('Hintergrundplan reduziert Abrufe und lädt Alt Tage nur alle sechs Stunden', () => {
  assert.deepEqual(hintergrundPlan(new Date('2026-12-27T05:00:00Z')), {
    heuteLeicht: false,
    gestern: true,
  });
  assert.deepEqual(hintergrundPlan(new Date('2026-12-27T05:30:00Z')), {
    heuteLeicht: true,
    gestern: false,
  });
  assert.deepEqual(hintergrundPlan(new Date('2026-12-27T10:00:00Z')), {
    heuteLeicht: true,
    gestern: false,
  });
});
