/**
 * Vision-Fehlerpfade mit gestubbtem fetch (kein echter Upstream nötig):
 * - Transiente Upstream-5xx und Netzwerkfehler werden einmal wiederholt
 *   (Ursache der sporadischen 502 in der App, Geräte-Test 2027-01-01).
 * - 401/403 wird NICHT wiederholt und klar als Key-Problem benannt.
 */
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { analysiereFoto } from '../src/vision.ts';
import type { Konfig } from '../src/config.ts';

const konfig: Konfig = {
  port: 0,
  jwtSecret: 'vision-test',
  pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: 'x' },
  vision: {
    url: 'https://api.mistral.ai/v1/chat/completions',
    key: 'test-key',
    modell: 'mistral-small-latest',
    timeoutMs: 5000,
  },
  version: 'test',
  sha: 'test',
};

// 1x1-PNG (gültiges Bild für pruefeBildBase64 wird hier nicht durchlaufen,
// analysiereFoto nimmt das Base64 direkt entgegen).
const BILD =
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

function antwortJson(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}

function erfolgsAntwort(): Response {
  return antwortJson(200, {
    choices: [
      {
        message: {
          content: JSON.stringify({
            gerichte: [
              {
                name: 'Pizza Margherita',
                menge_g: 450,
                kcal: 1050,
                eiweiss_g: 45,
                kohlenhydrate_g: 110,
                fett_g: 45,
              },
            ],
            hinweis: 'Test',
          }),
        },
      },
    ],
  });
}

test('Vision: 503 beim ersten Versuch wird wiederholt und danach erfolgreich', async () => {
  let aufrufe = 0;
  const fetchStub = (async () => {
    aufrufe += 1;
    return aufrufe === 1
      ? antwortJson(503, { message: 'Service unavailable' })
      : erfolgsAntwort();
  }) as typeof fetch;
  const ergebnis = await analysiereFoto(BILD, konfig, null, 'image/png', fetchStub);
  assert.equal(aufrufe, 2);
  assert.equal(ergebnis.gerichte.length, 1);
  assert.equal(ergebnis.gerichte[0]?.name, 'Pizza Margherita');
});

test('Vision: Netzwerkfehler wird einmal wiederholt', async () => {
  let aufrufe = 0;
  const fetchStub = (async () => {
    aufrufe += 1;
    if (aufrufe === 1) throw new TypeError('fetch failed');
    return erfolgsAntwort();
  }) as typeof fetch;
  const ergebnis = await analysiereFoto(BILD, konfig, null, 'image/png', fetchStub);
  assert.equal(aufrufe, 2);
  assert.equal(ergebnis.gerichte.length, 1);
});

test('Vision: 401 wird nicht wiederholt und als Key-Problem benannt', async () => {
  let aufrufe = 0;
  const fetchStub = (async () => {
    aufrufe += 1;
    return antwortJson(401, { message: 'Unauthorized' });
  }) as typeof fetch;
  await assert.rejects(
    () => analysiereFoto(BILD, konfig, null, 'image/png', fetchStub),
    /VISION_API_KEY/,
  );
  assert.equal(aufrufe, 1);
});

test('Vision: dauerhafter 500 endet nach zwei Versuchen mit Statusmeldung', async () => {
  let aufrufe = 0;
  const fetchStub = (async () => {
    aufrufe += 1;
    return antwortJson(500, { message: 'Internal' });
  }) as typeof fetch;
  await assert.rejects(
    () => analysiereFoto(BILD, konfig, null, 'image/png', fetchStub),
    /antwortete mit 500/,
  );
  assert.equal(aufrufe, 2);
});
