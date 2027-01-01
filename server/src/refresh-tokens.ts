/**
 * Refresh-Tokens (F6): opak und kryptografisch zufällig (32 Byte). Der
 * Server speichert ausschließlich den SHA-256-Hash — ein Datenbank-Leak
 * gibt keine nutzbaren Tokens preis. Jeder Refresh rotiert: Das alte
 * Token wird widerrufen und ein neues ausgegeben. Ein bereits
 * widerrufenes Token erneut vorzulegen gilt als Wiederverwendung
 * (möglicher Diebstahl) und widerruft sicherheitshalber ALLE
 * Refresh-Tokens des Nutzers.
 */
import { createHash, randomBytes } from 'crypto';
import type { DbClient } from './db.js';

/** Refresh-Token-Laufzeit: 90 Tage. Die App muss sich damit nur selten
 *  vollständig neu anmelden, sobald sie den Refresh-Flow nutzt. */
export const REFRESH_TOKEN_TTL_MS = 90 * 24 * 60 * 60_000;

export function refreshTokenHash(token: string): string {
  return createHash('sha256').update(token).digest('hex');
}

type RefreshZeile = {
  id: number;
  user_id: number;
  ablauf: string | Date;
  widerrufen: boolean;
};

/** Stellt ein neues Refresh-Token aus und gibt den Klartext zurück. */
export async function refreshTokenAusstellen(
  db: DbClient,
  userId: number,
): Promise<string> {
  const token = randomBytes(32).toString('base64url');
  const ablauf = new Date(Date.now() + REFRESH_TOKEN_TTL_MS).toISOString();
  await db.query(
    `INSERT INTO refresh_tokens (user_id, token_hash, ablauf) VALUES ($1, $2, $3)`,
    [userId, refreshTokenHash(token), ablauf],
  );
  return token;
}

async function refreshZeileNachHash(
  db: DbClient,
  token: string,
): Promise<RefreshZeile | null> {
  const r = await db.query(
    `SELECT id, user_id, ablauf, widerrufen FROM refresh_tokens WHERE token_hash = $1`,
    [refreshTokenHash(token)],
  );
  return (r.rows[0] as RefreshZeile | undefined) ?? null;
}

/** Widerruft ein einzelnes Refresh-Token (Logout). Unbekannte Tokens sind
 *  kein Fehler — der Endpunkt darf kein Existenz-Orakel sein. */
export async function refreshTokenWiderrufen(
  db: DbClient,
  token: string,
): Promise<void> {
  const zeile = await refreshZeileNachHash(db, token);
  if (zeile) {
    await db.query(
      `UPDATE refresh_tokens SET widerrufen = true WHERE id = $1`,
      [zeile.id],
    );
  }
}

/** Widerruft alle Refresh-Tokens eines Nutzers (Passwortwechsel, Reuse). */
export async function refreshTokensAlleWiderrufen(
  db: DbClient,
  userId: number,
): Promise<void> {
  await db.query(
    `UPDATE refresh_tokens SET widerrufen = true WHERE user_id = $1`,
    [userId],
  );
}

export type RefreshErgebnis =
  | { status: 'ok'; userId: number; neuesToken: string }
  | { status: 'ungueltig' }
  | { status: 'wiederverwendet'; userId: number };

/**
 * Rotiert ein Refresh-Token: gültiges Token → widerrufen + neues Token.
 * Bereits widerrufenes Token → Wiederverwendung, alle Tokens des Nutzers
 * werden widerrufen. Abgelaufenes/unbekanntes Token → ungültig.
 */
export async function refreshTokenRotieren(
  db: DbClient,
  token: string,
): Promise<RefreshErgebnis> {
  const zeile = await refreshZeileNachHash(db, token);
  if (!zeile) return { status: 'ungueltig' };
  if (zeile.widerrufen) {
    await refreshTokensAlleWiderrufen(db, zeile.user_id);
    return { status: 'wiederverwendet', userId: zeile.user_id };
  }
  const ablaufMs = zeile.ablauf instanceof Date
    ? zeile.ablauf.getTime()
    : Date.parse(String(zeile.ablauf));
  if (!Number.isFinite(ablaufMs) || ablaufMs < Date.now()) {
    await db.query(
      `UPDATE refresh_tokens SET widerrufen = true WHERE id = $1`,
      [zeile.id],
    );
    return { status: 'ungueltig' };
  }
  await db.query(
    `UPDATE refresh_tokens SET widerrufen = true WHERE id = $1`,
    [zeile.id],
  );
  const neuesToken = await refreshTokenAusstellen(db, zeile.user_id);
  return { status: 'ok', userId: zeile.user_id, neuesToken };
}
