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

/**
 * Plausibilitätsprüfung für Mistral-Plattform-API-Keys: Ein Plattform-Key ist
 * ein kurzes, opakes Token. Ein JWT-artiger Wert (Präfix `eyJ`, zwei Punkte)
 * oder ein sehr langer Wert ist fast immer ein versehentlich eingetragenes
 * Login-/Sitzungs-Token — damit antwortet die Mistral-API nur mit 401.
 * Gibt eine Warnmeldung (ohne Key-Inhalt) oder null zurück.
 */
export function visionKeyWarnung(
  key: string | null | undefined,
  name = 'VISION_API_KEY',
): string | null {
  if (!key) return null;
  const wert = key.trim();
  const jwtArtig = wert.startsWith('eyJ') && wert.split('.').length === 3;
  if (jwtArtig || wert.length > 200) {
    const funktion = name === 'TEXT_AI_API_KEY' ? 'Text-KI-Funktionen' : 'Foto-/KI-Funktionen';
    return `${name} sieht nicht wie ein Mistral-Plattform-API-Key aus ` +
      `(wirkt wie ein Login-Token) — ${funktion} werden mit 401 fehlschlagen. ` +
      `Bitte einen echten Plattform-API-Key von Mistral eintragen.`;
  }
  return null;
}

/** Mindestlänge für JWT_SECRET (F6). Das produktive Secret hat 64 Zeichen. */
export const JWT_SECRET_MIN_LAENGE = 32;

export interface Konfig {
  port: number;
  jwtSecret: string;
  /** Getrennter Schlüssel für die Garmin-Token-Verschlüsselung (F6).
   *  Optional: ohne ENCRYPTION_KEY gilt die bisherige Ableitung aus
   *  JWT_SECRET (siehe krypto.ts). */
  encryptionKey?: string | null;
  pg: { host: string; port: number; user: string; password: string; database: string };
  vision: { url: string; key: string | null; modell: string; timeoutMs?: number };
  routing?: { url: string; allowedHosts: string[]; timeoutMs: number };
  /** Strava-Anbindung (Paket 2): nur gesetzt, wenn alle drei
   *  STRAVA_*-Variablen vorliegen; sonst bleibt die Anbindung dormant
   *  (null) und alle Strava-Routen melden „nicht konfiguriert". */
  strava?: { clientId: string; clientSecret: string; callbackUrl: string } | null;
  textAi?: { url: string; key: string | null; modell: string; timeoutMs: number; allowedHosts: string[] };
  version: string;
  sha: string;
}

export function liesKonfig(): Konfig {
  const jwtSecret = requireEnv('JWT_SECRET');
  if (jwtSecret.length < JWT_SECRET_MIN_LAENGE) {
    throw new Error(
      `JWT_SECRET ist zu kurz (${jwtSecret.length} Zeichen). ` +
      `Mindestens ${JWT_SECRET_MIN_LAENGE} Zeichen sind nötig, ` +
      'z. B. `openssl rand -hex 32`. Server startet nicht.',
    );
  }
  const encryptionKey = process.env.ENCRYPTION_KEY?.trim() || null;
  const visionKey = process.env.VISION_API_KEY ? process.env.VISION_API_KEY.trim() : null;
  const visionWarnung = visionKeyWarnung(visionKey, 'VISION_API_KEY');
  if (visionWarnung) console.warn(`[konfig] ${visionWarnung}`);
  const textAiKeyRoh = process.env.TEXT_AI_API_KEY ? process.env.TEXT_AI_API_KEY.trim() : null;
  if (textAiKeyRoh) {
    const textAiWarnung = visionKeyWarnung(textAiKeyRoh, 'TEXT_AI_API_KEY');
    if (textAiWarnung) console.warn(`[konfig] ${textAiWarnung}`);
  }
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
  const stravaClientId = process.env.STRAVA_CLIENT_ID?.trim() || null;
  const stravaClientSecret = process.env.STRAVA_CLIENT_SECRET?.trim() || null;
  const stravaCallbackUrl = process.env.STRAVA_CALLBACK_URL?.trim() || null;
  return {
    port: Number(process.env.PORT ?? 3000),
    jwtSecret,
    encryptionKey,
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
      key: textAiKeyRoh ?? visionKey,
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
    strava: stravaClientId && stravaClientSecret && stravaCallbackUrl
      ? { clientId: stravaClientId, clientSecret: stravaClientSecret, callbackUrl: stravaCallbackUrl }
      : null,
    version: process.env.APP_VERSION ?? 'dev',
    sha: process.env.GIT_SHA ?? 'dev',
  };
}
