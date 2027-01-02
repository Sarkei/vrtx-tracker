import { test } from 'node:test';
import assert from 'node:assert/strict';
import { erstelleApp } from '../src/server.ts';
import type { Konfig } from '../src/config.ts';
import type { GarminDienste, LoginErgebnis, LoginTag, TokenSpeicher } from '../src/garmin.js';
import { entschluesseln } from '../src/krypto.ts';
import { FakeDb, type FakeZeile } from './fake-db.ts';

class GarminSyncFakeDb extends FakeDb {
  override async query(
    text: string,
    params: unknown[] = [],
  ): Promise<{ rows: FakeZeile[]; rowCount: number }> {
    const sql = text.trim().replace(/\s+/g, ' ');
    if (sql === `SELECT count(*)::int AS n, to_char(min(datum), 'YYYY-MM-DD') AS von FROM garmin_tage WHERE user_id = $1`) {
      this.queries.push({ text, params });
      const daten = this.garminTage
        .map((row) => String(row.datum ?? '').slice(0, 10))
        .sort();
      return {
        rows: [{ n: this.garminTage.length, von: daten[0] ?? null }],
        rowCount: 1,
      };
    }
    return super.query(text, params);
  }
}

const konfig: Konfig = {
  port: 0,
  jwtSecret: 'auth-flow-test-secret',
  pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: 'x' },
  vision: { url: 'http://invalid', key: null, modell: 'm' },
  version: 'test',
  sha: 'test',
};

const flowId = '123e4636-8f4c-4b6d-9f3f-2f52f6f35f11';

function garminFake(override: Partial<GarminDienste> = {}): GarminDienste {
  const basis: GarminDienste = {
    anmelden: async (email: string, _passwort: string): Promise<LoginErgebnis> => ({
      status: 'ok',
      email,
      tokens: JSON.stringify({ access_token: 'garmin-token', expires_at: 100 }),
    }),
    bestaetigeMfa: async (_flow: string, _code: string): Promise<LoginErgebnis> => ({
      status: 'fehler',
      meldung: 'Unerwarteter MFA-Aufruf',
    }),
    profilVorschau: async () => ({ vorschlag: {}, berichte: [] }),
    tokensGueltig: async () => true,
    tagVoll: async (_tokens: string, datum: string): Promise<LoginTag> => ({ date: datum }),
    historieVoll: async (_tokens: string, _tage: number) => [],
    aktivitaeten: async () => ({ aktivitaeten: [], berichte: [] }),
    aktivitaetDetails: async () => ({ details: null, bericht: { endpunkt: 'Details', ok: true } }),
  };
  return { ...basis, ...override };
}

async function mitServer<T>(
  db: FakeDb,
  garmin: GarminDienste,
  fn: (basis: string) => Promise<T>,
): Promise<T> {
  const app = erstelleApp(konfig, db, garmin);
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

const gueltigesProfil = {
  displayName: 'Tim',
  ziel: 'muskeln',
  trainingLevel: 'mittel',
  trainingDays: 4,
  gewichtKg: 82.5,
  groesseCm: 184,
  alter: 24,
  geschlecht: 'mann',
  kalorienZiel: 2800,
  kalorienOffset: 250,
};

test('Garmin-App-Login legt ein Konto an und meldet dasselbe Konto beim nächsten Mal an', async () => {
  const db = new FakeDb();
  await mitServer(db, garminFake(), async (basis) => {
    const erste = await anfrage(basis, 'POST', '/api/auth/garmin', {
      email: 'Garmin@Example.de', passwort: 'nicht-protokollieren',
    });
    assert.equal(erste.status, 201);
    assert.equal(erste.daten.user.email, 'garmin@example.de');
    assert.equal(erste.daten.user.authProvider, 'garmin');
    assert.equal(erste.daten.user.hatPasswort, false);
    assert.equal(erste.daten.user.garminVerbunden, true);
    assert.ok(erste.daten.token.length > 20);

    const zweite = await anfrage(basis, 'POST', '/api/auth/garmin', {
      email: 'garmin@example.de', passwort: 'nicht-protokollieren',
    });
    assert.equal(zweite.status, 200);
    assert.equal(zweite.daten.user.id, erste.daten.user.id);
    assert.equal(db.users.size, 1);
    assert.equal(db.tokens.size, 1);
  });
});

test('Gleiche E-Mail übernimmt kein Passwortkonto; Link erfordert eine Sitzung', async () => {
  const db = new FakeDb();
  await mitServer(db, garminFake(), async (basis) => {
    const registriert = await anfrage(basis, 'POST', '/api/auth/register', {
      email: 'konto@example.de', passwort: 'sicheres-passwort',
    });
    assert.equal(registriert.status, 201);

    const konflikt = await anfrage(basis, 'POST', '/api/auth/garmin', {
      email: 'konto@example.de', passwort: 'garmin-passwort',
    });
    assert.equal(konflikt.status, 409);
    assert.equal(konflikt.daten.code, 'konto_verknuepfen');
    assert.equal(db.tokens.size, 0);

    const login = await anfrage(basis, 'POST', '/api/auth/login', {
      email: 'konto@example.de', passwort: 'sicheres-passwort',
    });
    const verknuepft = await anfrage(basis, 'POST', '/api/garmin/login', {
      email: 'konto@example.de', passwort: 'garmin-passwort',
    }, login.daten.token);
    assert.equal(verknuepft.status, 200);
    assert.equal(verknuepft.daten.user.garminEmail, 'konto@example.de');
    assert.equal(verknuepft.daten.user.authProvider, 'garmin+password');
    assert.equal(db.users.size, 1);
    assert.equal(db.tokens.size, 1);
  });
});

test('Garmin-MFA verwendet Flow-ID und Code und liefert danach ein VRTX-JWT', async () => {
  const db = new FakeDb();
  let gepruefterCode = '';
  const garmin = garminFake({
    anmelden: async () => ({
      status: 'mfa', flowId, hinweis: 'Code per E-Mail', mfaMethode: 'email',
    }),
    bestaetigeMfa: async (flow: string, code: string): Promise<LoginErgebnis> => {
      assert.equal(flow, flowId);
      gepruefterCode = code;
      return {
        status: 'ok', email: 'mfa@example.de',
        tokens: JSON.stringify({ access_token: 'mfa-token' }),
      };
    },
  });
  await mitServer(db, garmin, async (basis) => {
    const start = await anfrage(basis, 'POST', '/api/auth/garmin', {
      email: 'mfa@example.de', passwort: 'garmin-passwort',
    });
    assert.equal(start.status, 200);
    assert.equal(start.daten.status, 'mfa');
    assert.equal(start.daten.flowId, flowId);
    assert.equal(start.daten.hinweis, 'Code per E-Mail');
    assert.equal(start.daten.mfaMethode, 'email');
    assert.equal(start.daten.token, undefined);

    const ende = await anfrage(basis, 'POST', '/api/auth/garmin/mfa', {
      flowId, code: '123456',
    });
    assert.equal(ende.status, 201);
    assert.equal(gepruefterCode, '123456');
    assert.equal(ende.daten.user.email, 'mfa@example.de');
    assert.ok(ende.daten.token);
  });
});

test('Profil und Passwort-Wiederherstellung funktionieren für ein Garmin-Konto', async () => {
  const db = new FakeDb();
  await mitServer(db, garminFake(), async (basis) => {
    const login = await anfrage(basis, 'POST', '/api/auth/garmin', {
      email: 'profil@example.de', passwort: 'garmin-passwort',
    });
    const token = login.daten.token as string;

    const ungueltig = await anfrage(basis, 'PUT', '/api/profile', {
      ...gueltigesProfil, displayName: '',
    }, token);
    assert.equal(ungueltig.status, 400);

    const profil = await anfrage(basis, 'PUT', '/api/profile', gueltigesProfil, token);
    assert.equal(profil.status, 200);
    assert.equal(profil.daten.user.displayName, 'Tim');
    assert.equal(profil.daten.user.onboardingCompleted, true);
    assert.equal(profil.daten.user.profile.trainingDays, 4);

    const me = await anfrage(basis, 'GET', '/api/auth/me', undefined, token);
    assert.equal(me.status, 200);
    assert.equal(me.daten.user.profile.kalorienZiel, 2800);
    assert.equal(me.daten.user.profile.kalorienOffset, 250);

    const offsetUngueltig = await anfrage(basis, 'PUT', '/api/profile', {
      ...gueltigesProfil, kalorienOffset: 501,
    }, token);
    assert.equal(offsetUngueltig.status, 400);

    const kurz = await anfrage(basis, 'POST', '/api/auth/passwort', {
      passwort: 'kurz',
    }, token);
    assert.equal(kurz.status, 400);
    const passwort = await anfrage(basis, 'POST', '/api/auth/passwort', {
      passwort: 'neues-sicheres-passwort',
    }, token);
    assert.equal(passwort.status, 200);
    assert.equal(passwort.daten.user.hatPasswort, true);

    const passwordLogin = await anfrage(basis, 'POST', '/api/auth/login', {
      email: 'profil@example.de', passwort: 'neues-sicheres-passwort',
    });
    assert.equal(passwordLogin.status, 200);
  });
});

test('Garmin-Sync persistiert erneuerte Tokens und legitime Nullwerte', async () => {
  const db = new GarminSyncFakeDb();
  const erneuert = JSON.stringify({
    access_token: 'erneuert',
    expires_at: 200,
    refresh_token_expires_at: 999999,
  });
  const garmin = garminFake({
    tokensGueltig: async (_tokens: string, speichern?: TokenSpeicher) => {
      await speichern?.(erneuert);
      return true;
    },
    historieVoll: async (_tokens: string, _tage: number, speichern?: TokenSpeicher) => {
      await speichern?.(erneuert);
      return [{ date: '2026-12-25', steps: 0, activeCalories: 0, sleepSecs: 0 }];
    },
  });
  await mitServer(db, garmin, async (basis) => {
    const login = await anfrage(basis, 'POST', '/api/auth/garmin', {
      email: 'refresh@example.de', passwort: 'garmin-passwort',
    });
    const sync = await anfrage(basis, 'POST', '/api/garmin/sync', { tage: 1 }, login.daten.token);
    assert.equal(sync.status, 200);
    const verschluesselt = db.tokens.get(login.daten.user.id);
    assert.ok(verschluesselt);
    const klartext = entschluesseln(verschluesselt, konfig.jwtSecret);
    assert.deepEqual(JSON.parse(klartext), JSON.parse(erneuert));

    const tagInsert = db.queries.find((query) => query.text.trim().startsWith('INSERT INTO garmin_tage'));
    assert.ok(tagInsert);
    assert.equal(tagInsert.params[3], 0);
    assert.equal(tagInsert.params[6], 0);
  });
});


test('Garmin-Sync überspringt nur frische Historie ab vorgestern und holt gestern immer', async () => {
  const db = new GarminSyncFakeDb();
  const datum = (offsetTage: number): string => new Date(Date.now() + offsetTage * 86_400_000)
    .toLocaleDateString('sv-SE', { timeZone: 'Europe/Berlin' });
  const heute = datum(0);
  const gestern = datum(-1);
  const vorgestern = datum(-2);
  db.garminTage.push({ datum: gestern, aktualisiert: new Date().toISOString() });
  db.garminTage.push({ datum: vorgestern, aktualisiert: new Date().toISOString() });
  let angefragt: ReadonlySet<string> | undefined;
  const garmin = garminFake({
    historieVoll: async (
      _tokens: string,
      _tage: number,
      _speichern?: TokenSpeicher,
      nurDatums?: ReadonlySet<string>,
    ): Promise<LoginTag[]> => {
      angefragt = nurDatums;
      return [];
    },
  });

  await mitServer(db, garmin, async (basis) => {
    const login = await anfrage(basis, 'POST', '/api/auth/garmin', {
      email: 'skip@example.de', passwort: 'garmin-passwort',
    });
    const sync = await anfrage(basis, 'POST', '/api/garmin/sync', { tage: 3 }, login.daten.token);
    assert.equal(sync.status, 200);
    assert.equal(sync.daten.ok, true);
    assert.equal(sync.daten.tage, 0);
    assert.equal(sync.daten.uebersprungen, 1);
    assert.equal(sync.daten.bestand, 2);
    assert.ok(angefragt);
    assert.equal(angefragt.has(heute), true);
    assert.equal(angefragt.has(gestern), true);
    assert.equal(angefragt.has(vorgestern), false);
  });
});

test('Garmin-Sync zählt den Bestand fensterlos und meldet den ältesten Tag', async () => {
  const db = new GarminSyncFakeDb();
  const datum = (offsetTage: number): string => new Date(Date.now() + offsetTage * 86_400_000)
    .toLocaleDateString('sv-SE', { timeZone: 'Europe/Berlin' });
  const heute = datum(0);
  const aeltester = datum(-400);
  db.garminTage.push({ datum: heute, aktualisiert: new Date().toISOString() });
  db.garminTage.push({ datum: aeltester, aktualisiert: new Date().toISOString() });

  await mitServer(db, garminFake(), async (basis) => {
    const login = await anfrage(basis, 'POST', '/api/auth/garmin', {
      email: 'bestand@example.de', passwort: 'garmin-passwort',
    });
    const sync = await anfrage(basis, 'POST', '/api/garmin/sync', { tage: 1 }, login.daten.token);
    assert.equal(sync.status, 200);
    assert.equal(sync.daten.bestand, 2);
    assert.equal(sync.daten.bestandVon, aeltester);
  });
});

test('Garmin-Sync meldet Endpunkt-Teilausfälle und speichert erfolgreiche Tageswerte', async () => {
  const db = new GarminSyncFakeDb();
  const heute = new Date().toLocaleDateString('sv-SE', { timeZone: 'Europe/Berlin' });
  const garmin = garminFake({
    historieVoll: async (): Promise<LoginTag[]> => [{
      date: heute,
      steps: 1234,
      berichte: [{ endpunkt: 'Schlaf', ok: false, fehler: 'Timeout', datum: heute }],
    }],
  });

  await mitServer(db, garmin, async (basis) => {
    const login = await anfrage(basis, 'POST', '/api/auth/garmin', {
      email: 'teil@example.de', passwort: 'garmin-passwort',
    });
    const sync = await anfrage(basis, 'POST', '/api/garmin/sync', { tage: 1 }, login.daten.token);
    assert.equal(sync.status, 200);
    assert.equal(sync.daten.ok, false);
    assert.equal(sync.daten.fehler, 1);
    assert.equal(sync.daten.berichte[0].endpunkt, 'Schlaf');
    assert.equal(sync.daten.berichte[0].ok, false);

    const tagInsert = db.queries.find((query) => query.text.trim().startsWith('INSERT INTO garmin_tage'));
    assert.ok(tagInsert);
    assert.equal(tagInsert.params[3], 1234);
    const statusInsert = db.queries.find((query) => query.text.trim().startsWith('INSERT INTO garmin_sync_status'));
    assert.ok(statusInsert);
    assert.equal(statusInsert.params[1], false);
    assert.match(String(statusInsert.params[3]), /Vorhandene Werte blieben erhalten/);
  });
});


test('Profilvorschau ist authentifiziert und liefert partielle Garmin-Werte', async () => {
  const db = new FakeDb();
  const garmin = garminFake({
    profilVorschau: async () => ({
      vorschlag: { displayName: 'Tim', gewichtKg: 82.5, gewichtDatum: '2026-12-26' },
      berichte: [{ endpunkt: 'Garmin-Wiegedaten', ok: true }],
    }),
  });
  await mitServer(db, garmin, async (basis) => {
    const ohneToken = await anfrage(basis, 'GET', '/api/garmin/profil-vorschau');
    assert.equal(ohneToken.status, 401);

    const login = await anfrage(basis, 'POST', '/api/auth/garmin', {
      email: 'vorschau@example.de', passwort: 'garmin-passwort',
    });
    const antwort = await anfrage(
      basis, 'GET', '/api/garmin/profil-vorschau', undefined, login.daten.token,
    );
    assert.equal(antwort.status, 200);
    assert.equal(antwort.daten.vorschlag.displayName, 'Tim');
    assert.equal(antwort.daten.vorschlag.gewichtKg, 82.5);
    assert.equal(antwort.daten.vorschlag.gewichtDatum, '2026-12-26');
  });
});

test('Profilvorschau meldet fehlende Verbindung und abgelaufene Sitzung', async () => {
  const db = new FakeDb();
  await mitServer(db, garminFake(), async (basis) => {
    const registriert = await anfrage(basis, 'POST', '/api/auth/register', {
      email: 'ohne-garmin@example.de', passwort: 'sicheres-passwort',
    });
    const ohneVerbindung = await anfrage(
      basis, 'GET', '/api/garmin/profil-vorschau', undefined, registriert.daten.token,
    );
    assert.equal(ohneVerbindung.status, 409);
  });

  const abgelaufenDb = new FakeDb();
  const abgelaufen = garminFake({ tokensGueltig: async () => false });
  await mitServer(abgelaufenDb, abgelaufen, async (basis) => {
    const login = await anfrage(basis, 'POST', '/api/auth/garmin', {
      email: 'abgelaufen@example.de', passwort: 'garmin-passwort',
    });
    const antwort = await anfrage(
      basis, 'GET', '/api/garmin/profil-vorschau', undefined, login.daten.token,
    );
    assert.equal(antwort.status, 401);
  });
});
