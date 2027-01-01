/**
 * Garmin Write-Back: schreibt von VRTX erfasste Daten zurück an Garmin
 * Connect. Aufträge landen in einer persistenten Queue (garmin_write_jobs)
 * und werden im Hintergrundtakt oder auf manuellen Auftrag abgearbeitet.
 * Connect+-Methoden (z. B. quickAddFood) scheitern ohne Abo mit 403 und werden
 * als 'nicht_verfuegbar' geführt, nicht als Fehler neu versucht.
 */
import { Garmin, type GarminClient } from 'garminconnect-js';
import type { Konfig } from './config.js';
import type { DbClient } from './db.js';
import { entschluesseln } from './krypto.js';
import { clientAusTokens, garminFehlerKurz } from './garmin.js';
import { tokensSpeichern } from './garmin-store.js';

export type WriteJobTyp =
  | 'weigh_in'
  | 'body_composition'
  | 'hydration'
  | 'strength_activity'
  | 'cardio_activity'
  | 'nutrition';

const MAX_VERSUCHE = 5;
const NICHT_VERFUEGBAR = /403|forbidden|connect.?plus/i;

const CARDIO_KEY: Record<string, string> = {
  laufen: 'RUNNING',
  radfahren: 'CYCLING',
  wandern: 'HIKING',
};

const MAHLZEIT_KEY: Record<string, string> = {
  fruehstueck: 'BREAKFAST',
  mittag: 'LUNCH',
  abend: 'DINNER',
  snack: 'SNACKS',
};

function nummer(v: unknown): number | undefined {
  if (typeof v === 'number' && Number.isFinite(v) && v >= 0) return v;
  return undefined;
}

function startzeit(iso: unknown): string {
  const d = typeof iso === 'string' && iso.trim() !== '' ? new Date(iso) : new Date();
  const pad = (n: number, laenge = 2): string => String(n).padStart(laenge, '0');
  return (
    d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()) +
    'T' + pad(d.getHours()) + ':' + pad(d.getMinutes()) + ':' + pad(d.getSeconds()) +
    '.' + pad(d.getMilliseconds(), 3)
  );
}

/** Auftrag einreihen; erledigte Aufträge werden bei geändertem Payload neu geöffnet. */
export async function jobEinreihen(
  db: DbClient,
  userId: number | undefined,
  typ: WriteJobTyp,
  dedupId: string,
  payload: Record<string, unknown>,
): Promise<void> {
  if (userId === undefined) return;
  await db.query(
    'INSERT INTO garmin_write_jobs (user_id, typ, dedup_id, payload, status) ' +
    "VALUES ($1,$2,$3,$4::jsonb,'offen') " +
    'ON CONFLICT (user_id, typ, dedup_id) DO UPDATE SET ' +
    'payload = EXCLUDED.payload, ' +
    "status = CASE WHEN garmin_write_jobs.status = 'erledigt' " +
    'AND EXCLUDED.payload::text IS DISTINCT FROM garmin_write_jobs.payload::text ' +
    "THEN 'offen' ELSE garmin_write_jobs.status END, " +
    "versuche = CASE WHEN garmin_write_jobs.status = 'erledigt' " +
    'AND EXCLUDED.payload::text IS DISTINCT FROM garmin_write_jobs.payload::text ' +
    'THEN 0 ELSE garmin_write_jobs.versuche END, ' +
    'fehler = NULL',
    [userId, typ, dedupId, JSON.stringify(payload)],
  );
}

async function fuehreAus(dienst: Garmin, typ: WriteJobTyp, p: Record<string, unknown>): Promise<void> {
  if (typ === 'weigh_in') {
    const gewicht = nummer(p.gewichtKg);
    if (gewicht === undefined) throw new Error('Gewicht fehlt im Auftrag.');
    await dienst.addWeighIn(gewicht, 'kg', typeof p.datum === 'string' ? new Date(p.datum + 'T12:00:00') : undefined);
    return;
  }
  if (typ === 'hydration') {
    const ml = nummer(p.wasserMl);
    if (ml === undefined) throw new Error('Wassermenge fehlt im Auftrag.');
    await dienst.addHydrationData(ml, typeof p.datum === 'string' ? new Date(p.datum + 'T12:00:00') : undefined);
    return;
  }
  if (typ === 'body_composition') {
    const gewicht = nummer(p.gewichtKg);
    const kfa = nummer(p.kfaProzent);
    if (gewicht === undefined) throw new Error('Gewicht fehlt im Auftrag.');
    const extra: Record<string, number> = {};
    if (kfa !== undefined) extra.percentFat = kfa;
    await dienst.addBodyComposition(gewicht, extra);
    return;
  }
  if (typ === 'cardio_activity') {
    await dienst.createManualActivity(
      startzeit(p.startIso),
      'Europe/Berlin',
      CARDIO_KEY[String(p.typ ?? '')] ?? 'OTHER',
      nummer(p.distanzKm) ?? 0,
      nummer(p.dauerMin) ?? 0,
      String(p.name ?? 'Cardio'),
    );
    return;
  }
  if (typ === 'strength_activity') {
    /* Sets folgen später über setActivityExerciseSets, nachdem die rohe Struktur
       einer echten Aktivität ausgelesen wurde. */
    await dienst.createManualActivity(
      startzeit(p.startIso),
      'Europe/Berlin',
      'STRENGTH_TRAINING',
      0,
      nummer(p.dauerMin) ?? 0,
      String(p.name ?? 'Krafttraining'),
    );
    return;
  }
  if (typ === 'nutrition') {
    await dienst.quickAddFood({
      date: String(p.datum),
      meal: (MAHLZEIT_KEY[String(p.mahlzeit ?? '')] ?? 'SNACKS') as 'BREAKFAST' | 'LUNCH' | 'DINNER' | 'SNACKS',
      name: String(p.name ?? 'Eintrag'),
      calories: nummer(p.kcal) ?? 0,
      carbs: nummer(p.kohlenhydrate) ?? 0,
      protein: nummer(p.eiweiss) ?? 0,
      fat: nummer(p.fett) ?? 0,
    });
    return;
  }
  throw new Error('Unbekannter Auftrags-Typ: ' + typ);
}

export async function verarbeiteUserJobs(
  konfig: Konfig,
  db: DbClient,
  userId: number | undefined,
): Promise<{ verarbeitet: number; fehler: number; nichtVerfuegbar: number }> {
  const t = await db.query('SELECT tokens_enc FROM garmin_tokens WHERE user_id = $1', [userId]);
  if (userId === undefined) return { verarbeitet: 0, fehler: 0, nichtVerfuegbar: 0 };
  const enc = (t.rows[0] as { tokens_enc?: string } | undefined)?.tokens_enc;
  if (typeof enc !== 'string') return { verarbeitet: 0, fehler: 0, nichtVerfuegbar: 0 };
  let tokensJson = entschluesseln(enc, konfig.jwtSecret, konfig.encryptionKey);
  const client = clientAusTokens(tokensJson);
  const dienst = new Garmin(client);
  const jobs = await db.query(
    'SELECT id, typ, payload FROM garmin_write_jobs ' +
    "WHERE user_id = $1 AND status = 'offen' AND versuche < $2 ORDER BY id LIMIT 25",
    [userId, MAX_VERSUCHE],
  );
  let verarbeitet = 0;
  let fehler = 0;
  let nichtVerfuegbar = 0;
  for (const job of jobs.rows as Array<{ id: number; typ: WriteJobTyp; payload: Record<string, unknown> }>) {
    try {
      await fuehreAus(dienst, job.typ, job.payload ?? {});
      await db.query(
        "UPDATE garmin_write_jobs SET status = 'erledigt', erledigt = now(), fehler = NULL WHERE id = $1",
        [job.id],
      );
      verarbeitet += 1;
    } catch (e) {
      const meldung = garminFehlerKurz(e);
      if (NICHT_VERFUEGBAR.test(meldung)) {
        await db.query(
          "UPDATE garmin_write_jobs SET status = 'nicht_verfuegbar', fehler = $2 WHERE id = $1",
          [job.id, meldung],
        );
        nichtVerfuegbar += 1;
      } else {
        await db.query(
          'UPDATE garmin_write_jobs SET versuche = versuche + 1, fehler = $2, ' +
          "status = CASE WHEN versuche + 1 >= $3 THEN 'fehlgeschlagen' ELSE 'offen' END " +
          'WHERE id = $1',
          [job.id, meldung, MAX_VERSUCHE],
        );
        fehler += 1;
      }
    }
  }
  const neu = client.getTokens();
  if (neu) {
    const json = JSON.stringify(neu);
    if (json !== tokensJson) await tokensSpeichern(db, userId, json, konfig.jwtSecret, konfig.encryptionKey);
  }
  return { verarbeitet, fehler, nichtVerfuegbar };
}

export async function writebackUebersicht(db: DbClient, userId: number | undefined): Promise<Record<string, unknown>> {
  if (userId === undefined) return { jobs: [], letzteFehler: [] };
  const jobs = await db.query(
    'SELECT typ, status, count(*)::int AS anzahl FROM garmin_write_jobs ' +
    'WHERE user_id = $1 GROUP BY typ, status ORDER BY typ, status',
    [userId],
  );
  const fehler = await db.query(
    'SELECT typ, fehler, erledigt FROM garmin_write_jobs ' +
    'WHERE user_id = $1 AND fehler IS NOT NULL ORDER BY id DESC LIMIT 5',
    [userId],
  );
  return { jobs: jobs.rows, letzteFehler: fehler.rows };
}
