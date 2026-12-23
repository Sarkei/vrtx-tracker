import { test } from 'node:test';
import assert from 'node:assert/strict';
import { verschluesseln, entschluesseln } from '../src/krypto.ts';

test('Krypto: Roundtrip liefert den Klartext zurück', () => {
  const geheim = verschluesseln('{"token":"abc123"}', 'streng-geheim');
  assert.notEqual(geheim, '{"token":"abc123"}');
  assert.equal(entschluesseln(geheim, 'streng-geheim'), '{"token":"abc123"}');
});

test('Krypto: falscher Schlüssel verwirft die Daten', () => {
  const geheim = verschluesseln('geheimnis', 'schluessel-a');
  assert.throws(() => entschluesseln(geheim, 'schluessel-b'));
});

test('Krypto: beschädigte Daten werfen sauber', () => {
  assert.throws(() => entschluesseln('nur-text', 'x'));
  assert.throws(() => entschluesseln('a:b', 'x'));
});

test('Krypto: jedes Mal neues IV, Geheimnis ändert sich', () => {
  const a = verschluesseln('gleich', 'k');
  const b = verschluesseln('gleich', 'k');
  assert.notEqual(a, b);
  assert.equal(entschluesseln(a, 'k'), entschluesseln(b, 'k'));
});
