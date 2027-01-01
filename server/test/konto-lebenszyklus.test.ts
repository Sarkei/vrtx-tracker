import { test } from 'node:test';
import assert from 'node:assert/strict';
import { erstelleApp } from '../src/server.ts';
import type { Konfig } from '../src/config.ts';
import type { GarminDienste } from '../src/garmin.js';
import { FakeDb } from './fake-db.ts';

const konfig: Konfig = {
  port: 0,
  jwtSecret: 'konto-lebenszyklus-test-secret',
  pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: 'x' },
  vision: { url: 'http://invalid', key: null, modell: 'm' },
  version: 'test',
  sha: 'test',
};

const garminFake: GarminDienste = {
  anmelden: async () => ({ status: 'fehler', meldung: 'nicht genutzt' }),
  bestaetigeMfa: async () => ({ status: 'fehler', meldung: 'nicht genutzt' }),
  profilVorschau: async () => ({ vorschlag: {}, berichte: [] }),
  tokensGueltig: async () => true,
  tagVoll: async (_tokens: string, datum: string) => ({ date: datum }),
  historieVoll: async () => [],
  aktivitaeten: async () => ({ aktivitaeten: [], berichte: [] }),
  aktivitaetDetails: async () => ({ details: null, bericht: { endpunkt: 'Details', ok: true } }),
};

async function mitServer<T>(db: FakeDb, fn: (basis: string) => Promise<T>): Promise<T> {
  const app = erstelleApp(konfig, db, garminFake);
  const server = app.listen(0);
  await new Promise<void>((resolve) => server.once('listening', resolve));
  const address = server.address();
  const port = typeof address === 'object' && address ? address.port : 0;
  try {
    return await fn(`http://127.0.0.1:${port}`);
  } finally {
    server.close();
  }
}

async function anfrage(
  basis: string,
  methode: string,
  pfad: string,
  body?: unknown,
  token?: string,
): Promise<{ status: number; daten: any }> {
  const response = await fetch(`${basis}${pfad}`, {
    method: methode,
    headers: {
      ...(body !== undefined ? { 'Content-Type': 'application/json' } : {}),
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    ...(body !== undefined ? { body: JSON.stringify(body) } : {}),
  });
  return { status: response.status, daten: await response.json() };
}

const PASSWORT = 'sicheres-passwort';

async function registrieren(basis: string, email: string): Promise<any> {
  const r = await anfrage(basis, 'POST', '/api/auth/register', {
    email, passwort: PASSWORT,
  });
  assert.equal(r.status, 201);
  return r.daten;
}

/** Legt für beide Nutzer je Zeilen in Daten-, Kind-, Token- und Tombstone-Speichern an. */
function datenSaeen(db: FakeDb, aId: number, bId: number): void {
  db.tabellen.set('tagebuch', [
    { id: 1, user_id: aId, name: 'A-Eintrag' },
    { id: 2, user_id: bId, name: 'B-Eintrag' },
  ]);
  db.tabellen.set('koerper', [
    { user_id: aId, datum: '2026-12-30', gewicht_kg: 80 },
    { user_id: bId, datum: '2026-12-30', gewicht_kg: 70 },
  ]);
  db.tabellen.set('trainings_sess', [
    { id: 10, user_id: aId },
    { id: 11, user_id: bId },
  ]);
  db.tabellen.set('trainings_saetze', [
    { id: 100, sess_id: 10, uebung: 'Kniebeuge' },
    { id: 101, sess_id: 11, uebung: 'Bankdrücken' },
  ]);
  db.tokens.set(aId, 'verschluesselte-tokens-a');
  db.tokens.set(bId, 'verschluesselte-tokens-b');
  db.syncTombstones.set(`${aId}|tagebuch|a-1`, new Date('2026-12-30T10:00:00Z'));
  db.syncTombstones.set(`${bId}|tagebuch|b-1`, new Date('2026-12-30T10:00:00Z'));
}

function datenVon(db: FakeDb, tabelle: string, userId: number): number {
  return (db.tabellen.get(tabelle) ?? []).filter((z) => z.user_id === userId).length;
}

function refreshTokensVon(db: FakeDb, userId: number): number {
  return [...db.refreshTokens.values()].filter((z) => z.user_id === userId).length;
}

test('Paket 5 Konto löschen: ohne Auth → 401, falsches/fehlendes Passwort löscht nichts', async () => {
  const db = new FakeDb();
  await mitServer(db, async (basis) => {
    const a = await registrieren(basis, 'loeschen-a@example.de');
    const b = await registrieren(basis, 'loeschen-b@example.de');
    const aId = a.user.id as number;
    const bId = b.user.id as number;
    datenSaeen(db, aId, bId);

    const ohneAuth = await anfrage(basis, 'DELETE', '/api/konto', { passwort: PASSWORT });
    assert.equal(ohneAuth.status, 401);

    const falsch = await anfrage(basis, 'DELETE', '/api/konto', {
      passwort: 'voellig-falsch',
    }, a.token);
    assert.equal(falsch.status, 401);

    const fehlend = await anfrage(basis, 'DELETE', '/api/konto', {}, a.token);
    assert.equal(fehlend.status, 400);

    // Nichts wurde gelöscht, A kann sich weiter anmelden.
    assert.ok(db.users.has(aId));
    assert.equal(datenVon(db, 'tagebuch', aId), 1);
    assert.equal(datenVon(db, 'koerper', aId), 1);
    assert.ok(db.tokens.has(aId));
    assert.ok(refreshTokensVon(db, aId) >= 1);
    assert.ok([...db.syncTombstones.keys()].some((k) => k.startsWith(`${aId}|`)));
    const login = await anfrage(basis, 'POST', '/api/auth/login', {
      email: 'loeschen-a@example.de', passwort: PASSWORT,
    });
    assert.equal(login.status, 200);
    assert.ok(db.users.has(bId));
  });
});

test('Paket 5 Konto löschen: korrektes Passwort entfernt alle eigenen Daten, fremde bleiben', async () => {
  const db = new FakeDb();
  await mitServer(db, async (basis) => {
    const a = await registrieren(basis, 'weg-a@example.de');
    const b = await registrieren(basis, 'bleibt-b@example.de');
    const aId = a.user.id as number;
    const bId = b.user.id as number;
    datenSaeen(db, aId, bId);
    assert.ok(refreshTokensVon(db, aId) >= 1);

    const loeschen = await anfrage(basis, 'DELETE', '/api/konto', {
      passwort: PASSWORT,
    }, a.token);
    assert.equal(loeschen.status, 200);

    // Nutzerzeile, Datentabellen, Kindzeilen, Garmin-Tokens,
    // Refresh-Tokens und Tombstones von A sind weg …
    assert.ok(!db.users.has(aId));
    assert.equal(datenVon(db, 'tagebuch', aId), 0);
    assert.equal(datenVon(db, 'koerper', aId), 0);
    assert.equal(datenVon(db, 'trainings_sess', aId), 0);
    assert.equal(
      (db.tabellen.get('trainings_saetze') ?? []).filter((z) => z.sess_id === 10).length,
      0,
    );
    assert.ok(!db.tokens.has(aId));
    assert.equal(refreshTokensVon(db, aId), 0);
    assert.ok(![...db.syncTombstones.keys()].some((k) => k.startsWith(`${aId}|`)));

    // … die Daten von B sind vollständig unberührt.
    assert.ok(db.users.has(bId));
    assert.equal(datenVon(db, 'tagebuch', bId), 1);
    assert.equal(datenVon(db, 'koerper', bId), 1);
    assert.equal(
      (db.tabellen.get('trainings_saetze') ?? []).filter((z) => z.sess_id === 11).length,
      1,
    );
    assert.ok(db.tokens.has(bId));
    assert.ok(refreshTokensVon(db, bId) >= 1);
    assert.ok([...db.syncTombstones.keys()].some((k) => k.startsWith(`${bId}|`)));

    // Nach der Löschung: Login unmöglich, alte Tokens ungültig.
    const login = await anfrage(basis, 'POST', '/api/auth/login', {
      email: 'weg-a@example.de', passwort: PASSWORT,
    });
    assert.equal(login.status, 401);
    const me = await anfrage(basis, 'GET', '/api/auth/me', undefined, a.token);
    assert.equal(me.status, 401);
    const refresh = await anfrage(basis, 'POST', '/api/auth/refresh', {
      refreshToken: a.refreshToken,
    });
    assert.equal(refresh.status, 401);

    // B kann sich weiter anmelden.
    const loginB = await anfrage(basis, 'POST', '/api/auth/login', {
      email: 'bleibt-b@example.de', passwort: PASSWORT,
    });
    assert.equal(loginB.status, 200);
  });
});

test('Paket 5 Passwort ändern: aktuelles Passwort ist Pflicht, wenn eines gesetzt ist', async () => {
  const db = new FakeDb();
  await mitServer(db, async (basis) => {
    const login = await registrieren(basis, 'wechsel@example.de');
    const userId = login.user.id as number;

    // Fehlendes aktuelles Passwort → 401.
    const ohne = await anfrage(basis, 'POST', '/api/auth/passwort', {
      passwort: 'neues-sicheres-passwort',
    }, login.token);
    assert.equal(ohne.status, 401);

    // Falsches aktuelles Passwort → 401.
    const falsch = await anfrage(basis, 'POST', '/api/auth/passwort', {
      passwort: 'neues-sicheres-passwort',
      aktuellesPasswort: 'nicht-mein-passwort',
    }, login.token);
    assert.equal(falsch.status, 401);

    // Nichts hat sich geändert: altes Passwort gilt, Token-Version bleibt 0.
    assert.equal(db.users.get(userId)?.token_version, 0);
    const loginAlt = await anfrage(basis, 'POST', '/api/auth/login', {
      email: 'wechsel@example.de', passwort: PASSWORT,
    });
    assert.equal(loginAlt.status, 200);
    const loginNeu = await anfrage(basis, 'POST', '/api/auth/login', {
      email: 'wechsel@example.de', passwort: 'neues-sicheres-passwort',
    });
    assert.equal(loginNeu.status, 401);

    // Korrektes aktuelles Passwort → Wechsel klappt.
    const wechsel = await anfrage(basis, 'POST', '/api/auth/passwort', {
      passwort: 'neues-sicheres-passwort',
      aktuellesPasswort: PASSWORT,
    }, login.token);
    assert.equal(wechsel.status, 200);
    const loginDanach = await anfrage(basis, 'POST', '/api/auth/login', {
      email: 'wechsel@example.de', passwort: 'neues-sicheres-passwort',
    });
    assert.equal(loginDanach.status, 200);
  });
});
