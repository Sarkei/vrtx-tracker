/**
 * Zentrale Sync-Konfliktregel (F7) für alle client_id-basierten Sync-Upserts
 * in server.ts (Legacy-Sync), sync-v2.ts und sync-21.ts.
 *
 * Regel (Last-Write-Wins nur für den wirklich neueren Stand):
 * 1. Ein eingehendes Update gewinnt nur, wenn sein updated_at STRIKT NEUER
 *    ist als das updated_at des vorhandenen Datensatzes. Ein älterer oder
 *    gleich alter Push eines zweiten Geräts darf den Bestand nicht
 *    überschreiben.
 * 2. Tombstone-Abgleich: Existiert in sync_tombstones ein Eintrag für
 *    (user_id, entity_type, entity_id) mit deleted_at >= eingehendem
 *    updated_at, bleibt der Datensatz gelöscht — der Push belebt ihn NICHT
 *    wieder. Erst ein echt neuerer Push (updated_at > Tombstone-Zeit)
 *    darf gewinnen und den Datensatz wiederbeleben.
 * 3. Trägt der vorhandene Datensatz ein deleted_at (Löschung ohne separaten
 *    Tombstone-Eintrag), gilt dieselbe Regel gegenüber deleted_at.
 * 4. Ohne eingehendes updated_at kann der Push seine Neuheit nicht beweisen:
 *    Gegenüber einem Tombstone verliert er; ohne Tombstone gilt das bisherige
 *    Verhalten (Serverzeit, COALESCE(updated_at, now()) im Upsert).
 *
 * Umsetzung zweistufig, damit die Regel in Tests mit der Fake-DB abbildbar
 * ist und in Postgres trotzdem atomar gilt:
 * - `pruefeSyncKonflikt` vergleicht VOR dem Upsert (in sync-v2/sync-21
 *   innerhalb derselben Transaktion) und überspringt Verlierer komplett —
 *   inklusive Kindzeilen und Zähler.
 * - Zusätzlich trägt jeder Upsert eine SQL-WHERE-Bedingung
 *   `(<tabelle>.updated_at IS NULL OR EXCLUDED.updated_at > <tabelle>.updated_at)`,
 *   die den updated_at-Vergleich in Postgres atomar am Schreibvorgang selbst
 *   durchsetzt (Schutz gegen parallele Pushes zwischen Abgleich und Upsert).
 */
import type { DbClient } from './db.js';

/** Tabellen mit (user_id, client_id)-Konfliktziel und updated_at/deleted_at. */
export type SyncTabelle =
  | 'trainings_sess'
  | 'cardio_aktivitaeten'
  | 'tagebuch'
  | 'training_vorlagen'
  | 'mahlzeiten_vorlagen'
  | 'tages_vorlagen'
  | 'cardio_plaene'
  | 'cardio_routen'
  | 'readiness_checks';

export type SyncKonfliktErgebnis = 'speichern' | 'bestand-neuer' | 'tombstone';

/** Wandelt pg-Zeitwerte (Date, ISO-Text, Zahl) in Millisekunden; sonst null. */
export function zeitInMs(wert: unknown): number | null {
  if (wert == null) return null;
  if (wert instanceof Date) {
    const ms = wert.getTime();
    return Number.isFinite(ms) ? ms : null;
  }
  if (typeof wert === 'number') return Number.isFinite(wert) ? wert : null;
  if (typeof wert === 'string') {
    const ms = Date.parse(wert);
    return Number.isFinite(ms) ? ms : null;
  }
  return null;
}

/**
 * Reine Konfliktentscheidung (einzeln testbar, ohne DB).
 * Alle Zeiten in Millisekunden; null = kein Wert vorhanden.
 */
export function entscheideSyncKonflikt(args: {
  eingehendMs: number | null;
  bestandUpdatedMs: number | null;
  bestandDeletedMs: number | null;
  tombstoneMs: number | null;
}): SyncKonfliktErgebnis {
  const { eingehendMs, bestandUpdatedMs, bestandDeletedMs, tombstoneMs } = args;
  // Regel 2: Tombstone gewinnt gegen jeden Push, der nicht echt neuer ist.
  if (tombstoneMs != null && (eingehendMs == null || eingehendMs <= tombstoneMs)) {
    return 'tombstone';
  }
  // Regel 3: Gelöschter Bestand wird nur von einem echt neueren Push belebt.
  if (bestandDeletedMs != null && eingehendMs != null && eingehendMs <= bestandDeletedMs) {
    return 'tombstone';
  }
  // Regel 1: Nur ein strikt neueres updated_at schlägt den Bestand.
  if (bestandUpdatedMs != null && eingehendMs != null && eingehendMs <= bestandUpdatedMs) {
    return 'bestand-neuer';
  }
  return 'speichern';
}

/**
 * Liest Bestand und Tombstone für eine Entität und wendet die zentrale
 * Konfliktregel an. `tabelle` kommt nur aus der festen SyncTabelle-Union
 * (kein Nutzereingabe-Wert), die Interpolation ist damit sicher.
 */
export async function pruefeSyncKonflikt(
  db: DbClient,
  args: {
    tabelle: SyncTabelle;
    entityType: string;
    userId: number | undefined;
    clientId: string;
    updatedIso: string | null;
  },
): Promise<SyncKonfliktErgebnis> {
  const tombstone = await db.query(
    `SELECT deleted_at FROM sync_tombstones
     WHERE user_id = $1 AND entity_type = $2 AND entity_id = $3`,
    [args.userId, args.entityType, args.clientId],
  );
  const bestand = await db.query(
    `SELECT updated_at, deleted_at FROM ${args.tabelle}
     WHERE user_id = $1 AND client_id = $2`,
    [args.userId, args.clientId],
  );
  const zeile = bestand.rows[0] as
    | { updated_at?: unknown; deleted_at?: unknown }
    | undefined;
  return entscheideSyncKonflikt({
    eingehendMs: zeitInMs(args.updatedIso),
    bestandUpdatedMs: zeitInMs(zeile?.updated_at),
    bestandDeletedMs: zeitInMs(zeile?.deleted_at),
    tombstoneMs: zeitInMs(tombstone.rows[0]?.deleted_at),
  });
}
