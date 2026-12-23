/**
 * Garmin über den inoffiziellen Login (gleicher Weg wie die Bestands-App):
 * mobile SSO über garminconnect-js, zweistufig mit 2FA. Tokens bleiben im
 * Speicher des Aufrufers verschlüsselt; hier passiert nur der Datenverkehr.
 *
 * Kein automatisches Neu-Anmelden ohne Tokens: sonst käme bei jedem Takt ein
 * Login-Versuch und Garmin sperrt die IP (Lernregel aus dem Bestandsprojekt).
 */
import { GarminClient, Garmin } from 'garminconnect-js';

export type LoginTag = {
  date: string;
  datenBis?: string;
  sleepSecs?: number;
  sleepScore?: number;
  sleepQuality?: string;
  deepSecs?: number;
  lightSecs?: number;
  remSecs?: number;
  awakeSecs?: number;
  sleepStress?: number;
  sleepHr?: number;
  spo2Night?: number;
  respirationNight?: number;
  spo2Avg?: number;
  respiration?: number;
  hrv?: number;
  hrvStatus?: string;
  restingHr?: number;
  minHr?: number;
  maxHr?: number;
  steps?: number;
  floors?: number;
  distanceMeters?: number;
  activeCalories?: number;
  totalCalories?: number;
  restingCalories?: number;
  stressAvg?: number;
  stressMax?: number;
  bodyBatteryMin?: number;
  bodyBatteryMax?: number;
  vo2max?: number;
  fitnessAge?: number;
  readiness?: number;
  readinessLevel?: string;
  trainingStatus?: string;
  fitnessTrend?: number;
};

const zahl = (v: unknown): number | undefined => {
  if (typeof v === 'number' && Number.isFinite(v) && v > 0) return v;
  if (typeof v === 'string' && v.trim() !== '') {
    const n = Number(v);
    if (Number.isFinite(n) && n > 0) return n;
  }
  return undefined;
};

const sek = (v: unknown): number | undefined => {
  const n = zahl(v);
  return n != null && n > 0 ? Math.round(n) : undefined;
};

export function clientAusTokens(tokensJson: string): GarminClient {
  const client = new GarminClient();
  client.setTokens(JSON.parse(tokensJson) as never);
  return client;
}

/* ------------------------------------------------------------- Login und 2FA */

type OffeneMfa = { zustand: unknown; seit: number };
const MFA_GUELTIG_MS = 10 * 60_000;
const mfaOffen = new Map<string, OffeneMfa>();

function mfaAufraeumen(): void {
  const jetzt = Date.now();
  for (const [k, v] of mfaOffen) {
    if (jetzt - v.seit > MFA_GUELTIG_MS) mfaOffen.delete(k);
  }
}

export type LoginErgebnis =
  | { status: 'ok'; tokens: string }
  | { status: 'mfa'; hinweis: string }
  | { status: 'fehler'; meldung: string };

export function loginFehlerText(e: unknown): string {
  const name = (e as { name?: string })?.name ?? '';
  const text = e instanceof Error ? e.message : String(e);
  if (name === 'InvalidCredentials' || /401|403|passwort|credentials/i.test(text)) {
    return 'E-Mail oder Passwort ist falsch.';
  }
  if (/throttled|rate|429/i.test(text)) {
    return 'Garmin hat die Anfrage gedrosselt. Bitte in einigen Minuten erneut versuchen.';
  }
  return `Garmin-Login fehlgeschlagen: ${text}`;
}

export async function anmelden(
  userId: string | number,
  email: string,
  passwort: string,
): Promise<LoginErgebnis> {
  mfaAufraeumen();
  const client = new GarminClient();
  try {
    const ergebnis = (await client.login(email, passwort)) as
      | { state?: string; mfaState?: unknown }
      | undefined;
    if (
      ergebnis &&
      typeof ergebnis === 'object' &&
      ergebnis.state === 'mfa_required'
    ) {
      mfaOffen.set(String(userId), {
        zustand: ergebnis.mfaState,
        seit: Date.now(),
      });
      return {
        status: 'mfa',
        hinweis:
          'Garmin verlangt einen Bestätigungscode. Der Code kommt per SMS oder aus der Authenticator-App.',
      };
    }
    const tokens = client.getTokens();
    if (!tokens) return { status: 'fehler', meldung: 'Garmin lieferte keine Tokens.' };
    return { status: 'ok', tokens: JSON.stringify(tokens) };
  } catch (e) {
    return { status: 'fehler', meldung: loginFehlerText(e) };
  }
}

export async function bestaetigeMfa(
  userId: string | number,
  code: string,
): Promise<LoginErgebnis> {
  mfaAufraeumen();
  const offen = mfaOffen.get(String(userId));
  if (!offen) {
    return {
      status: 'fehler',
      meldung: 'Der Anmeldevorgang ist abgelaufen. Bitte E-Mail und Passwort erneut eingeben.',
    };
  }
  const client = new GarminClient();
  try {
    await client.resumeLogin(offen.zustand as never, code.trim());
    mfaOffen.delete(String(userId));
    const tokens = client.getTokens();
    if (!tokens) return { status: 'fehler', meldung: 'Garmin lieferte keine Tokens.' };
    return { status: 'ok', tokens: JSON.stringify(tokens) };
  } catch (e) {
    return { status: 'fehler', meldung: loginFehlerText(e) };
  }
}

export async function tokensGueltig(tokensJson: string): Promise<boolean> {
  try {
    await clientAusTokens(tokensJson).connectapi('/userprofile-service/socialProfile');
    return true;
  } catch {
    return false;
  }
}

/* ------------------------------------------------------------- Tagesdaten */

/**
 * Alle Werte eines Tages. Vier sich ergänzende Abrufe:
 *  1. Tageszusammenfassung (Schritte, Kalorien, Puls, Stress, Body Battery)
 *  2. Schlaf (Phasen, Score, nächtlicher SpO2, Atemfrequenz)
 *  3. HRV und Etagen (eigene Endpunkte, nicht Teil der Zusammenfassung)
 *  4. Training Readiness und Trainingsstatus (ändert sich selten)
 */
export async function tagVoll(
  tokensJson: string,
  datum: string,
  opts: { leicht?: boolean } = {},
): Promise<LoginTag> {
  const client = clientAusTokens(tokensJson);
  const garmin = new Garmin(client);
  const tag: LoginTag = { date: datum };

  /* 1 - Tageszusammenfassung */
  const roh = (await client
    .connectapi(`/usersummary-service/usersummary/daily?calendarDate=${datum}`)
    .catch(() => null)) as Record<string, unknown> | null;

  if (roh) {
    const bisRoh = roh.wellnessEndTimeLocal;
    if (typeof bisRoh === 'string' && bisRoh.length >= 16) tag.datenBis = bisRoh;

    const schrittBlock = roh.steps as Record<string, unknown> | undefined;
    const schritte = zahl(schrittBlock?.value) ?? zahl(roh.totalSteps);
    if (schritte) tag.steps = Math.round(schritte);

    const dist =
      zahl(schrittBlock?.distanceInMeters) ?? zahl(roh.totalDistanceMeters);
    if (dist) tag.distanceMeters = Math.round(dist);

    const kcalBlock = roh.calories as Record<string, unknown> | undefined;
    const aktiv =
      zahl(kcalBlock?.burnedActive) ??
      zahl(kcalBlock?.activeKilocalories) ??
      zahl(roh.activeKilocalories);
    const gesamt =
      zahl(kcalBlock?.burnedTotal) ?? zahl(roh.totalKilocalories) ?? zahl(roh.burnedKilocalories);
    const ruhe = zahl(kcalBlock?.burnedResting) ?? zahl(roh.bmrKilocalories);
    if (aktiv) tag.activeCalories = Math.round(aktiv);
    if (gesamt) tag.totalCalories = Math.round(gesamt);
    else if (aktiv && ruhe) tag.totalCalories = Math.round(aktiv + ruhe);
    if (ruhe) tag.restingCalories = Math.round(ruhe);

    const rest =
      zahl(roh.restingHeartRate) ??
      zahl((roh.heartRate as Record<string, unknown> | undefined)?.restingValue) ??
      zahl((roh.heartRate as Record<string, unknown> | undefined)?.restingHeartRate);
    if (rest) tag.restingHr = Math.round(rest);

    const minHr =
      zahl(roh.minHeartRate) ??
      zahl((roh.heartRate as Record<string, unknown> | undefined)?.minValue);
    const maxHr =
      zahl(roh.maxHeartRate) ??
      zahl((roh.heartRate as Record<string, unknown> | undefined)?.maxValue);
    if (minHr) tag.minHr = Math.round(minHr);
    if (maxHr) tag.maxHr = Math.round(maxHr);

    const stressBlock = roh.stress as Record<string, unknown> | undefined;
    const stressAvg =
      zahl(roh.averageStressLevel) ??
      zahl(stressBlock?.avgStressLevel) ??
      zahl(stressBlock?.averageStressLevel);
    const stressMax = zahl(roh.maxStressLevel) ?? zahl(stressBlock?.maxStressLevel);
    if (stressAvg != null) tag.stressAvg = Math.round(stressAvg);
    if (stressMax != null) tag.stressMax = Math.round(stressMax);

    const bbBlock = roh.bodyBattery as Record<string, unknown> | undefined;
    const bbMax = zahl(roh.bodyBatteryMostRecentValue) ?? zahl(bbBlock?.highestValue);
    const bbMin = zahl(roh.bodyBatteryLowestValue) ?? zahl(bbBlock?.lowestValue);
    if (bbMax != null) tag.bodyBatteryMax = Math.round(bbMax);
    if (bbMin != null) tag.bodyBatteryMin = Math.round(bbMin);

    const spo2Tag = zahl(roh.averageSpo2);
    if (spo2Tag) tag.spo2Avg = Math.round(spo2Tag * 10) / 10;
    const atemTag = zahl(roh.avgWakingRespirationValue);
    if (atemTag) tag.respiration = Math.round(atemTag * 10) / 10;

    const hrvBlock = roh.hrv as Record<string, unknown> | undefined;
    const hrvWert = zahl(hrvBlock?.lastNightAvg) ?? zahl(hrvBlock?.weeklyAvg) ?? zahl(roh.hrvValue);
    if (hrvWert) tag.hrv = Math.round(hrvWert);
    const hrvStatus =
      (typeof hrvBlock?.status === 'string' ? hrvBlock.status : null) ??
      (typeof roh.hrvStatus === 'string' ? roh.hrvStatus : null);
    if (hrvStatus) tag.hrvStatus = hrvStatus;
  }

  /* 2 - Schlaf mit Phasen */
  const schlaf = (await client
    .connectapi(
      `/wellness-service/wellness/dailySleepData?date=${datum}&nonSleepBufferMinutes=60`,
    )
    .catch(() => null)) as Record<string, unknown> | null;

  if (schlaf) {
    const dto = (schlaf.dailySleepDTO ?? {}) as Record<string, unknown>;
    const gesamt = sek(dto.sleepTimeSeconds);
    if (gesamt) tag.sleepSecs = gesamt;
    const tief = sek(dto.deepSleepSeconds);
    if (tief) tag.deepSecs = tief;
    const rem = sek(dto.remSleepSeconds);
    if (rem) tag.remSecs = rem;
    const leicht = sek(dto.lightSleepSeconds);
    if (leicht) tag.lightSecs = leicht;
    const wach = sek(dto.awakeSleepSeconds);
    if (wach) tag.awakeSecs = wach;

    const score = dto.sleepScores as Record<string, unknown> | undefined;
    const block = score?.overall as { value?: number; qualifierKey?: string } | undefined;
    if (typeof block?.value === 'number') tag.sleepScore = Math.round(block.value);
    if (typeof block?.qualifierKey === 'string') tag.sleepQuality = block.qualifierKey;

    const stressWert = zahl(dto.avgSleepStress);
    if (stressWert) tag.sleepStress = Math.round(stressWert);
    const schlafHr = zahl(dto.sleepingHeartRate) ?? zahl(dto.avgHeartRate);
    if (schlafHr) tag.sleepHr = Math.round(schlafHr);

    const spo2Block = schlaf.wellnessSpO2SleepSummaryDTO as Record<string, unknown> | undefined;
    const spo2Nacht = zahl(spo2Block?.averageValue) ?? zahl(spo2Block?.averageSPO2);
    if (spo2Nacht) tag.spo2Night = Math.round(spo2Nacht * 10) / 10;

    const respBlock = schlaf.wellnessRespirationSummaryDTO as Record<string, unknown> | undefined;
    const atemNacht = zahl(respBlock?.averageValue);
    if (atemNacht) tag.respirationNight = Math.round(atemNacht * 10) / 10;
  }

  /* 2a - HRV, falls nicht schon in der Zusammenfassung */
  if (tag.hrv == null) {
    const hrvRoh = (await client
      .connectapi(`/hrv-service/hrv/${datum}`)
      .catch(() => null)) as Record<string, unknown> | null;
    const hrvSummary = hrvRoh?.hrvSummary as Record<string, unknown> | undefined;
    const hrvWert2 = zahl(hrvSummary?.lastNightAvg) ?? zahl(hrvSummary?.weeklyAvg);
    if (hrvWert2) tag.hrv = Math.round(hrvWert2);
  }

  /* 2b - Etagen (eigener Endpunkt) */
  const etagenRoh = (await client
    .connectapi(`/usersummary-service/stats/floors/daily/${datum}/${datum}`)
    .catch(() => null)) as Array<Record<string, unknown>> | null;
  if (Array.isArray(etagenRoh) && etagenRoh.length) {
    const werte = etagenRoh[0]?.values as Record<string, unknown> | undefined;
    const hoch = zahl(werte?.wellnessFloorsAscended);
    if (hoch != null) tag.floors = Math.round(hoch);
  }

  /* 3 - Training Readiness (seltenere Änderung, im leichten Lauf ausgespart) */
  if (!opts.leicht) {
    const ready = (await garmin.getTrainingReadiness(datum).catch(() => null)) as
      | Array<Record<string, unknown>>
      | null;
    if (Array.isArray(ready) && ready.length) {
      const letzte = ready[ready.length - 1];
      if (!letzte) return tag;
      const score = zahl(letzte.score);
      if (score != null) tag.readiness = Math.round(score);
      if (typeof letzte.level === 'string') tag.readinessLevel = letzte.level;
    }

    /* 4 - Trainingsstatus und VO2max (dieselbe Antwort) */
    const status = (await client
      .connectapi(`/metrics-service/metrics/trainingstatus/aggregated/${datum}`)
      .catch(() => null)) as Record<string, unknown> | null;
    if (status) {
      const kopf = status.mostRecentTrainingStatus as Record<string, unknown> | undefined;
      const jeGeraet = kopf?.latestTrainingStatusData as
        | Record<string, Record<string, unknown>>
        | undefined;
      if (jeGeraet) {
        const eintraege = Object.values(jeGeraet).filter((e) => e && typeof e === 'object');
        eintraege.sort((a, b) => Number(b.timestamp ?? 0) - Number(a.timestamp ?? 0));
        const neuester = eintraege[0];
        if (neuester) {
          const phrase = neuester.trainingStatusFeedbackPhrase;
          if (typeof phrase === 'string' && phrase) {
            tag.trainingStatus = phrase.replace(/_\d+$/, '');
          }
          const trend = neuester.fitnessTrend;
          if (typeof trend === 'number') tag.fitnessTrend = trend;
        }
      }
      const vo2Block = status.mostRecentVO2Max as Record<string, unknown> | undefined;
      const generisch = vo2Block?.generic as Record<string, unknown> | undefined;
      const vo2 = zahl(generisch?.vo2MaxPreciseValue) ?? zahl(generisch?.vo2MaxValue);
      if (vo2 != null) tag.vo2max = vo2;
      const alter = zahl(generisch?.fitnessAge);
      if (alter != null) tag.fitnessAge = Math.round(alter);
    }
  }

  return tag;
}

export function ymdVorTagen(tage: number): string {
  const d = new Date();
  d.setDate(d.getDate() - tage);
  return d.toLocaleDateString('sv-SE', { timeZone: 'Europe/Berlin' });
}

/** Historie: Tage einzeln und abgesichert, ein Fehler darf die Reihe nicht kosten. */
export async function historieVoll(
  tokensJson: string,
  tage: number,
): Promise<LoginTag[]> {
  const anzahl = Math.max(1, Math.min(365, tage));
  const ergebnis: LoginTag[] = [];
  for (let i = anzahl - 1; i >= 0; i--) {
    const ymd = ymdVorTagen(i);
    try {
      ergebnis.push(await tagVoll(tokensJson, ymd, { leicht: i > 0 }));
    } catch {
      /* Einzeltag überspringen. */
    }
  }
  return ergebnis;
}

/** Aktivitäten der letzten N Tage über den Login-Zugang. */
export async function aktivitaeten(
  tokensJson: string,
  tage = 90,
): Promise<Array<Record<string, unknown>>> {
  try {
    const garmin = new Garmin(clientAusTokens(tokensJson));
    const limit = Math.min(300, Math.max(20, tage * 3));
    const roh = (await garmin.getActivities(0, limit)) as Array<Record<string, unknown>>;
    if (!Array.isArray(roh)) return [];
    const grenzeYmd = ymdVorTagen(tage);
    return roh.filter((a) => {
      const datum = String(a.startTimeLocal ?? a.startTimeGMT ?? '').slice(0, 10);
      return datum >= grenzeYmd;
    });
  } catch (e) {
    console.warn(
      '[garmin] Aktivitäten abrufen:',
      e instanceof Error ? e.message : e,
    );
    return [];
  }
}
