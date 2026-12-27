import { test } from 'node:test';
import assert from 'node:assert/strict';
import { GarminClient } from 'garminconnect-js';
import {
  anmelden,
  bestaetigeMfa,
  MFA_GUELTIG_MS,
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

test('MFA-Flow ist an Flow-ID gebunden und nach Erfolg nicht wiederverwendbar', async (t) => {
  const prototype = GarminClient.prototype as any;
  t.mock.method(prototype, 'login', async () => ({
    state: 'mfa_required',
    mfaState: { flow: 'garmin-state' },
  }));
  t.mock.method(prototype, 'resumeLogin', async (state: unknown, code: string) => {
    assert.deepEqual(state, { flow: 'garmin-state' });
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
