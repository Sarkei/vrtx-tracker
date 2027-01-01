/**
 * Eigener HS256-JWT, bewusst ohne jsonwebtoken-Abhängigkeit.
 * Signatur und Ablaufzeit werden beim Prüfen strikt validiert.
 */
import { createHmac, timingSafeEqual } from 'crypto';

export interface JwtPayload {
  sub: number;
  iat: number;
  exp: number;
  /** Token-Version des Nutzers zum Ausstellungszeitpunkt (F6). Tokens ohne
   *  dieses Feld (Bestand vor F6) zählen als Version 0. */
  tv: number;
}

/**
 * Access-Token-Laufzeit: 7 Tage (F6-Entscheidung).
 *
 * Begründung: Die App (lib/data/api.dart, lib/state/settings.dart) speichert
 * genau ein Access-Token im Secure Storage und kennt KEINEN Refresh-Flow —
 * es gibt weder einen Refresh-Aufruf noch eine 401-Behandlung mit Erneuerung.
 * Eine kurze Laufzeit (z. B. 24 h) würde Tim daher ohne Erneuerungspfad
 * ausloggen. 7 Tage halbiert das bisherige 30-Tage-Fenster deutlich, ohne
 * die App zu brechen. Der Refresh-Endpunkt (POST /api/auth/refresh) und die
 * Token-Version sind serverseitig bereit; sobald die App den Refresh-Flow
 * nutzt, kann die Laufzeit auf 24 h oder weniger sinken.
 */
export const ACCESS_TOKEN_TTL_SEK = 60 * 60 * 24 * 7;

const b64url = (daten: Buffer | string): string =>
  Buffer.from(daten).toString('base64url');

export function jwtSign(
  sub: number,
  secret: string,
  gueltigSek = ACCESS_TOKEN_TTL_SEK,
  tokenVersion = 0,
): string {
  const jetzt = Math.floor(Date.now() / 1000);
  const kopf = b64url(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const last = b64url(JSON.stringify({ sub, iat: jetzt, exp: jetzt + gueltigSek, tv: tokenVersion }));
  const sig = createHmac('sha256', secret).update(`${kopf}.${last}`).digest('base64url');
  return `${kopf}.${last}.${sig}`;
}

export function jwtVerify(token: string, secret: string): JwtPayload | null {
  const teile = String(token).split('.');
  if (teile.length !== 3) return null;
  const [kopf, last, sig] = teile;
  if (!kopf || !last || !sig) return null;
  const erwartet = createHmac('sha256', secret).update(`${kopf}.${last}`).digest();
  let gegeben: Buffer;
  try {
    gegeben = Buffer.from(sig, 'base64url');
  } catch {
    return null;
  }
  if (gegeben.length !== erwartet.length || !timingSafeEqual(gegeben, erwartet)) return null;
  try {
    const payload = JSON.parse(Buffer.from(last, 'base64url').toString('utf8')) as Partial<JwtPayload>;
    if (typeof payload.sub !== 'number' || typeof payload.exp !== 'number') return null;
    if (payload.exp < Math.floor(Date.now() / 1000)) return null;
    return {
      sub: payload.sub,
      iat: payload.iat ?? 0,
      exp: payload.exp,
      tv: typeof payload.tv === 'number' ? payload.tv : 0,
    };
  } catch {
    return null;
  }
}
