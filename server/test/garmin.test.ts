import { test } from 'node:test';
import assert from 'node:assert/strict';
import { GarminClient } from 'garminconnect-js';
import {
  anmelden,
  bestaetigeMfa,
  MFA_GUELTIG_MS,
  mfaMethodeUndHinweis,
  profilVorschau,
  profilGroesse,
  profilGeburtsdatum,
  zahl,
} from '../src/garmin.ts';

test('Garmin-Normalisierung erhält legitime Nullwerte', () => {
  assert.equal(zahl(0), 0);
  assert.equal(zahl('0'), 0);
  assert.equal(zahl(12.5), 12.5);
  assert.equal(zahl(-1), undefined);
  assert.equal(zahl(''), undefined);
  assert.equal(zahl(null), undefined);
});

test('MFA-Hinweis folgt der von Garmin gemeldeten Methode', () => {
  const email = mfaMethodeUndHinweis({ mfaMethod: 'email' });
  assert.equal(email.methode, 'email');
  assert.match(email.hinweis, /per E-Mail/);
  assert.match(email.hinweis, /Postfach/);

  const sms = mfaMethodeUndHinweis({ mfaMethod: 'SMS' });
  assert.equal(sms.methode, 'sms');
  assert.match(sms.hinweis, /per SMS/);

  const authenticator = mfaMethodeUndHinweis({ mfaMethod: 'authenticator' });
  assert.equal(authenticator.methode, 'authenticator');
  assert.match(authenticator.hinweis, /Authenticator-App/);

  for (const state of [undefined, null, {}, { mfaMethod: 42 }, { mfaMethod: 'unbekannt' }]) {
    const unbekannt = mfaMethodeUndHinweis(state);
    assert.equal(unbekannt.methode, 'unbekannt');
    assert.doesNotMatch(unbekannt.hinweis, /E-Mail|SMS|Authenticator-App/);
  }
});

test('MFA-Flow ist an Flow-ID gebunden und nach Erfolg nicht wiederverwendbar', async (t) => {
  const prototype = GarminClient.prototype as any;
  t.mock.method(prototype, 'login', async () => ({
    state: 'mfa_required',
    mfaState: { flow: 'garmin-state', mfaMethod: 'email' },
  }));
  t.mock.method(prototype, 'resumeLogin', async (state: unknown, code: string) => {
    assert.deepEqual(state, { flow: 'garmin-state', mfaMethod: 'email' });
    assert.equal(code, '123456');
  });
  t.mock.method(prototype, 'getTokens', () => ({
    access_token: 'token',
    expires_at: 100,
    refresh_token_expires_at: 200,
  }));

  const start = await anmelden('mfa@example.de', 'geheim');
  assert.equal(start.status, 'mfa');
  if (start.status !== 'mfa') return;
  assert.match(start.flowId, /^[0-9a-f-]{36}$/);
  assert.equal(start.mfaMethode, 'email');
  assert.match(start.hinweis, /per E-Mail/);

  const ende = await bestaetigeMfa(start.flowId, '123456');
  assert.equal(ende.status, 'ok');
  if (ende.status === 'ok') {
    assert.equal(ende.email, 'mfa@example.de');
    assert.deepEqual(JSON.parse(ende.tokens), {
      access_token: 'token',
      expires_at: 100,
      refresh_token_expires_at: 200,
    });
  }

  const wiederholt = await bestaetigeMfa(start.flowId, '123456');
  assert.equal(wiederholt.status, 'fehler');
  if (wiederholt.status === 'fehler') {
    assert.match(wiederholt.meldung, /abgelaufen/);
  }
});

test('MFA-Flow verfällt nach zehn Minuten ohne resumeLogin', async (t) => {
  let jetzt = 1_000_000;
  t.mock.method(Date, 'now', () => jetzt);
  const prototype = GarminClient.prototype as any;
  t.mock.method(prototype, 'login', async () => ({
    state: 'mfa_required',
    mfaState: { flow: 'ablauf-state' },
  }));
  t.mock.method(prototype, 'resumeLogin', async () => {
    throw new Error('resumeLogin darf nach Ablauf nicht aufgerufen werden');
  });

  const start = await anmelden('ablauf@example.de', 'geheim');
  assert.equal(start.status, 'mfa');
  if (start.status !== 'mfa') return;
  jetzt += MFA_GUELTIG_MS + 1;
  const ende = await bestaetigeMfa(start.flowId, '123456');
  assert.equal(ende.status, 'fehler');
  if (ende.status === 'fehler') {
    assert.match(ende.meldung, /abgelaufen/);
  }
});


test('Profilvorschau übernimmt Namen und spätestes plausibles Gewicht in kg', async (t) => {
  const prototype = GarminClient.prototype as any;
  const pfade: string[] = [];
  t.mock.method(prototype, 'connectapi', async (pfad: string) => {
    pfade.push(pfad);
    if (pfad === '/userprofile-service/socialProfile') {
      return {
        fullName: 'Tim Nagraszus', displayName: 'timn', userName: 'tim',
        profileId: 42,
      };
    }
    return {
      dailyWeightSummaries: [
        {
          summaryDate: '2026-12-20',
          latestWeight: {
            calendarDate: '2026-12-20', weight: 81000,
            timestampGMT: '2026-12-20T08:00:00.000Z',
          },
        },
        {
          summaryDate: '2026-12-23',
          latestWeight: {
            calendarDate: '2026-12-23', weight: 500000,
            timestampGMT: '2026-12-23T08:00:00.000Z',
          },
        },
        {
          summaryDate: '2026-12-22',
          allWeightMetrics: [
            {
              calendarDate: '2026-12-22', weight: 82000,
              timestampGMT: '2026-12-22T07:00:00.000Z',
            },
            {
              calendarDate: '2026-12-22', weight: 82550,
              timestampGMT: '2026-12-22T09:00:00.000Z',
            },
          ],
        },
      ],
    };
  });

  const ergebnis = await profilVorschau(
    JSON.stringify({ access_token: 'token', expires_at: 100 }),
    undefined,
    '2026-12-27',
  );
  assert.deepEqual(ergebnis.vorschlag, {
    displayName: 'Tim Nagraszus', gewichtKg: 82.6, gewichtDatum: '2026-12-22',
  });
  assert.ok(ergebnis.berichte.every((bericht) => bericht.ok));
  assert.ok(pfade.some((pfad) =>
    /^\/weight-service\/weight\/range\/\d{4}-\d{2}-\d{2}\/2026-12-27$/.test(pfad)));
});

test('Profilvorschau nutzt Fallback-Namen und ignoriert Durchschnittsgewicht', async (t) => {
  const prototype = GarminClient.prototype as any;
  t.mock.method(prototype, 'connectapi', async (pfad: string) => {
    if (pfad === '/userprofile-service/socialProfile') {
      return { fullName: ' ', displayName: 'Tim', userName: 'tim', profileId: 42 };
    }
    return {
      totalAverage: { weight: 99000 },
      dailyWeightSummaries: [{ summaryDate: '2026-12-21', latestWeight: null }],
    };
  });
  const ergebnis = await profilVorschau(
    JSON.stringify({ access_token: 'token', expires_at: 100 }),
    undefined,
    '2026-12-27',
  );
  assert.deepEqual(ergebnis.vorschlag, { displayName: 'Tim' });
});

test('Profilvorschau meldet Teilausfälle getrennt ohne Ausnahme', async (t) => {
  const prototype = GarminClient.prototype as any;
  t.mock.method(prototype, 'connectapi', async (pfad: string) => {
    if (pfad === '/userprofile-service/socialProfile') {
      throw new Error('Profil derzeit nicht verfügbar');
    }
    return {
      dailyWeightSummaries: [{
        summaryDate: '2026-12-21',
        latestWeight: { calendarDate: '2026-12-21', weight: 80000 },
      }],
    };
  });
  const ohneProfil = await profilVorschau(
    JSON.stringify({ access_token: 'token', expires_at: 100 }),
    undefined,
    '2026-12-27',
  );
  assert.deepEqual(ohneProfil.vorschlag, {
    gewichtKg: 80, gewichtDatum: '2026-12-21',
  });
  assert.equal(ohneProfil.berichte[0]?.ok, false);
  assert.equal(ohneProfil.berichte[1]?.ok, true);

  t.mock.method(prototype, 'connectapi', async (pfad: string) => {
    if (pfad === '/userprofile-service/socialProfile') {
      return { fullName: 'Tim', displayName: 'tim', userName: 'tim', profileId: 42 };
    }
    throw new Error('Wiegedaten derzeit nicht verfügbar');
  });
  const ohneGewicht = await profilVorschau(
    JSON.stringify({ access_token: 'token', expires_at: 100 }),
    undefined,
    '2026-12-27',
  );
  assert.deepEqual(ohneGewicht.vorschlag, { displayName: 'Tim' });
  assert.equal(ohneGewicht.berichte[0]?.ok, true);
  assert.equal(ohneGewicht.berichte[1]?.ok, false);
});


test('Körpergröße: plausible Zentimeter- und Meterwerte, keine Geratenwerte', () => {
  assert.equal(profilGroesse({ height: 182 }), 182);
  assert.equal(profilGroesse({ height: 1.82 }), 182);
  assert.equal(profilGroesse({ userProfile: { height: 175 } }), 175);
  assert.equal(profilGroesse({ height: 55 }), undefined);
  assert.equal(profilGroesse({ height: 12 }), undefined);
  assert.equal(profilGroesse({}), undefined);
  assert.equal(profilGroesse(null), undefined);
});

test('Geburtsdatum: nur volles Datum mit plausiblem Alter', () => {
  assert.equal(profilGeburtsdatum({ birthDate: '1998-04-12' }, '2026-12-27'), '1998-04-12');
  assert.equal(profilGeburtsdatum({ userProfile: { birthdate: '1980-01-31' } }, '2026-12-27'), '1980-01-31');
  assert.equal(profilGeburtsdatum({ birthDate: '2019-01-01' }, '2026-12-27'), undefined);
  assert.equal(profilGeburtsdatum({ birthDate: '1910-01-01' }, '2026-12-27'), undefined);
  assert.equal(profilGeburtsdatum({ birthDate: 'April 1998' }, '2026-12-27'), undefined);
  assert.equal(profilGeburtsdatum({}, '2026-12-27'), undefined);
});
