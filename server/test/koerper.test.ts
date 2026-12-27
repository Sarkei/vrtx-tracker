import { test } from 'node:test';
import assert from 'node:assert/strict';
import { erstelleApp } from '../src/server.ts';
import type { Konfig } from '../src/config.ts';
import { FakeDb } from './fake-db.ts';

const konfig: Konfig = {
  port: 0,
  jwtSecret: 'koerper-secret',
  pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: 'x' },
  vision: { url: 'http://invalid', key: null, modell: 'm' },
  version: 'test',
  sha: 'test',
};

test('Koerper-Route akzeptieren 0 ml und weisen leere Updates ab', async () => {
  const db = new FakeDb();
  const app = erstelleApp(konfig, db);
  const server = app.listen(0);
  await new Promise<void>((resolve) => server.once('listening', resolve));
  const adresse = server.address();
  const port = typeof adresse === 'object' && adresse ? adresse.port : 0;
  const basis = `http://127.0.0.1:${port}`;
  try {
    const reg = await fetch(`${basis}/api/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'koerper@vrtx.test', passwort: 'super-geheim-9' }),
    });
    const { token } = (await reg.json()) as { token: string };
    const headers = { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` };

    const nullWasser = await fetch(`${basis}/api/koerper`, {
      method: 'POST',
      headers,
      body: JSON.stringify({ datum: '2026-12-25', wasserMl: 0 }),
    });
    assert.equal(nullWasser.status, 200);
    const insert = [...db.queries].reverse().find((query) => query.text.includes('INSERT INTO koerper'));
    assert.ok(insert);
    assert.equal(insert.params[3], 0);

    const leer = await fetch(`${basis}/api/koerper`, {
      method: 'POST',
      headers,
      body: JSON.stringify({ datum: '2026-12-25' }),
    });
    assert.equal(leer.status, 400);
  } finally {
    server.close();
  }
});
