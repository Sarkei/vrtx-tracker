/**
 * Hintergrundzeitplan: Heutige Garmin-Daten alle 15 Minuten, gestriger Tag
 * alle zwei Stunden (Endwerte), readiness einmal am Morgen. Ohne gültige
 * Tokens wird nie neu angemeldet (Regel aus dem Bestandsprojekt).
 */
import type { Konfig } from './config.js';
import type { DbClient } from './db.js';
import { entschluesseln } from './krypto.js';
import { tagVoll } from './garmin.js';

function ymdHeute(): string {
  return new Date().toLocaleDateString('sv-SE', { timeZone: 'Europe/Berlin' });
}

function ymdGestern(): string {
  const d = new Date();
  d.setDate(d.getDate() - 1);
  return d.toLocaleDateString('sv-SE', { timeZone: 'Europe/Berlin' });
}

let laufend = false;

export async function tick(konfig: Konfig, db: DbClient): Promise<{ nutzer: number; fehler: number }> {
  if (laufend) return { nutzer: 0, fehler: 0 };
  laufend = true;
  let fehler = 0;
  let nutzer = 0;
  try {
    const r = await db.query('SELECT user_id, tokens_enc FROM garmin_tokens');
    for (const zeile of r.rows as Array<{ user_id: number; tokens_enc: string }>) {
      nutzer += 1;
      try {
        const tokens = entschluesseln(zeile.tokens_enc, konfig.jwtSecret);
        const leicht = new Date().getMinutes() % 30 !== 0;
        const heute = await tagVoll(tokens, ymdHeute(), { leicht });
        await speichere(db, zeile.user_id, heute);
        const gestern = await tagVoll(tokens, ymdGestern(), { leicht: true });
        await speichere(db, zeile.user_id, gestern);
      } catch (e) {
        fehler += 1;
        console.warn(
          `[timer] Garmin-Tick für Nutzer ${zeile.user_id} fehlgeschlagen:`,
          e instanceof Error ? e.message : e,
        );
      }
    }
  } finally {
    laufend = false;
  }
  return { nutzer, fehler };
}

async function speichere(db: DbClient, userId: number, tag: Awaited<ReturnType<typeof tagVoll>>): Promise<void> {
  const feld = (v: number | undefined): number | null => (v != null ? v : null);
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
     ON CONFLICT (user_id, datum) DO UPDATE SET (
       daten_bis, schritte, distanz_m, etagen, kcal_aktiv, kcal_gesamt, kcal_ruhe,
       hf_ruhe, hf_min, hf_max, stress_avg, stress_max, body_battery_max, body_battery_min,
       spo2_tag, atem_tag, hrv, hrv_status, vo2max, fitness_alter,
       readiness, readiness_level, training_status, fitness_trend, aktualisiert
     ) = (
       EXCLUDED.daten_bis, EXCLUDED.schritte, EXCLUDED.distanz_m, EXCLUDED.etagen,
       EXCLUDED.kcal_aktiv, EXCLUDED.kcal_gesamt, EXCLUDED.kcal_ruhe,
       EXCLUDED.hf_ruhe, EXCLUDED.hf_min, EXCLUDED.hf_max, EXCLUDED.stress_avg,
       EXCLUDED.stress_max, EXCLUDED.body_battery_max, EXCLUDED.body_battery_min,
       EXCLUDED.spo2_tag, EXCLUDED.atem_tag, EXCLUDED.hrv, EXCLUDED.hrv_status,
       EXCLUDED.vo2max, EXCLUDED.fitness_alter, EXCLUDED.readiness,
       EXCLUDED.readiness_level, EXCLUDED.training_status, EXCLUDED.fitness_trend, now()
     )`,
    [
      userId, tag.date, tag.datenBis ?? null, feld(tag.steps), feld(tag.distanceMeters),
      feld(tag.floors), feld(tag.activeCalories), feld(tag.totalCalories),
      feld(tag.restingCalories), feld(tag.restingHr), feld(tag.minHr), feld(tag.maxHr),
      feld(tag.stressAvg), feld(tag.stressMax), feld(tag.bodyBatteryMax),
      feld(tag.bodyBatteryMin), tag.spo2Avg ?? null, tag.respiration ?? null,
      feld(tag.hrv), tag.hrvStatus ?? null, tag.vo2max ?? null, feld(tag.fitnessAge),
      feld(tag.readiness), tag.readinessLevel ?? null, tag.trainingStatus ?? null,
      tag.fitnessTrend ?? null,
    ],
  );
  await db.query(
    `INSERT INTO garmin_schlaf (
       user_id, datum, dauer_s, score, qualitaet, tief_s, leicht_s, rem_s, wach_s,
       schlaf_stress, schlaf_hf, spo2_nacht, atem_nacht, aktualisiert
     ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13, now())
     ON CONFLICT (user_id, datum) DO UPDATE SET (
       dauer_s, score, qualitaet, tief_s, leicht_s, rem_s, wach_s,
       schlaf_stress, schlaf_hf, spo2_nacht, atem_nacht, aktualisiert
     ) = (
       EXCLUDED.dauer_s, EXCLUDED.score, EXCLUDED.qualitaet, EXCLUDED.tief_s,
       EXCLUDED.leicht_s, EXCLUDED.rem_s, EXCLUDED.wach_s, EXCLUDED.schlaf_stress,
       EXCLUDED.schlaf_hf, EXCLUDED.spo2_nacht, EXCLUDED.atem_nacht, now()
     )`,
    [
      userId, tag.date, feld(tag.sleepSecs), feld(tag.sleepScore), tag.sleepQuality ?? null,
      feld(tag.deepSecs), feld(tag.lightSecs), feld(tag.remSecs), feld(tag.awakeSecs),
      tag.sleepStress ?? null, tag.sleepHr ?? null, tag.spo2Night ?? null,
      tag.respirationNight ?? null,
    ],
  );
}

export function starteHintergrundZeitplan(konfig: Konfig, db: DbClient): void {
  const alle15 = setInterval(() => {
    void tick(konfig, db);
  }, 15 * 60_000);
  alle15.unref();
  /* Erster Lauf fünf Sekunden nach dem Start, damit der Health-Poll zuerst grün sieht. */
  setTimeout(() => {
    void tick(konfig, db);
  }, 5000).unref();
}
