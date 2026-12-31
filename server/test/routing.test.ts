import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  decodePolyline6,
  encodePolyline6,
  erstelleRoutingService,
  RoutingFehler,
  type RoutingKonfig,
} from '../src/routing.ts';
import { erstelleApp } from '../src/server.ts';
import type { Konfig } from '../src/config.ts';
import { FakeDb } from './fake-db.ts';

const konfig: RoutingKonfig = {
  url: 'http://vrtx-valhalla:8002',
  allowedHosts: ['vrtx-valhalla'],
  timeoutMs: 1000,
};

function jsonAntwort(wert: unknown, status = 200): Response {
  return new Response(JSON.stringify(wert), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}

function trip(length: number, mitAlternativen = false): Record<string, unknown> {
  const erste = encodePolyline6([{ lat: 47.1, lon: 11.1 }, { lat: 47.2, lon: 11.2 }]);
  const zweite = encodePolyline6([{ lat: 47.2, lon: 11.2 }, { lat: 47.3, lon: 11.3 }]);
  return {
    trip: {
      summary: { length, time: 3600 },
      legs: [
        {
          shape: erste,
          summary: { length: length / 2, time: 1800 },
          maneuvers: [{ instruction: 'Start', length: 0.1, time: 10, begin_shape_index: 0 }],
        },
        {
          shape: zweite,
          summary: { length: length / 2, time: 1800 },
          maneuvers: [{ instruction: 'Rechts abbiegen', length: 0.2, time: 20, begin_shape_index: 1 }],
        },
      ],
    },
    ...(mitAlternativen ? { alternates: [trip(length + 1)] } : {}),
  };
}

test('Polyline6 Roundtrip erhält Koordinaten undweist korrupte Eingaben zurück', () => {
  const punkte = [
    { lat: 47.123456, lon: 11.123456 },
    { lat: 47.234567, lon: 11.234567 },
    { lat: -33.5, lon: 151.25 },
  ];
  const encoded = encodePolyline6(punkte);
  assert.deepEqual(decodePolyline6(encoded), punkte);
  assert.throws(() => decodePolyline6('~'), RoutingFehler);
});

test('Routing validiert Upstream, kombiniert Legs und liefert deutschen Text mit Datenstand', async () => {
  const aufrufe: { url: string; init?: RequestInit }[] = [];
  const fake: typeof fetch = async (input, init) => {
    const url = String(input);
    aufrufe.push({ url, init });
    if (url.endsWith('/status')) {
      return jsonAntwort({ version: '3.6.0', tileset_last_modified: 1767225600, has_tiles: true });
    }
    return jsonAntwort(trip(12.5, true));
  };
  const service = erstelleRoutingService(konfig, fake);
  const result = await service.route({
    start: { lat: 47.1, lon: 11.1 },
    ziel: { lat: 47.3, lon: 11.3 },
    profil: 'rennrad',
    zielDistanzM: 12000,
  });
  assert.equal(result.tatsaechlicheDistanzM, 12500);
  assert.equal(result.distanzAbweichungM, 500);
  assert.equal(result.datenStand, '2026-01-01T00:00:00.000Z');
  assert.equal((result.shape as unknown[]).length, 4);
  assert.equal((result.alternativen as unknown[]).length, 1);
  const manoever = result.manoever as { instruction: string; position: { lat: number } }[];
  assert.equal(manoever[1]?.position.lat, 47.3);
  const routeAufruf = aufrufe.find((wert) => wert.url.endsWith('/route'));
  assert.equal(routeAufruf?.init?.method, 'POST');
  assert.equal(routeAufruf?.init?.redirect, 'error');
  const payload = JSON.parse(String(routeAufruf?.init?.body)) as {
    language: string;
    units: string;
    alternates: number;
    costing_options: { bicycle: { bicycle_type: string } };
  };
  assert.equal(payload.language, 'de-DE');
  assert.equal(payload.units, 'kilometers');
  assert.equal(payload.alternates, 2);
  assert.equal(payload.costing_options.bicycle.bicycle_type, 'road');
});

test('Distanzsuche prüft vier echte Out-and-back-Kandidaten und kennzeichnet die Abweichung', async () => {
  let routen = 0;
  const payloads: { locations: unknown[]; alternates?: number }[] = [];
  const fake: typeof fetch = async (input, init) => {
    const url = String(input);
    if (url.endsWith('/status')) return jsonAntwort({ has_tiles: true });
    routen += 1;
    const payload = JSON.parse(String(init?.body)) as { locations: unknown[]; alternates?: number };
    payloads.push(payload);
    return jsonAntwort(trip(8 + routen * 2));
  };
  const service = erstelleRoutingService(konfig, fake);
  const result = await service.route({
    start: { lat: 47.1, lon: 11.1 },
    zielDistanzM: 12000,
    profil: 'wandern',
  });
  assert.equal(routen, 4);
  assert.equal(result.kandidatenGeprueft, 4);
  assert.equal(result.kandidatenErfolgreich, 4);
  assert.equal(result.tatsaechlicheDistanzM, 12000);
  assert.equal(result.distanzAbweichungM, 0);
  assert.ok(payloads.every((payload) => payload.locations.length === 3 && payload.alternates == null));
});

test('Host-Allowlist und Upstream-Schema sind harte Grenzen', async () => {
  assert.throws(
    () => erstelleRoutingService({ ...konfig, url: 'http://example.com' }),
    /nicht freigegeben/,
  );
  const invalid = erstelleRoutingService(konfig, async () => jsonAntwort({ trip: { summary: {} } }));
  await assert.rejects(
    () => invalid.route({ start: { lat: 47, lon: 11 }, ziel: { lat: 48, lon: 12 }, profil: 'gravel' }),
    /ungültig/,
  );
});

test('Routing-Status erfindet bei fehlender Tile-Bestätigung keine Verfügbarkeit', async () => {
  for (const upstream of [{}, { has_tiles: false }, { has_tiles: true }]) {
    const service = erstelleRoutingService(konfig, async () => jsonAntwort(upstream));
    const status = await service.status();
    assert.equal(status.verfuegbar, upstream.has_tiles === true);
    assert.equal(status.hasTiles, upstream.has_tiles ?? null);
  }
});

test('Routing-Status akzeptiert den Tile-Nachweis von Valhalla 3.9.3', async () => {
  const aktuell = {
    version: '3.9.3-c6452269c',
    tileset_last_modified: 1798714155,
    available_actions: ['route', 'locate', 'status'],
  };
  const service = erstelleRoutingService(konfig, async () => jsonAntwort(aktuell));
  const status = await service.status();
  assert.equal(status.verfuegbar, true);
  assert.equal(status.hasTiles, true);
  assert.equal(status.datenStand, '2026-12-31T10:49:15.000Z');

  const faelle: { upstream: Record<string, unknown>; hasTiles: boolean | null }[] = [
    {
      upstream: { tileset_last_modified: 1798714155, available_actions: [] },
      hasTiles: null,
    },
    { upstream: { available_actions: ['route'] }, hasTiles: null },
    { upstream: { ...aktuell, has_tiles: false }, hasTiles: false },
  ];
  for (const fall of faelle) {
    const conservative = erstelleRoutingService(konfig, async () => jsonAntwort(fall.upstream));
    const conservativeStatus = await conservative.status();
    assert.equal(conservativeStatus.verfuegbar, false);
    assert.equal(conservativeStatus.hasTiles, fall.hasTiles);
  }
});

const appKonfig: Konfig = {
  port: 0,
  jwtSecret: 'routing-test-secret',
  pg: { host: 'x', port: 5432, user: 'x', password: 'x', database: 'x' },
  vision: { url: 'http://invalid', key: null, modell: 'm' },
  version: 'test',
  sha: 'test',
  routing: konfig,
};

test('Routing-Endpunkte verlangen Auth und validieren vor dem Upstream-Aufruf', async () => {
  let upstreamAufrufe = 0;
  const fake: typeof fetch = async (input) => {
    upstreamAufrufe += 1;
    return String(input).endsWith('/status')
      ? jsonAntwort({ has_tiles: true, version: 'test' })
      : jsonAntwort(trip(5));
  };
  const app = erstelleApp(appKonfig, new FakeDb(), undefined, fake);
  const server = app.listen(0);
  await new Promise<void>((resolve) => server.once('listening', resolve));
  const adresse = server.address();
  const port = typeof adresse === 'object' && adresse ? adresse.port : 0;
  const basis = 'http://127.0.0.1:' + port;
  try {
    const unauth = await fetch(basis + '/api/routing/status');
    assert.equal(unauth.status, 401);
    assert.equal(upstreamAufrufe, 0);
    const reg = await fetch(basis + '/api/auth/register', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'routing@vrtx.test', passwort: 'super-geheim-9' }),
    });
    const { token } = await reg.json() as { token: string };
    const invalid = await fetch(basis + '/api/routing/route', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + token },
      body: JSON.stringify({ start: { lat: 1000, lon: 11 }, profil: 'auto' }),
    });
    assert.equal(invalid.status, 400);
    assert.equal(upstreamAufrufe, 0);
    const valid = await fetch(basis + '/api/routing/route', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + token },
      body: JSON.stringify({
        start: { lat: 47.1, lon: 11.1 }, ziel: { lat: 47.3, lon: 11.3 }, profil: 'gravel',
      }),
    });
    assert.equal(valid.status, 200);
    assert.equal(upstreamAufrufe, 2);
  } finally {
    server.close();
  }
});
