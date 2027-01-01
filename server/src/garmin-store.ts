import type { DbClient } from './db.js';
import { verschluesseln, entschluesseln } from './krypto.js';
import type { GarminEndpunktReport, LoginTag } from './garmin.js';

export async function tokensLaden(
  db: DbClient,
  userId: number,
  secret: string,
  encryptionKey?: string | null,
): Promise<string | null> {
  const r = await db.query(
    'SELECT tokens_enc FROM garmin_tokens WHERE user_id = $1',
    [userId],
  );
  const enc = r.rows[0]?.tokens_enc;
  if (typeof enc !== 'string') return null;
  try {
    return entschluesseln(enc, secret, encryptionKey);
  } catch {
    return null;
  }
}

export async function tokensSpeichern(
  db: DbClient,
  userId: number,
  tokens: string,
  secret: string,
  encryptionKey?: string | null,
): Promise<void> {
  const enc = verschluesseln(tokens, secret, encryptionKey);
  await db.query(
    `INSERT INTO garmin_tokens (user_id, tokens_enc, aktualisiert) VALUES ($1, $2, now())
     ON CONFLICT (user_id) DO UPDATE SET tokens_enc = $2, aktualisiert = now()`,
    [userId, enc],
  );
}

const tagesfelder: Array<keyof LoginTag> = [
  'datenBis', 'steps', 'distanceMeters', 'floors', 'activeCalories',
  'totalCalories', 'restingCalories', 'restingHr', 'minHr', 'maxHr',
  'stressAvg', 'stressMax', 'bodyBatteryMax', 'bodyBatteryMin', 'spo2Avg',
  'respiration', 'hrv', 'hrvStatus', 'vo2max', 'fitnessAge', 'readiness',
  'readinessLevel', 'trainingStatus', 'fitnessTrend',
];

const schlaffelder: Array<keyof LoginTag> = [
  'sleepSecs', 'sleepScore', 'sleepQuality', 'deepSecs', 'lightSecs',
  'remSecs', 'awakeSecs', 'sleepStress', 'sleepHr', 'spo2Night',
  'respirationNight',
];

/** Leere Teilabrufe löschen keine bereits vorhandenen Messwerte. */
export async function tagSpeichern(
  db: DbClient,
  userId: number,
  tag: LoginTag,
): Promise<void> {
  if (!tagesfelder.some((feld) => tag[feld] != null)) return;
  await db.query(
    `INSERT INTO garmin_tage (
       user_id, datum, daten_bis, schritte, distanz_m, etagen,
       kcal_aktiv, kcal_gesamt, kcal_ruhe, hf_ruhe, hf_min, hf_max,
       stress_avg, stress_max, body_battery_max, body_battery_min,
       spo2_tag, atem_tag, hrv, hrv_status, vo2max, fitness_alter,
       readiness, readiness_level, training_status, fitness_trend, aktualisiert
     ) VALUES (
       $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21,$22,$23,$24,$25,$26, now()
     )
     ON CONFLICT (user_id, datum) DO UPDATE SET
       daten_bis = COALESCE(EXCLUDED.daten_bis, garmin_tage.daten_bis),
       schritte = COALESCE(EXCLUDED.schritte, garmin_tage.schritte),
       distanz_m = COALESCE(EXCLUDED.distanz_m, garmin_tage.distanz_m),
       etagen = COALESCE(EXCLUDED.etagen, garmin_tage.etagen),
       kcal_aktiv = COALESCE(EXCLUDED.kcal_aktiv, garmin_tage.kcal_aktiv),
       kcal_gesamt = COALESCE(EXCLUDED.kcal_gesamt, garmin_tage.kcal_gesamt),
       kcal_ruhe = COALESCE(EXCLUDED.kcal_ruhe, garmin_tage.kcal_ruhe),
       hf_ruhe = COALESCE(EXCLUDED.hf_ruhe, garmin_tage.hf_ruhe),
       hf_min = COALESCE(EXCLUDED.hf_min, garmin_tage.hf_min),
       hf_max = COALESCE(EXCLUDED.hf_max, garmin_tage.hf_max),
       stress_avg = COALESCE(EXCLUDED.stress_avg, garmin_tage.stress_avg),
       stress_max = COALESCE(EXCLUDED.stress_max, garmin_tage.stress_max),
       body_battery_max = COALESCE(EXCLUDED.body_battery_max, garmin_tage.body_battery_max),
       body_battery_min = COALESCE(EXCLUDED.body_battery_min, garmin_tage.body_battery_min),
       spo2_tag = COALESCE(EXCLUDED.spo2_tag, garmin_tage.spo2_tag),
       atem_tag = COALESCE(EXCLUDED.atem_tag, garmin_tage.atem_tag),
       hrv = COALESCE(EXCLUDED.hrv, garmin_tage.hrv),
       hrv_status = COALESCE(EXCLUDED.hrv_status, garmin_tage.hrv_status),
       vo2max = COALESCE(EXCLUDED.vo2max, garmin_tage.vo2max),
       fitness_alter = COALESCE(EXCLUDED.fitness_alter, garmin_tage.fitness_alter),
       readiness = COALESCE(EXCLUDED.readiness, garmin_tage.readiness),
       readiness_level = COALESCE(EXCLUDED.readiness_level, garmin_tage.readiness_level),
       training_status = COALESCE(EXCLUDED.training_status, garmin_tage.training_status),
       fitness_trend = COALESCE(EXCLUDED.fitness_trend, garmin_tage.fitness_trend),
       aktualisiert = now()`,
    [
      userId, tag.date, tag.datenBis ?? null, tag.steps ?? null,
      tag.distanceMeters ?? null, tag.floors ?? null, tag.activeCalories ?? null,
      tag.totalCalories ?? null, tag.restingCalories ?? null, tag.restingHr ?? null,
      tag.minHr ?? null, tag.maxHr ?? null, tag.stressAvg ?? null,
      tag.stressMax ?? null, tag.bodyBatteryMax ?? null, tag.bodyBatteryMin ?? null,
      tag.spo2Avg ?? null, tag.respiration ?? null, tag.hrv ?? null,
      tag.hrvStatus ?? null, tag.vo2max ?? null, tag.fitnessAge ?? null,
      tag.readiness ?? null, tag.readinessLevel ?? null, tag.trainingStatus ?? null,
      tag.fitnessTrend ?? null,
    ],
  );
}

export async function schlafSpeichern(
  db: DbClient,
  userId: number,
  tag: LoginTag,
): Promise<void> {
  if (!schlaffelder.some((feld) => tag[feld] != null)) return;
  await db.query(
    `INSERT INTO garmin_schlaf (
       user_id, datum, dauer_s, score, qualitaet, tief_s, leicht_s, rem_s, wach_s,
       schlaf_stress, schlaf_hf, spo2_nacht, atem_nacht, aktualisiert
     ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13, now())
     ON CONFLICT (user_id, datum) DO UPDATE SET
       dauer_s = COALESCE(EXCLUDED.dauer_s, garmin_schlaf.dauer_s),
       score = COALESCE(EXCLUDED.score, garmin_schlaf.score),
       qualitaet = COALESCE(EXCLUDED.qualitaet, garmin_schlaf.qualitaet),
       tief_s = COALESCE(EXCLUDED.tief_s, garmin_schlaf.tief_s),
       leicht_s = COALESCE(EXCLUDED.leicht_s, garmin_schlaf.leicht_s),
       rem_s = COALESCE(EXCLUDED.rem_s, garmin_schlaf.rem_s),
       wach_s = COALESCE(EXCLUDED.wach_s, garmin_schlaf.wach_s),
       schlaf_stress = COALESCE(EXCLUDED.schlaf_stress, garmin_schlaf.schlaf_stress),
       schlaf_hf = COALESCE(EXCLUDED.schlaf_hf, garmin_schlaf.schlaf_hf),
       spo2_nacht = COALESCE(EXCLUDED.spo2_nacht, garmin_schlaf.spo2_nacht),
       atem_nacht = COALESCE(EXCLUDED.atem_nacht, garmin_schlaf.atem_nacht),
       aktualisiert = now()`,
    [
      userId, tag.date, tag.sleepSecs ?? null, tag.sleepScore ?? null,
      tag.sleepQuality ?? null, tag.deepSecs ?? null, tag.lightSecs ?? null,
      tag.remSecs ?? null, tag.awakeSecs ?? null, tag.sleepStress ?? null,
      tag.sleepHr ?? null, tag.spo2Night ?? null, tag.respirationNight ?? null,
    ],
  );
}

export type GarminAktivitaetSpeichern = {
  id: string;
  name?: string | null;
  typ?: string | null;
  startTs?: string | null;
  dauerS?: number | null;
  distanzM?: number | null;
  kcal?: number | null;
  hfAvg?: number | null;
  hfMax?: number | null;
  details?: Record<string, unknown> | null;
};

export async function aktivitaetSpeichern(
  db: DbClient,
  userId: number,
  aktivitaet: GarminAktivitaetSpeichern,
): Promise<void> {
  if (!aktivitaet.id) return;
  await db.query(
    `INSERT INTO garmin_aktivitaeten (
       user_id, garmin_id, name, typ, start_ts, dauer_s, distanz_m, kcal,
       hf_avg, hf_max, details, updated_at
     ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11::jsonb, now())
     ON CONFLICT (user_id, garmin_id) DO UPDATE SET
       name = COALESCE(EXCLUDED.name, garmin_aktivitaeten.name),
       typ = COALESCE(EXCLUDED.typ, garmin_aktivitaeten.typ),
       start_ts = COALESCE(EXCLUDED.start_ts, garmin_aktivitaeten.start_ts),
       dauer_s = COALESCE(EXCLUDED.dauer_s, garmin_aktivitaeten.dauer_s),
       distanz_m = COALESCE(EXCLUDED.distanz_m, garmin_aktivitaeten.distanz_m),
       kcal = COALESCE(EXCLUDED.kcal, garmin_aktivitaeten.kcal),
       hf_avg = COALESCE(EXCLUDED.hf_avg, garmin_aktivitaeten.hf_avg),
       hf_max = COALESCE(EXCLUDED.hf_max, garmin_aktivitaeten.hf_max),
       details = COALESCE(EXCLUDED.details, garmin_aktivitaeten.details),
       updated_at = now()`,
    [
      userId,
      aktivitaet.id,
      aktivitaet.name ?? null,
      aktivitaet.typ ?? null,
      aktivitaet.startTs ?? null,
      aktivitaet.dauerS ?? null,
      aktivitaet.distanzM ?? null,
      aktivitaet.kcal ?? null,
      aktivitaet.hfAvg ?? null,
      aktivitaet.hfMax ?? null,
      aktivitaet.details == null ? null : JSON.stringify(aktivitaet.details),
    ],
  );
}

export async function syncStatusSpeichern(
  db: DbClient,
  userId: number,
  berichte: GarminEndpunktReport[],
  fehler: string | null = null,
): Promise<void> {
  const begrenzt = berichte.slice(-120);
  const alleOk = fehler == null && begrenzt.every((bericht) => bericht.ok);
  await db.query(
    `INSERT INTO garmin_sync_status (user_id, last_run, last_success, report, fehler)
     VALUES ($1, now(), CASE WHEN $2 THEN now() ELSE NULL END, $3::jsonb, $4)
     ON CONFLICT (user_id) DO UPDATE SET
       last_run = now(),
       last_success = CASE WHEN $2 THEN now() ELSE garmin_sync_status.last_success END,
       report = $3::jsonb,
       fehler = $4`,
    [userId, alleOk, JSON.stringify(begrenzt), fehler],
  );
}
