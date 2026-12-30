import type { DbClient } from './db.js';

export function normalisiereAktivitaetenTage(wert: unknown): number {
  if (typeof wert !== 'string' && typeof wert !== 'number') return 30;
  if (typeof wert === 'string' && !wert.trim()) return 30;
  const zahl = Number(wert);
  if (!Number.isFinite(zahl)) return 30;
  return Math.min(365, Math.max(1, Math.trunc(zahl)));
}

export async function garminAktivitaetenLaden(
  db: DbClient,
  userId: number,
  tageRoh: unknown,
): Promise<{ aktivitaeten: any[]; fensterTage: number }> {
  const tage = normalisiereAktivitaetenTage(tageRoh);
  const ergebnis = await db.query(
    `SELECT * FROM garmin_aktivitaeten WHERE user_id = $1
       AND start_ts >= CURRENT_DATE - CAST($2 AS integer)
       ORDER BY start_ts DESC LIMIT 200`,
    [userId, tage],
  );
  return { aktivitaeten: ergebnis.rows, fensterTage: tage };
}
