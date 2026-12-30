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
  version: string;
  sha: string;
}

export function liesKonfig(): Konfig {
  const jwtSecret = requireEnv('JWT_SECRET');
  const visionTimeoutRoh = Number(process.env.VISION_TIMEOUT_MS ?? 110000);
  const visionTimeoutMs = Number.isFinite(visionTimeoutRoh) && visionTimeoutRoh > 0
    ? visionTimeoutRoh
    : 110000;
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
      key: process.env.VISION_API_KEY ? process.env.VISION_API_KEY.trim() : null,
      modell: process.env.VISION_MODEL ?? 'mistral-small-latest',
      timeoutMs: visionTimeoutMs,
    },
    version: process.env.APP_VERSION ?? 'dev',
    sha: process.env.GIT_SHA ?? 'dev',
  };
}
