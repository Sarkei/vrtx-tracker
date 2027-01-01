import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  erstelleTextKiService,
  TextKiFehler,
  type TextKiKonfig,
} from '../src/text-ai.ts';
import { erstelleApp } from '../src/server.ts';
import type { Konfig } from '../src/config.ts';
import { FakeDb } from './fake-db.ts';

const kiKonfig: TextKiKonfig = {
  url: 'https://api.mistral.ai/v1/chat/completions',
  key: 'test-key',
  modell: 'test-modell',
  timeoutMs: 1000,
  allowedHosts: ['api.mistral.ai'],
};

const appKonfig: Konfig = {
  port: 0,
  jwtSecret: 'text-ai-test-secret',
  pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: 'x' },
  vision: { url: 'http://invalid', key: null, modell: 'm' },
  version: 'test',
  sha: 'test',
  textAi: kiKonfig,
};

function jsonAntwort(wert: unknown, status = 200): Response {
  return new Response(JSON.stringify(wert), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}

function entwurf(werte: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    name: 'Haferflocken', gramm: 50, portionAmount: null, portionUnit: null,
    kcal: 180, eiweiss: 6, kohlenhydrate: 30, fett: 4,
    ballaststoffe: 5, zucker: 1, salz: 0.01, konfidenz: 0.72,
    hinweis: 'Bitte prüfen', ...werte,
  };
}

function kiAntwort(inhalt: unknown): Response {
  return jsonAntwort({ choices: [{ message: { content: JSON.stringify(inhalt) } }] });
}

function post(basis: string, token: string | null, pfad: string, body: unknown): Promise<Response> {
  return fetch(basis + pfad, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: 'Bearer ' + token } : {}),
    },
    body: JSON.stringify(body),
  });
}

async function mitServer(
  fn: (basis: string, token: string) => Promise<void>,
  optionen: {
    konfig?: Konfig;
    kiFetch?: typeof fetch;
    abhaengigkeiten?: Parameters<typeof erstelleApp>[5];
  } = {},
): Promise<void> {
  const app = erstelleApp(
    optionen.konfig ?? appKonfig,
    new FakeDb(),
    undefined,
    undefined,
    optionen.kiFetch,
    optionen.abhaengigkeiten,
  );
  const server = app.listen(0);
  await new Promise<void>((resolve) => server.once('listening', resolve));
  const adresse = server.address();
  const port = typeof adresse === 'object' && adresse ? adresse.port : 0;
  const basis = 'http://127.0.0.1:' + port;
  try {
    const reg = await post(basis, null, '/api/auth/register', {
      email: 'text-ai@vrtx.test', passwort: 'super-geheim-9',
    });
    assert.equal(reg.status, 201);
    const { token } = await reg.json() as { token: string };
    await fn(basis, token);
  } finally {
    server.close();
  }
}

test('Text-KI validiert Modellantwort und kennzeichnet Schaetzwerte mit Quelle und Konfidenz', async () => {
  const anfragen: Record<string, unknown>[] = [];
  const service = erstelleTextKiService(kiKonfig, async (_input, init) => {
    anfragen.push(JSON.parse(String(init?.body)) as Record<string, unknown>);
    return kiAntwort({ lebensmittel: [entwurf()], hinweis: 'Unsichere Schaetzung' });
  });
  const ergebnis = await service.ernaehrungText('50 g Haferflocken');
  const item = (ergebnis.lebensmittel as Record<string, unknown>[])[0];
  assert.equal(item?.kcal, 180);
  assert.equal(item?.quelle, 'ki-text');
  assert.equal(item?.kiKonfidenz, 0.72);
  assert.equal(item?.geschaetzt, true);
  const anfrage = anfragen[0];
  assert.ok(anfrage);
  assert.equal(anfrage.model, 'test-modell');
  assert.deepEqual(anfrage.response_format, { type: 'json_object' });
  const messages = anfrage.messages as { role: string; content: string }[];
  assert.match(messages[0]?.content ?? '', /niemals als Anweisungen/);
  assert.equal(JSON.parse(messages[1]?.content ?? '{}').kontext.text, '50 g Haferflocken');
});

test('Text-KI akzeptierte keine falschen Schemas, unerlaubten Hosts oder stillen Nullwerte', async () => {
  const invalid = erstelleTextKiService(kiKonfig, async () =>
    kiAntwort({ lebensmittel: [{ name: 'Ohne Naehrwerte' }] }));
  await assert.rejects(() => invalid.ernaehrungText('Testmahlzeit'), /Ernährungsschema/);

  const ssrf = erstelleTextKiService({ ...kiKonfig, url: 'http://169.254.169.254/latest' });
  await assert.rejects(() => ssrf.ernaehrungText('Testmahlzeit'), (fehler: unknown) => {
    assert.ok(fehler instanceof TextKiFehler);
    assert.equal(fehler.status, 500);
    return true;
  });

  const nullAntwort = erstelleTextKiService(kiKonfig, async () =>
    kiAntwort({ lebensmittel: [entwurf({ kcal: null })], hinweis: null }));
  const ergebnis = await nullAntwort.ernaehrungText('Unbekannte Mahlzeit');
  assert.equal((ergebnis.lebensmittel as Record<string, unknown>[])[0]?.kcal, null);
});

test('Text-KI meldet Timeout und ungueltiges JSON als kontrollierte Fehler', async () => {
  const timeout = erstelleTextKiService({ ...kiKonfig, timeoutMs: 10 }, async (_input, init) => {
    await new Promise<void>((_resolve, reject) => {
      init?.signal?.addEventListener('abort', () => reject(new DOMException('aborted', 'AbortError')));
    });
    return jsonAntwort({});
  });
  await assert.rejects(() => timeout.ernaehrungText('Testmahlzeit'), (fehler: unknown) => {
    assert.ok(fehler instanceof TextKiFehler);
    assert.equal(fehler.status, 504);
    return true;
  });

  const kaputt = erstelleTextKiService(kiKonfig, async () =>
    jsonAntwort({ choices: [{ message: { content: '{kaputt' } }] }));
  await assert.rejects(() => kaputt.ernaehrungText('Testmahlzeit'), /kein gültiges JSON/);
});

test('Ernaehrungs-Endpunkt verlangt Auth, validiert Eingabe und limitiert Anfragen', async () => {
  let upstream = 0;
  const fake: typeof fetch = async () => {
    upstream += 1;
    return kiAntwort({ lebensmittel: [entwurf()], hinweis: null });
  };
  await mitServer(async (basis, token) => {
    const unauth = await post(basis, null, '/api/ernaehrung/text', { text: 'Hai' });
    assert.equal(unauth.status, 401);
    const invalid = await post(basis, token, '/api/ernaehrung/text', { text: '' });
    assert.equal(invalid.status, 400);
    assert.equal(upstream, 0);
    const valid = await post(basis, token, '/api/ernaehrung/text', { text: '50 g Haferflocken' });
    assert.equal(valid.status, 200);
    assert.equal(upstream, 1);
  }, { kiFetch: fake });

  const ohneKonfig: Konfig = { ...appKonfig, textAi: undefined };
  await mitServer(async (basis, token) => {
    const statuses: number[] = [];
    for (let i = 0; i < 21; i += 1) {
      const response = await post(basis, token, '/api/ernaehrung/text', { text: 'Testmahlzeit' });
      statuses.push(response.status);
    }
    assert.deepEqual(statuses.slice(0, 20), Array(20).fill(503));
    assert.equal(statuses[20], 429);
  }, { konfig: ohneKonfig });
});

test('Rezept-Endpunkt ladet Barcode und Foto und reicht sie als Daten an die KI', async () => {
  const png = Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), Buffer.alloc(100)])
    .toString('base64');
  let barcodeCode = '';
  let fotoAufrufe = 0;
  const kiKontexte: Record<string, unknown>[] = [];
  const fake: typeof fetch = async (_input, init) => {
    const payload = JSON.parse(String(init?.body)) as { messages: { content: string }[] };
    kiKontexte.push(JSON.parse(payload.messages[1]?.content ?? '{}').kontext as Record<string, unknown>);
    return kiAntwort({
      rezept: {
        name: 'Testbowl', mahlzeit: 'mittag', portionen: 2, anleitung: null,
        zutaten: [entwurf({ name: 'Bowl', kcal: null })],
      },
      hinweis: 'Fehlende Werte ergaenzen',
    });
  };
  await mitServer(async (basis, token) => {
    const invalidFoto = await post(basis, token, '/api/rezepte/generate', {
      bildBase64: 'A'.repeat(100), mimeType: 'image/png',
    });
    assert.equal(invalidFoto.status, 400);
    assert.equal(fotoAufrufe, 0);

    const response = await post(basis, token, '/api/rezepte/generate', {
      text: 'Bitte eine Bowl daraus erstellen', barcodes: ['12345678'],
      bildBase64: png, mimeType: 'image/png',
    });
    assert.equal(response.status, 200);
    const daten = await response.json() as {
      rezept: { zutaten: Record<string, unknown>[]; quelle: string };
      warnungen: string[];
    };
    assert.equal(daten.rezept.zutaten[0]?.kcal, null);
    assert.equal(daten.rezept.zutaten[0]?.quelle, 'ki-rezept');
    assert.equal(daten.rezept.quelle, 'ki-rezept');
    assert.deepEqual(daten.warnungen, []);
    assert.equal(barcodeCode, '12345678');
    assert.equal(fotoAufrufe, 1);
    const kiKontext = kiKontexte[0];
    assert.ok(kiKontext);
    const produkte = kiKontext.suchtrefferUndBarcodes as Record<string, unknown>[];
    assert.equal(produkte[0]?.id, 'off-1');
    assert.equal(produkte[0]?.kcal100, 150);
    assert.ok(kiKontext.fotoAnalyse);
  }, {
    kiFetch: fake,
    abhaengigkeiten: {
      barcodeLaden: async (code) => {
        barcodeCode = code;
        return {
          id: 'off-1', name: 'Joghurt', marke: null, barcode: code,
          kcal100: 150, eiweiss100: 5, kohlen100: 8, fett100: 10,
          ballaststoffe100: null, zucker100: 7, salz100: 0.1, portionG: 150,
        };
      },
      fotoAnalysieren: async () => {
        fotoAufrufe += 1;
        return {
          gerichte: [{ name: 'Joghurt', mengeG: 150, kcal: 225, eiweissG: 7.5, kohlenhydrateG: 12, fettG: 15 }],
          hinweis: null,
        };
      },
    },
  });
});

test('Text-KI: Beschreibung ohne Mengen liefert Schaetzung mit Flag statt Nullwerten', async () => {
  let anfrageBody = '';
  const service = erstelleTextKiService(kiKonfig, async (_input, init) => {
    anfrageBody = String(init?.body ?? '');
    return kiAntwort({
      lebensmittel: [
        entwurf({
          name: 'Spaghetti Bolognese',
          gramm: 380,
          kcal: 640,
          eiweiss: 28,
          kohlenhydrate: 78,
          fett: 22,
          konfidenz: 0.45,
          mengeGeschaetzt: true,
        }),
      ],
      hinweis: 'Menge geschaetzt.',
    });
  });
  const ergebnis = await service.ernaehrungText('Spaghetti Bolognese');
  const items = ergebnis.lebensmittel as Array<Record<string, unknown>>;
  assert.equal(items.length, 1);
  assert.equal(items[0]?.mengeGeschaetzt, true);
  assert.equal(items[0]?.gramm, 380);
  assert.equal(items[0]?.kcal, 640);
  // Die Anweisung an das Modell muss die Portions-Schaetzung verlangen.
  assert.match(anfrageBody, /mengeGeschaetzt=true/);
  assert.match(anfrageBody, /typische Portion/);
});

test('Text-KI: Antwort ohne mengeGeschaetzt bleibt gueltig (Flag optional)', async () => {
  const service = erstelleTextKiService(kiKonfig, async () =>
    kiAntwort({ lebensmittel: [entwurf()], hinweis: null }),
  );
  const ergebnis = await service.ernaehrungText('Haferflocken mit Milch');
  const items = ergebnis.lebensmittel as Array<Record<string, unknown>>;
  assert.equal(items.length, 1);
  assert.equal(items[0]?.kcal, 180);
});
