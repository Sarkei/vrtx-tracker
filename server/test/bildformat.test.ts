import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Buffer } from 'node:buffer';
import {
  analysiereFoto,
  bildDataUri,
  pruefeBildBase64,
} from '../src/vision.ts';
import type { Konfig } from '../src/config.ts';

const jpeg = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), Buffer.alloc(140)]).toString('base64');
const png = Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), Buffer.alloc(140)]).toString('base64');
const webp = Buffer.concat([Buffer.from('RIFF'), Buffer.alloc(4), Buffer.from('WEBP'), Buffer.alloc(140)]).toString('base64');

function konfig(timeoutMs = 1000): Konfig {
  return {
    port: 0,
    jwtSecret: 'test',
    pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: 'x' },
    vision: { url: 'http://vision.invalid', key: 'test', modell: 'm', timeoutMs },
    version: 'test',
    sha: 'test',
  };
}

test('Bildformate werden aus den Bytes statt aus dem Dateinamen erkannt', () => {
  assert.equal(pruefeBildBase64(jpeg, 'image/jpeg'), 'image/jpeg');
  assert.equal(pruefeBildBase64(png, 'image/png'), 'image/png');
  assert.equal(pruefeBildBase64(webp, 'image/webp'), 'image/webp');
  assert.equal(bildDataUri('YWJj', 'image/png'), 'data:image/png;base64,YWJj');
});

test('Ungültige Base64-Daten, unbekannte Formate und MIME-Konflikte werden abgelehnt', () => {
  assert.throws(() => pruefeBildBase64('***'), /nicht gelesen/);
  assert.throws(() => pruefeBildBase64(Buffer.alloc(140).toString('base64')), /nicht unterstützt/);
  assert.throws(() => pruefeBildBase64(png, 'image/jpeg'), /entspricht nicht/);
});

test('Vision-Anfrage verwendet den tatsächlichen MIME-Type', async (t) => {
  let anfrageBody = '';
  t.mock.method(globalThis, 'fetch', async (_input: any, init: any) => {
    anfrageBody = String(init.body);
    return new Response(JSON.stringify({
      choices: [{ message: { content: '{"gerichte":[{"name":"Haferbrei","kcal":190}]}' } }],
    }), { status: 200, headers: { 'Content-Type': 'application/json' } });
  });
  const ergebnis = await analysiereFoto(png, konfig(), null, 'image/png');
  assert.equal(ergebnis.gerichte[0]?.name, 'Haferbrei');
  assert.match(anfrageBody, /data:image\/png;base64,/);
  assert.doesNotMatch(anfrageBody, /data:image\/jpeg;base64,/);
});

test('Vision-Timeout wird als verständlicher Fehler gemeldet', async (t) => {
  t.mock.method(globalThis, 'fetch', (_input: any, init: any) => new Promise((_resolve, reject) => {
    init.signal.addEventListener('abort', () => reject(new Error('aborted')));
  }));
  await assert.rejects(
    analysiereFoto(jpeg, konfig(5), null, 'image/jpeg'),
    /nicht rechtzeitig geantwortet/,
  );
});
