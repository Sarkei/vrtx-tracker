import express, {
  type NextFunction,
  type Request,
  type RequestHandler,
  type Response,
} from 'express';
import { z } from 'zod';

const OSM_ATTRIBUTION = '© OpenStreetMap-Mitwirkende, ODbL';

const punktSchema = z.object({
  lat: z.number().min(-90).max(90),
  lon: z.number().min(-180).max(180),
});

export const routingRequestSchema = z.object({
  start: punktSchema,
  ziel: punktSchema.optional(),
  waypoints: z.array(punktSchema).max(8).default([]),
  zielDistanzM: z.number().min(100).max(1000000).optional(),
  profil: z.enum(['rennrad', 'gravel', 'mountainbike', 'wandern']),
}).refine((wert) => wert.ziel != null || wert.zielDistanzM != null, {
  message: 'Ein Ziel oder eine Zieldistanz ist erforderlich.',
}).refine((wert) => wert.ziel != null || wert.waypoints.length === 0, {
  message: 'Eine Distanzsuche ohne Ziel unterstützt keine Zwischenziele.',
});

const maneuverSchema = z.object({
  instruction: z.string().max(10000),
  length: z.number().nonnegative().optional(),
  time: z.number().nonnegative().optional(),
  begin_shape_index: z.number().int().nonnegative().optional(),
}).passthrough();

const legSchema = z.object({
  shape: z.string().max(2000000),
  summary: z.object({
    length: z.number().nonnegative(),
    time: z.number().nonnegative(),
  }),
  maneuvers: z.array(maneuverSchema).max(10000).default([]),
});

const tripSchema = z.object({
  summary: z.object({
    length: z.number().nonnegative(),
    time: z.number().nonnegative(),
  }),
  legs: z.array(legSchema).min(1).max(20),
});

const alternateSchema = z.union([
  tripSchema,
  z.object({ trip: tripSchema }).passthrough(),
]);

const routeResponseSchema = z.object({
  trip: tripSchema,
  alternates: z.array(alternateSchema).max(2).optional(),
}).passthrough();

const statusResponseSchema = z.object({
  version: z.string().max(100).optional(),
  tileset_last_modified: z.number().int().nonnegative().optional(),
  has_tiles: z.boolean().optional(),
  available_actions: z.array(z.string().max(100)).max(100).optional(),
}).passthrough();

export interface RoutingKonfig {
  url: string;
  allowedHosts: string[];
  timeoutMs: number;
}

export class RoutingFehler extends Error {
  readonly status: number;

  constructor(meldung: string, status = 502) {
    super(meldung);
    this.name = 'RoutingFehler';
    this.status = status;
  }
}

type Punkt = z.infer<typeof punktSchema>;
type RoutingRequest = z.infer<typeof routingRequestSchema>;
type Trip = z.infer<typeof tripSchema>;

type ValhallaLocation = Punkt & { type: 'break' };
type ValhallaRequest = {
  locations: ValhallaLocation[];
  costing: 'bicycle' | 'pedestrian';
  costing_options?: { bicycle: { bicycle_type: 'road' | 'cross' | 'mountain' } };
  units: 'kilometers';
  language: 'de-DE';
  directions_type: 'instructions';
  format: 'json';
  alternates?: number;
};

function basisPruefen(konfig: RoutingKonfig): URL {
  let basis: URL;
  try {
    basis = new URL(konfig.url);
  } catch {
    throw new RoutingFehler('Die Valhalla-Adresse ist ungültig.', 500);
  }
  const host = basis.hostname.toLowerCase();
  const erlaubt = konfig.allowedHosts.map((wert) => wert.trim().toLowerCase());
  if (
    (basis.protocol !== 'http:' && basis.protocol !== 'https:') ||
    !erlaubt.includes(host) ||
    basis.username !== '' ||
    basis.password !== '' ||
    basis.search !== '' ||
    basis.hash !== ''
  ) {
    throw new RoutingFehler('Der Valhalla-Host ist nicht freigegeben.', 500);
  }
  if (!Number.isFinite(konfig.timeoutMs) || konfig.timeoutMs <= 0 || konfig.timeoutMs > 120000) {
    throw new RoutingFehler('Das Valhalla-Zeitlimit ist ungültig.', 500);
  }
  return basis;
}

export function decodePolyline6(encoded: string): Punkt[] {
  const punkte: Punkt[] = [];
  let index = 0;
  let lat = 0;
  let lon = 0;

  function delta(): number {
    let result = 0;
    let shift = 0;
    let byte = 0;
    do {
      if (index >= encoded.length || shift > 30) {
        throw new RoutingFehler('Valhalla lieferte eine unvollständige Polyline.');
      }
      byte = encoded.charCodeAt(index) - 63;
      index += 1;
      if (byte < 0) throw new RoutingFehler('Valhalla lieferte eine ungültige Polyline.');
      result += (byte & 0x1f) * 2 ** shift;
      shift += 5;
    } while (byte >= 0x20);
    return result % 2 === 1 ? -Math.floor(result / 2) - 1 : Math.floor(result / 2);
  }

  while (index < encoded.length) {
    lat += delta();
    lon += delta();
    punkte.push({ lat: lat / 1e6, lon: lon / 1e6 });
  }
  return punkte;
}

export function encodePolyline6(punkte: Punkt[]): string {
  let output = '';
  let vorherLat = 0;
  let vorherLon = 0;

  function zahl(wert: number): void {
    let rest = wert < 0 ? -wert * 2 - 1 : wert * 2;
    while (rest >= 0x20) {
      output += String.fromCharCode((0x20 | (rest % 0x20)) + 63);
      rest = Math.floor(rest / 0x20);
    }
    output += String.fromCharCode(rest + 63);
  }

  for (const punkt of punkte) {
    const lat = Math.round(punkt.lat * 1e6);
    const lon = Math.round(punkt.lon * 1e6);
    zahl(lat - vorherLat);
    zahl(lon - vorherLon);
    vorherLat = lat;
    vorherLon = lon;
  }
  return output;
}

function normalisiereTrip(trip: Trip): Record<string, unknown> {
  const shape: Punkt[] = [];
  const manoever: Record<string, unknown>[] = [];
  for (const leg of trip.legs) {
    const legShape = decodePolyline6(leg.shape);
    const offset = shape.length;
    for (const punkt of legShape) {
      // Der Leg-Anfang darf doppelt vorkommen. So bleibt begin_shape_index
      // zusammen mit dem Leg-Offset eindeutig auf den kombinierten Shape.
      shape.push(punkt);
    }
    for (const maneuver of leg.maneuvers) {
      const shapeIndex = maneuver.begin_shape_index == null
        ? null
        : offset + maneuver.begin_shape_index;
      const position = shapeIndex == null ? undefined : shape[shapeIndex];
      manoever.push({
        instruction: maneuver.instruction,
        distanzM: maneuver.length == null ? null : maneuver.length * 1000,
        dauerS: maneuver.time ?? null,
        position: position ?? null,
      });
    }
  }
  if (shape.length < 2) {
    throw new RoutingFehler('Valhalla lieferte keine auswertbare Routeshape.');
  }
  return {
    tatsaechlicheDistanzM: trip.summary.length * 1000,
    dauerS: trip.summary.time,
    encodedShape: encodePolyline6(shape),
    shape,
    manoever,
  };
}

function costingFuer(profil: RoutingRequest['profil']): Pick<ValhallaRequest, 'costing' | 'costing_options'> {
  if (profil === 'wandern') return { costing: 'pedestrian' };
  const bicycleType = profil === 'rennrad' ? 'road' : profil === 'mountainbike' ? 'mountain' : 'cross';
  return {
    costing: 'bicycle',
    costing_options: { bicycle: { bicycle_type: bicycleType } },
  };
}

function requestFuer(
  input: RoutingRequest,
  locations: Punkt[],
  alternates: boolean,
): ValhallaRequest {
  return {
    locations: locations.map((punkt) => ({ ...punkt, type: 'break' })),
    ...costingFuer(input.profil),
    units: 'kilometers',
    language: 'de-DE',
    directions_type: 'instructions',
    format: 'json',
    ...(alternates && locations.length === 2 ? { alternates: 2 } : {}),
  };
}

function kandidaten(start: Punkt, distanzM: number): Punkt[] {
  const radiusM = distanzM / 2;
  const ergebnis: Punkt[] = [];
  for (const grad of [0, 90, 180, 270]) {
    const winkel = grad * Math.PI / 180;
    const lat = start.lat + radiusM / 111320 * Math.cos(winkel);
    const cosLat = Math.cos(start.lat * Math.PI / 180);
    if (Math.abs(cosLat) < 0.01 || Math.abs(lat) > 90) {
      throw new RoutingFehler('Für diese Position ist keine Distanzsuche möglich.', 400);
    }
    const lon = start.lon + radiusM / (111320 * cosLat) * Math.sin(winkel);
    if (Math.abs(lon) > 180) {
      throw new RoutingFehler('Für diese Position ist keine Distanzsuche möglich.', 400);
    }
    ergebnis.push({ lat, lon });
  }
  return ergebnis;
}

export function erstelleRoutingService(
  konfig: RoutingKonfig,
  fetchImpl: typeof fetch = fetch,
): {
  route: (body: unknown) => Promise<Record<string, unknown>>;
  status: () => Promise<Record<string, unknown>>;
} {
  const basis = basisPruefen(konfig);

  async function upstream(pfad: string, init: RequestInit): Promise<unknown> {
    const url = new URL(pfad, basis);
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), konfig.timeoutMs);
    try {
      const response = await fetchImpl(url, {
        ...init,
        redirect: 'error',
        signal: controller.signal,
        headers: { Accept: 'application/json', ...init.headers },
      });
      if (!response.ok) {
        throw new RoutingFehler(`Valhalla antwortete mit HTTP ${response.status}.`, 502);
      }
      try {
        return await response.json();
      } catch {
        throw new RoutingFehler('Valhalla lieferte kein gültiges JSON.', 502);
      }
    } catch (fehler) {
      if (fehler instanceof RoutingFehler) throw fehler;
      if (controller.signal.aborted) {
        throw new RoutingFehler('Valhalla hat nicht rechtzeitig geantwortet.', 504);
      }
      throw new RoutingFehler('Der interne Routing-Dienst ist nicht erreichbar.', 502);
    } finally {
      clearTimeout(timer);
    }
  }

  async function statusIntern(): Promise<Record<string, unknown>> {
    const geparst = statusResponseSchema.safeParse(await upstream('/status', { method: 'GET' }));
    if (!geparst.success) throw new RoutingFehler('Der Valhalla-Status ist ungültig.', 502);
    const stand = geparst.data.tileset_last_modified;
    const implizitBestaetigt =
      geparst.data.has_tiles == null &&
      (stand ?? 0) > 0 &&
      geparst.data.available_actions?.includes('route') === true;
    const verfuegbar = geparst.data.has_tiles === true || implizitBestaetigt;
    return {
      verfuegbar,
      version: geparst.data.version ?? null,
      hasTiles: geparst.data.has_tiles ?? (implizitBestaetigt ? true : null),
      datenStand: stand == null ? null : new Date(stand * 1000).toISOString(),
      quelle: 'Valhalla/OpenStreetMap',
      attribution: OSM_ATTRIBUTION,
    };
  }

  async function tripAnfragen(payload: ValhallaRequest): Promise<{
    haupt: Record<string, unknown>;
    alternativen: Record<string, unknown>[];
  }> {
    const geparst = routeResponseSchema.safeParse(
      await upstream('/route', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      }),
    );
    if (!geparst.success) throw new RoutingFehler('Die Valhalla-Route ist ungültig.', 502);
    return {
      haupt: normalisiereTrip(geparst.data.trip),
      alternativen: (geparst.data.alternates ?? []).map((alternative) =>
        normalisiereTrip('trip' in alternative ? alternative.trip : alternative),
      ),
    };
  }

  async function route(body: unknown): Promise<Record<string, unknown>> {
    const geparst = routingRequestSchema.safeParse(body);
    if (!geparst.success) {
      throw new RoutingFehler('Start, Ziel und Routing-Profil sind unvollständig oder ungültig.', 400);
    }
    const input = geparst.data;
    const direkt = input.ziel != null;
    const payloads = direkt
      ? [requestFuer(input, [input.start, ...input.waypoints, input.ziel!], input.waypoints.length === 0)]
      : kandidaten(input.start, input.zielDistanzM!).map((ziel) =>
          requestFuer(input, [input.start, ziel, input.start], false),
        );
    const ergebnisse = await Promise.allSettled(payloads.map(tripAnfragen));
    const erfolgreich: Awaited<ReturnType<typeof tripAnfragen>>[] = [];
    for (const ergebnis of ergebnisse) {
      if (ergebnis.status === 'fulfilled') erfolgreich.push(ergebnis.value);
    }
    if (erfolgreich.length === 0) {
      const erster = ergebnisse[0];
      if (direkt && erster?.status === 'rejected') throw erster.reason;
      throw new RoutingFehler('Valhalla konnte für diese Angaben keine Route berechnen.', 502);
    }
    const zielDistanz = input.zielDistanzM ?? null;
    const ausgewaehlt = direkt
      ? erfolgreich[0]!
      : erfolgreich.reduce((bestes, aktuelles) => {
          const distanz = (wert: Awaited<ReturnType<typeof tripAnfragen>>): number =>
            Math.abs((wert.haupt.tatsaechlicheDistanzM as number) - zielDistanz!);
          return distanz(aktuelles) < distanz(bestes) ? aktuelles : bestes;
        });
    const haupt = ausgewaehlt.haupt;
    const tatsaechlich = haupt.tatsaechlicheDistanzM as number;
    let status: Record<string, unknown> | null = null;
    try {
      status = await statusIntern();
    } catch {
      // Die erfolgreich berechnete Route bleibt nutzbar; der fehlende
      // Kartenstand wird ausdrücklich als unbekannt ausgewiesen.
    }
    return {
      profil: input.profil,
      start: input.start,
      ziel: input.ziel ?? null,
      waypoints: input.waypoints,
      zielDistanzM: zielDistanz,
      ...haupt,
      tatsaechlicheDistanzM: Math.round(tatsaechlich),
      dauerS: Math.round(haupt.dauerS as number),
      distanzAbweichungM: zielDistanz == null ? null : Math.round(Math.abs(tatsaechlich - zielDistanz)),
      alternativen: ausgewaehlt.alternativen,
      kandidatenGeprueft: direkt ? 1 : payloads.length,
      kandidatenErfolgreich: direkt ? 1 : erfolgreich.length,
      datenStand: status?.datenStand ?? null,
      statusHinweis: status == null ? 'Der Kartenstand konnte nicht abgefragt werden.' : null,
      quelle: 'Valhalla/OpenStreetMap',
      attribution: OSM_ATTRIBUTION,
    };
  }

  return { route, status: statusIntern };
}

type AuthRequest = Request & { userId?: number };

export function registriereRouting(args: {
  app: express.Express;
  auth: RequestHandler;
  limit: RequestHandler;
  konfig: RoutingKonfig;
  fetchImpl?: typeof fetch;
}): void {
  const { app, auth, limit, konfig, fetchImpl } = args;
  const service = erstelleRoutingService(konfig, fetchImpl);
  const handler = (
    fn: (req: AuthRequest, res: Response) => Promise<void>,
  ): RequestHandler => (req, res, next: NextFunction) => {
    void fn(req as AuthRequest, res).catch(next);
  };

  app.get('/api/routing/status', auth, limit, handler(async (_req, res) => {
    try {
      res.status(200).json(await service.status());
    } catch (fehler) {
      const status = fehler instanceof RoutingFehler ? fehler.status : 502;
      res.status(status).json({
        verfuegbar: false,
        fehler: fehler instanceof Error ? fehler.message : 'Routing-Status nicht verfügbar.',
      });
    }
  }));

  app.post('/api/routing/route', auth, limit, handler(async (req, res) => {
    try {
      res.status(200).json(await service.route(req.body));
    } catch (fehler) {
      const status = fehler instanceof RoutingFehler ? fehler.status : 502;
      res.status(status).json({
        fehler: fehler instanceof Error ? fehler.message : 'Route konnte nicht berechnet werden.',
      });
    }
  }));
}
