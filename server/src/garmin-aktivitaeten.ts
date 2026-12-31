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

export function gueltigeGarminAktivitaetenId(wert: unknown): string | null {
  const id = String(wert ?? '').trim();
  return /^[A-Za-z0-9_-]{1,128}$/.test(id) ? id : null;
}

/**
 * Liest ausschließlich den bereits synchronisierten Bestand des angemeldeten
 * Nutzers. Diese Funktion ruft niemals Garmin auf und erzeugt keine Live-Werte.
 */
export async function garminAktivitaetDetailsLaden(
  db: DbClient,
  userId: number,
  id: string,
): Promise<Record<string, unknown> | null> {
  const ergebnis = await db.query(
    `SELECT a.*,
            s.last_run AS sync_last_run,
            s.last_success AS sync_last_success,
            s.fehler AS sync_fehler,
            s.report AS sync_report
       FROM garmin_aktivitaeten a
       LEFT JOIN garmin_sync_status s ON s.user_id = a.user_id
      WHERE a.user_id = $1 AND a.garmin_id = $2`,
    [userId, id],
  );
  const row = ergebnis.rows[0] as Record<string, unknown> | undefined;
  if (!row) return null;
  const details = row.details && typeof row.details === 'object' && !Array.isArray(row.details)
    ? row.details as Record<string, unknown>
    : null;
  const samples = details?.activitySamples ?? details?.samples ?? details?.heartRate ?? null;
  const report = Array.isArray(row.sync_report) ? row.sync_report.slice(-20) : [];
  return {
    aktivitaet: row,
    details,
    samples,
    datenStand: row.updated_at ?? null,
    sync: {
      lastRun: row.sync_last_run ?? null,
      lastSuccess: row.sync_last_success ?? null,
      fehler: row.sync_fehler ?? null,
      letzteBerichte: report,
    },
    quelle: 'Gespeicherter Garmin-Stand',
    live: false,
  };
}
