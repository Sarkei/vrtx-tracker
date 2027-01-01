/**
 * F4: Sync-Pull und Konto-Export (Server-Hälfte).
 *
 * - GET /api/sync/pull?seit=<ISO> liefert alle eigenen Datensätze, deren
 *   Änderungszeitpunkt (je Tabelle `updated_at`, ersatzweise `created_at`
 *   bzw. `aktualisiert`/`last_run`/`erstellt`) strikt nach `seit` liegt.
 *   Ohne `seit` kommt der vollständige Stand. Gelöschte Datensätze
 *   (`deleted_at` gesetzt) werden NICHT herausgefiltert, und die
 *   `sync_tombstones` liegen als eigene Gruppe bei — nur so kann ein
 *   zweites Gerät Löschungen nachvollziehen (vgl. F7 in sync-konflikt.ts).
 *   Kindzeilen hängen an ihren Eltern (Sätze an Sessions, Übungen/Items
 *   an Vorlagen), wie es auch die Push-Endpunkte strukturieren.
 *   Die Antwort trägt die Serverzeit als neuen `seit`-Wert; sie wird VOR
 *   den Abfragen festgehalten, damit Änderungen während des Pulls beim
 *   nächsten Pull sicher noch einmal kommen statt verloren zu gehen.
 * - GET /api/konto/export liefert denselben vollständigen Stand plus
 *   Kontostammdaten — aber ohne `passwort_hash` und ohne Garmin-Tokens:
 *   Von `garmin_tokens` wird nur vermerkt, ob eine Verknüpfung existiert.
 *
 * Alle Tabellen-/Spaltennamen unten sind feste Konstanten aus diesem
 * Modul (keine Nutzereingabe), die SQL-Interpolation ist damit sicher.
 * Nutzerbindung läuft ausnahmslos über `user_id = $1` aus dem JWT.
 */
import type { Express, RequestHandler } from 'express';
import type { DbClient } from './db.js';
import { asyncRoute } from './auth.js';

type Zeile = Record<string, unknown>;

type TabellenSpec = {
  /** Schlüssel in der Antwort (`daten.<schluessel>`). */
  schluessel: string;
  tabelle: string;
  /** SQL-Ausdruck für den Änderungszeitpunkt der Zeile. */
  zeit: string;
  /** Kindtabelle, deren Zeilen unter `kindSchluessel` an jede Zeile kommen. */
  kind?: { tabelle: string; fk: string; schluessel: string };
};

/** Sync-relevante Entitäten des Pulls, in Push-Gruppierung. */
const PULL_TABELLEN: TabellenSpec[] = [
  { schluessel: 'sessions', tabelle: 'trainings_sess', zeit: 'COALESCE(updated_at, created_at)', kind: { tabelle: 'trainings_saetze', fk: 'sess_id', schluessel: 'saetze' } },
  { schluessel: 'cardio', tabelle: 'cardio_aktivitaeten', zeit: 'COALESCE(updated_at, created_at)' },
  { schluessel: 'tagebuch', tabelle: 'tagebuch', zeit: 'COALESCE(updated_at, created_at)' },
  { schluessel: 'lebensmittel', tabelle: 'eigene_lebensmittel', zeit: 'COALESCE(updated_at, created_at)' },
  { schluessel: 'trainingsvorlagen', tabelle: 'training_vorlagen', zeit: 'COALESCE(updated_at, created_at)', kind: { tabelle: 'training_vorlagen_uebungen', fk: 'vorlage_id', schluessel: 'uebungen' } },
  { schluessel: 'mahlzeitenvorlagen', tabelle: 'mahlzeiten_vorlagen', zeit: 'COALESCE(updated_at, created_at)', kind: { tabelle: 'mahlzeiten_vorlagen_items', fk: 'vorlage_id', schluessel: 'items' } },
  { schluessel: 'tagesvorlagen', tabelle: 'tages_vorlagen', zeit: 'COALESCE(updated_at, created_at)', kind: { tabelle: 'tages_vorlagen_items', fk: 'vorlage_id', schluessel: 'items' } },
  { schluessel: 'supplements', tabelle: 'supplements', zeit: 'updated_at' },
  { schluessel: 'supplementLogs', tabelle: 'supplement_logs', zeit: 'updated_at' },
  { schluessel: 'koerper', tabelle: 'koerper', zeit: 'aktualisiert' },
  { schluessel: 'koerperUmfaenge', tabelle: 'koerper_umfaenge', zeit: 'updated_at' },
  { schluessel: 'verletzungen', tabelle: 'verletzungen', zeit: 'updated_at' },
  { schluessel: 'cardioPlaene', tabelle: 'cardio_plaene', zeit: 'COALESCE(updated_at, created_at)' },
  { schluessel: 'cardioRouten', tabelle: 'cardio_routen', zeit: 'COALESCE(updated_at, created_at)' },
  { schluessel: 'readinessChecks', tabelle: 'readiness_checks', zeit: 'COALESCE(updated_at, created_at)' },
  { schluessel: 'garminTage', tabelle: 'garmin_tage', zeit: 'aktualisiert' },
  { schluessel: 'garminSchlaf', tabelle: 'garmin_schlaf', zeit: 'aktualisiert' },
  { schluessel: 'garminAktivitaeten', tabelle: 'garmin_aktivitaeten', zeit: 'updated_at' },
];

/** Nur im Export zusätzlich enthalten (keine Sync-Entitäten). */
const EXPORT_TABELLEN: TabellenSpec[] = [
  { schluessel: 'garminSyncStatus', tabelle: 'garmin_sync_status', zeit: 'last_run' },
  { schluessel: 'garminWriteJobs', tabelle: 'garmin_write_jobs', zeit: 'erstellt' },
];

/** Geheimnisse, die weder Pull noch Export je verlassen dürfen. */
const GEHEIME_SPALTEN = new Set(['passwort_hash', 'tokens_enc']);

function zeileSaubern(zeile: Zeile): Zeile {
  const sauber: Zeile = {};
  for (const [spalte, wert] of Object.entries(zeile)) {
    if (!GEHEIME_SPALTEN.has(spalte)) sauber[spalte] = wert;
  }
  return sauber;
}

async function ladeTabelle(
  db: DbClient,
  spec: TabellenSpec,
  userId: number,
  seitIso: string | null,
): Promise<Zeile[]> {
  const r = await db.query(
    `SELECT * FROM ${spec.tabelle}
     WHERE user_id = $1 AND ($2::timestamptz IS NULL OR ${spec.zeit} > $2)`,
    [userId, seitIso],
  );
  const zeilen = r.rows.map((z) => zeileSaubern(z as Zeile));
  if (spec.kind) {
    for (const zeile of zeilen) {
      const kinder = await db.query(
        `SELECT * FROM ${spec.kind.tabelle} WHERE ${spec.kind.fk} = $1`,
        [zeile.id],
      );
      zeile[spec.kind.schluessel] = kinder.rows.map((z) => zeileSaubern(z as Zeile));
    }
  }
  return zeilen;
}

async function ladeTombstones(
  db: DbClient,
  userId: number,
  seitIso: string | null,
): Promise<Zeile[]> {
  const r = await db.query(
    `SELECT * FROM sync_tombstones
     WHERE user_id = $1 AND ($2::timestamptz IS NULL OR deleted_at > $2)`,
    [userId, seitIso],
  );
  return r.rows.map((z) => zeileSaubern(z as Zeile));
}

async function ladeDaten(
  db: DbClient,
  userId: number,
  seitIso: string | null,
  mitExportTabellen: boolean,
): Promise<Record<string, Zeile[]>> {
  const specs = mitExportTabellen ? [...PULL_TABELLEN, ...EXPORT_TABELLEN] : PULL_TABELLEN;
  const daten: Record<string, Zeile[]> = {};
  for (const spec of specs) {
    daten[spec.schluessel] = await ladeTabelle(db, spec, userId, seitIso);
  }
  daten.tombstones = await ladeTombstones(db, userId, seitIso);
  return daten;
}

export function registrierePullUndExport(args: {
  app: Express;
  db: DbClient;
  auth: RequestHandler;
}): void {
  const { app, db, auth } = args;

  app.get('/api/sync/pull', auth, asyncRoute(async (req, res) => {
    const userId = req.userId ?? 0;
    const seitRoh = typeof req.query.seit === 'string' ? req.query.seit.trim() : '';
    let seitIso: string | null = null;
    if (seitRoh) {
      const ms = Date.parse(seitRoh);
      if (!Number.isFinite(ms)) {
        res.status(400).json({ fehler: 'seit muss ein ISO-Zeitstempel sein.' });
        return;
      }
      seitIso = new Date(ms).toISOString();
    }
    // Serverzeit vor den Abfragen fixieren (siehe Modulkopf).
    const serverZeit = new Date().toISOString();
    const daten = await ladeDaten(db, userId, seitIso, false);
    res.status(200).json({
      status: 'ok',
      serverZeit,
      seit: serverZeit,
      angefragtSeit: seitIso,
      daten,
    });
  }));

  app.get('/api/konto/export', auth, asyncRoute(async (req, res) => {
    const userId = req.userId ?? 0;
    const exportZeit = new Date().toISOString();
    const userR = await db.query(
      `SELECT id, email, auth_provider, display_name, onboarding_completed,
              onboarding_version, profile_json, garmin_email, created_at
       FROM users WHERE id = $1`,
      [userId],
    );
    const user = userR.rows[0] as Zeile | undefined;
    if (!user) {
      res.status(404).json({ fehler: 'Benutzerkonto nicht gefunden.' });
      return;
    }
    // Nur die Existenz der Verknüpfung exportieren, nie das Token selbst.
    const tokenR = await db.query(
      'SELECT user_id, aktualisiert FROM garmin_tokens WHERE user_id = $1',
      [userId],
    );
    const garminToken = tokenR.rows[0] as Zeile | undefined;
    const daten = await ladeDaten(db, userId, null, true);
    const dateiTag = exportZeit.slice(0, 10);
    res.setHeader('Content-Disposition', `attachment; filename="vrtx-export-${dateiTag}.json"`);
    res.status(200).json({
      format: 'vrtx-konto-export',
      version: 1,
      exportiertAm: exportZeit,
      konto: {
        ...zeileSaubern(user),
        garminVerbunden: garminToken != null,
        garminTokensAktualisiert: garminToken?.aktualisiert ?? null,
      },
      daten,
    });
  }));
}
