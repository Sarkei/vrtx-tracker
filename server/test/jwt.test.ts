import { test } from 'node:test';
import assert from 'node:assert/strict';
import { jwtSign, jwtVerify } from '../src/jwt.ts';
import { requireEnv } from '../src/config.ts';

const SECRET = 'test-secret-vrtx';

test('JWT: Signatur Roundtrip', () => {
  const token = jwtSign(42, SECRET);
  const payload = jwtVerify(token, SECRET);
  assert.ok(payload);
  assert.equal(payload?.sub, 42);
});

test('JWT: manipulierter Payload wird abgelehnt', () => {
  const token = jwtSign(42, SECRET);
  const teile = token.split('.');
  const gefaelscht = `${teile[0]}.${Buffer.from(
    JSON.stringify({ sub: 43, exp: 9999999999 }),
  ).toString('base64url')}.${teile[2]}`;
  assert.equal(jwtVerify(gefaelscht, SECRET), null);
});

test('JWT: falsches Geheimnis wird abgelehnt', () => {
  const token = jwtSign(42, SECRET);
  assert.equal(jwtVerify(token, 'falsch'), null);
});

test('JWT: abgelaufener Token wird abgelehnt', () => {
  const token = jwtSign(42, SECRET, -10);
  assert.equal(jwtVerify(token, SECRET), null);
});

test('JWT: kaputter Token wird abgelehnt', () => {
  assert.equal(jwtVerify('nur.text', SECRET), null);
  assert.equal(jwtVerify('a.b.c.d', SECRET), null);
  assert.equal(jwtVerify('a.b.!!!', SECRET), null);
});

test('requireEnv: fehlende Variable wirft hart', () => {
  delete process.env.TEST_X_FEHLT;
  assert.throws(() => requireEnv('TEST_X_FEHLT'), /TEST_X_FEHLT/);
  process.env.TEST_X_FEHLT = ' da ';
  assert.equal(requireEnv('TEST_X_FEHLT'), 'da');
  delete process.env.TEST_X_FEHLT;
});
