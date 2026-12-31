/**
 * Konfiguration: Pflichtvariablen werden hart geprüft. Keine erratenen
 * Standardwerte für Geheimnisse (Daueregel aus dem App-Baukasten).
 */
export function requireEnv(name: string): string {
  const wert = process.env[name];
  if (!wert || !wert.trim()) {
    throw new Error(`Umgebungsvariable ${name} fehlt. Server startet nicht.`);
  }
  return wert.trim();
}

export interface Konfig {
  port: number;
  jwtSecret: string;
  pg: { host: string; port: number; user: string; password: string; database: string };
  vision: { url: string; key: string | null; modell: string; timeoutMs?: number };
  routing?: { url: string; allowedHosts: string[]; timeoutMs: number };
  textAi?: { url: string; key: string | null; modell: string; timeoutMs: number; allowedHosts: string[] };
  version: string;
  sha: string;
}

export function liesKonfig(): Konfig {
  const jwtSecret = requireEnv('JWT_SECRET');
  const visionKey = process.env.VISION_API_KEY ? process.env.VISION_API_KEY.trim() : null;
  const visionTimeoutRoh = Number(process.env.VISION_TIMEOUT_MS ?? 110000);
  const visionTimeoutMs = Number.isFinite(visionTimeoutRoh) && visionTimeoutRoh > 0
    ? visionTimeoutRoh
    : 110000;
  const textAiUrl = process.env.TEXT_AI_API_URL ?? process.env.VISION_API_URL ?? 'https://api.mistral.ai/v1/chat/completions';
  const textAiTimeoutRoh = Number(process.env.TEXT_AI_TIMEOUT_MS ?? process.env.VISION_TIMEOUT_MS ?? 110000);
  const textAiTimeoutMs = Number.isFinite(textAiTimeoutRoh) && textAiTimeoutRoh > 0
    ? textAiTimeoutRoh
    : 110000;
  let textAiHost = 'api.mistral.ai';
  try { textAiHost = new URL(textAiUrl).hostname; } catch { /* wird beim Aufruf abgelehnt */ }
  const routingTimeoutRoh = Number(process.env.VALHALLA_TIMEOUT_MS ?? 20000);
  const routingTimeoutMs = Number.isFinite(routingTimeoutRoh) && routingTimeoutRoh > 0
    ? routingTimeoutRoh
    : 20000;
  return {
    port: Number(process.env.PORT ?? 3000),
    jwtSecret,
    pg: {
      host: process.env.PGHOST ?? 'vrtx-db',
      port: Number(process.env.PGPORT ?? 5432),
      user: process.env.PGUSER ?? 'vrtx',
      password: requireEnv('PGPASSWORD'),
      database: process.env.PGDATABASE ?? 'vrtx',
    },
    vision: {
      url: process.env.VISION_API_URL ?? 'https://api.mistral.ai/v1/chat/completions',
      key: visionKey,
      modell: process.env.VISION_MODEL ?? 'mistral-small-latest',
      timeoutMs: visionTimeoutMs,
    },
    textAi: {
      url: textAiUrl,
      key: process.env.TEXT_AI_API_KEY ? process.env.TEXT_AI_API_KEY.trim() : visionKey,
      modell: process.env.TEXT_AI_MODEL ?? process.env.VISION_MODEL ?? 'mistral-small-latest',
      timeoutMs: textAiTimeoutMs,
      allowedHosts: (process.env.TEXT_AI_ALLOWED_HOSTS ?? textAiHost)
        .split(',').map((wert) => wert.trim()).filter((wert) => wert.length > 0),
    },
    routing: {
      url: process.env.VALHALLA_URL ?? 'http://vrtx-valhalla:8002',
      allowedHosts: (process.env.VALHALLA_ALLOWED_HOSTS ?? 'vrtx-valhalla')
        .split(',').map((wert) => wert.trim()).filter((wert) => wert.length > 0),
      timeoutMs: routingTimeoutMs,
    },
    version: process.env.APP_VERSION ?? 'dev',
    sha: process.env.GIT_SHA ?? 'dev',
  };
}
