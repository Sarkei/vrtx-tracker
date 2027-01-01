import { test } from 'node:test';
import assert from 'node:assert/strict';
import bcrypt from 'bcryptjs';
import { erstelleApp } from '../src/server.ts';
import type { Konfig } from '../src/config.ts';
import { DUMMY_PASSWORT_HASH, passwortVergleichen } from '../src/auth.ts';
import { FakeDb } from './fake-db.ts';

// Vision-Key ist null: Die Vision-Routen antworten mit 503, bevor ein
// Upstream-Aufruf nötig wäre — das Limit (Middleware davor) greift
// trotzdem und ist so ohne Mock-Vision prüfbar (Muster aus text-ai.test.ts).
const konfig: Konfig = {
  port: 0,
  jwtSecret: 'haertung-test-secret',
  pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: 'x' },
  vision: { url: 'http://invalid', key: null, modell: 'm' },
  version: 'test',
  sha: 'test',
};

const pngBase64 = Buffer.concat([
  Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
  Buffer.alloc(100),
]).toString('base64');

async function mitServer(
  fn: (basis: string) => Promise<void>,
): Promise<void> {
  const app = erstelleApp(konfig, new FakeDb());
  const server = app.listen(0);
  await new Promise<void>((resolve) => server.once('listening', resolve));
  const adresse = server.address();
  const port = typeof adresse === 'object' && adresse ? adresse.port : 0;
  try {
    await fn('http://127.0.0.1:' + port);
  } finally {
    server.close();
  }
}

async function post(
  basis: string,
  pfad: string,
  body: unknown,
  optionen: { token?: string; ip?: string } = {},
): Promise<{ status: number; daten: any }> {
  const response = await fetch(basis + pfad, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      ...(optionen.token ? { Authorization: 'Bearer ' + optionen.token } : {}),
      ...(optionen.ip ? { 'X-Forwarded-For': optionen.ip } : {}),
    },
    body: JSON.stringify(body),
  });
  return { status: response.status, daten: await response.json() };
}

async function registrieren(basis: string, email: string, ip?: string): Promise<string> {
  const reg = await post(basis, '/api/auth/register', {
    email, passwort: 'super-geheim-9',
  }, { ip });
  assert.equal(reg.status, 201);
  return reg.daten.token as string;
}

async function foto(basis: string, token: string, ip?: string): Promise<number> {
  const antwort = await post(basis, '/api/ernaehrung/foto', {
    bildBase64: pngBase64, mimeType: 'image/png',
  }, { token, ip });
  return antwort.status;
}

test('F12: Vision-IP-Limit greift nach 10/min, andere Routen bleiben unberührt', async () => {
  await mitServer(async (basis) => {
    const token = await registrieren(basis, 'vision-ip@vrtx.test');
    const statuses: number[] = [];
    for (let i = 0; i < 10; i += 1) statuses.push(await foto(basis, token));
    assert.deepEqual(statuses, Array(10).fill(503));
    // 11. Aufruf in derselben Minute: Limit (429 statt 503).
    assert.equal(await foto(basis, token), 429);
    // Das gemeinsame Vision-Budget gilt auch für die KFA-Route.
    const kfa = await post(basis, '/api/vision/kfa', {
      bildBase64: pngBase64, mimeType: 'image/png',
    }, { token });
    assert.equal(kfa.status, 429);
    // Andere Routen sind vom Vision-Limit unberührt.
    const andere = await fetch(basis + '/api/ernaehrung/lebensmittel', {
      headers: { Authorization: 'Bearer ' + token },
    });
    assert.equal(andere.status, 200);
  });
});

test('F12: Vision-Nutzer-Limit greift auch von einer anderen IP, fremder Nutzer unberührt', async () => {
  await mitServer(async (basis) => {
    const tokenA = await registrieren(basis, 'vision-user-a@vrtx.test', '10.0.0.1');
    for (let i = 0; i < 10; i += 1) {
      assert.equal(await foto(basis, tokenA, '10.0.0.1'), 503);
    }
    // Neue IP, gleicher Nutzer: IP-Zähler frisch, Nutzer-Zähler voll → 429.
    assert.equal(await foto(basis, tokenA, '10.0.0.2'), 429);
    // Anderer Nutzer von dieser IP: eigener Nutzer-Zähler → kein 429.
    const tokenB = await registrieren(basis, 'vision-user-b@vrtx.test', '10.0.0.2');
    assert.equal(await foto(basis, tokenB, '10.0.0.2'), 503);
  });
});

test('F13: Login antwortet bei unbekannter E-Mail und falschem Passwort identisch', async () => {
  await mitServer(async (basis) => {
    await registrieren(basis, 'login@vrtx.test');
    const unbekannt = await post(basis, '/api/auth/login', {
      email: 'gibt-es-nicht@vrtx.test', passwort: 'super-geheim-9',
    });
    const falsch = await post(basis, '/api/auth/login', {
      email: 'login@vrtx.test', passwort: 'falsches-passwort',
    });
    assert.equal(unbekannt.status, 401);
    assert.equal(falsch.status, 401);
    assert.deepEqual(unbekannt.daten, falsch.daten);
    // Der echte Login funktioniert weiterhin.
    const ok = await post(basis, '/api/auth/login', {
      email: 'login@vrtx.test', passwort: 'super-geheim-9',
    });
    assert.equal(ok.status, 200);
    assert.ok(ok.daten.token);
  });
});

test('F13: Dummy-Hash ist ein gültiger bcrypt-Hash (Kosten 10) und der Vergleich läuft ohne Hash', async () => {
  assert.equal(DUMMY_PASSWORT_HASH.length, 60);
  assert.match(DUMMY_PASSWORT_HASH, /^\$2[aby]\$10\$/);
  // Kein Passwort „passt“ zum Dummy-Hash, der Vergleich findet aber statt
  // (würde er übersprungen, käme das Ergebnis ohne bcrypt-Kosten zurück —
  // strukturell gesichert, weil passwortVergleichen immer compare aufruft).
  assert.equal(await bcrypt.compare('irgendein-passwort', DUMMY_PASSWORT_HASH), false);
  assert.equal(await passwortVergleichen('irgendein-passwort', null), false);
  assert.equal(await passwortVergleichen('irgendein-passwort', undefined), false);
  const echterHash = await bcrypt.hash('super-geheim-9', 10);
  assert.equal(await passwortVergleichen('super-geheim-9', echterHash), true);
  assert.equal(await passwortVergleichen('falsches-passwort', echterHash), false);
});
