/**
 * Garmin über den inoffiziellen Login (gleicher Weg wie die Bestands-App):
 * mobile SSO über garminconnect-js, zweistufig mit 2FA. Tokens bleiben im
 * Speicher des Aufrufers verschlüsselt; hier passiert nur der Datenverkehr.
 *
 * Kein automatisches Neu-Anmelden ohne Tokens: sonst käme bei jedem Takt ein
 * Login-Versuch und Garmin sperrt die IP (Lernregel aus dem Bestandsprojekt).
 */
import { randomUUID } from 'node:crypto';
import { GarminClient, Garmin } from 'garminconnect-js';

export type GarminEndpunktReport = {
  endpunkt: string;
  ok: boolean;
  fehler?: string;
  datum?: string;
};

export type AktivitaetenErgebnis = {
  aktivitaeten: Array<Record<string, unknown>>;
  berichte: GarminEndpunktReport[];
};

export function garminFehlerKurz(e: unknown): string {
  const text = e instanceof Error ? e.message : String(e);
  return text
    .split(String.fromCharCode(10)).join(' ')
    .split(String.fromCharCode(13)).join(' ')
    .slice(0, 180);
}

async function endpunktAbruf<T>(
  name: string,
  abruf: () => Promise<T>,
  berichte: GarminEndpunktReport[],
): Promise<T | null> {
  try {
    const wert = await abruf();
    berichte.push({ endpunkt: name, ok: true });
    return wert ?? null;
  } catch (e) {
    berichte.push({ endpunkt: name, ok: false, fehler: garminFehlerKurz(e) });
    return null;
  }
}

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
  berichte?: GarminEndpunktReport[];
};

export const zahl = (v: unknown): number | undefined => {
  if (typeof v === 'number' && Number.isFinite(v) && v >= 0) return v;
  if (typeof v === 'string' && v.trim() !== '') {
    const n = Number(v);
    if (Number.isFinite(n) && n >= 0) return n;
  }
  return undefined;
};

const sek = (v: unknown): number | undefined => {
  const n = zahl(v);
  return n != null ? Math.round(n) : undefined;
};

export type TokenSpeicher = (tokensJson: string) => void | Promise<void>;

async function tokensAktualisieren(
  client: GarminClient,
  bisher: string,
  speichern?: TokenSpeicher,
): Promise<void> {
  if (!speichern) return;
  const tokens = client.getTokens();
  if (!tokens) return;
  const neu = JSON.stringify(tokens);
  if (neu !== bisher) await speichern(neu);
}

export function clientAusTokens(tokensJson: string): GarminClient {
  const client = new GarminClient();
  client.setTokens(JSON.parse(tokensJson) as never);
  return client;
}

/* ------------------------------------------------------------- Login und 2FA */

type OffeneMfa = {
  zustand: unknown;
  seit: number;
  email: string;
  versuche: number;
};
export const MFA_GUELTIG_MS = 10 * 60_000;
const mfaOffen = new Map<string, OffeneMfa>();

function mfaAufraeumen(): void {
  const jetzt = Date.now();
  for (const [k, v] of mfaOffen) {
    if (jetzt - v.seit > MFA_GUELTIG_MS) mfaOffen.delete(k);
  }
}

export type MfaMethode = 'email' | 'sms' | 'authenticator' | 'unbekannt';

export type LoginErgebnis =
  | { status: 'ok'; tokens: string; email: string }
  | { status: 'mfa'; flowId: string; hinweis: string; mfaMethode: MfaMethode }
  | { status: 'fehler'; meldung: string };

export function mfaMethodeUndHinweis(mfaState: unknown): {
  methode: MfaMethode;
  hinweis: string;
} {
  const roh =
    typeof mfaState === 'object' && mfaState !== null && 'mfaMethod' in mfaState
      ? (mfaState as { mfaMethod?: unknown }).mfaMethod
      : undefined;
  const wert = typeof roh === 'string' ? roh.trim().toLowerCase() : '';
  let methode: MfaMethode = 'unbekannt';
  if (wert === 'email') methode = 'email';
  else if (wert === 'sms') methode = 'sms';
  else if (wert.includes('authenticator') || wert === 'totp') {
    methode = 'authenticator';
  }

  const hinweise: Record<MfaMethode, string> = {
    email:
      'Garmin sendet den Code per E-Mail an deine hinterlegte Adresse. Öffne dein Postfach und gib ihn hier ein.',
    sms:
      'Garmin sendet den Code per SMS. Öffne die Nachrichten auf deinem Telefon und gib ihn hier ein.',
    authenticator:
      'Öffne deine Authenticator-App und gib den dort angezeigten Code hier ein.',
    unbekannt:
      'Garmin verlangt einen Bestätigungscode. Bitte verwende die in Garmin angezeigte Bestätigungsmethode.',
  };
  return { methode, hinweis: hinweise[methode] };
}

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
      const flowId = randomUUID();
      mfaOffen.set(flowId, {
        zustand: ergebnis.mfaState,
        seit: Date.now(),
        email,
        versuche: 0,
      });
      const mfa = mfaMethodeUndHinweis(ergebnis.mfaState);
      return {
        status: 'mfa',
        flowId,
        hinweis: mfa.hinweis,
        mfaMethode: mfa.methode,
      };
    }
    const tokens = client.getTokens();
    if (!tokens) return { status: 'fehler', meldung: 'Garmin lieferte keine Tokens.' };
    return { status: 'ok', tokens: JSON.stringify(tokens), email };
  } catch (e) {
    return { status: 'fehler', meldung: loginFehlerText(e) };
  }
}

export async function bestaetigeMfa(
  flowId: string,
  code: string,
): Promise<LoginErgebnis> {
  mfaAufraeumen();
  const offen = mfaOffen.get(flowId);
  if (!offen) {
    return {
      status: 'fehler',
      meldung: 'Der Anmeldevorgang ist abgelaufen. Bitte E-Mail und Passwort erneut eingeben.',
    };
  }
  offen.versuche += 1;
  if (offen.versuche > 5) {
    mfaOffen.delete(flowId);
    return {
      status: 'fehler',
      meldung: 'Zu viele Fehlversuche. Bitte starte die Garmin-Anmeldung erneut.',
    };
  }
  const client = new GarminClient();
  try {
    await client.resumeLogin(offen.zustand as never, code.trim());
    mfaOffen.delete(flowId);
    const tokens = client.getTokens();
    if (!tokens) return { status: 'fehler', meldung: 'Garmin lieferte keine Tokens.' };
    return { status: 'ok', tokens: JSON.stringify(tokens), email: offen.email };
  } catch (e) {
    if (offen.versuche >= 5) mfaOffen.delete(flowId);
    return { status: 'fehler', meldung: loginFehlerText(e) };
  }
}

export async function tokensGueltig(
  tokensJson: string,
  speichern?: TokenSpeicher,
): Promise<boolean> {
  const client = clientAusTokens(tokensJson);
  try {
    await client.connectapi('/userprofile-service/socialProfile');
    return true;
  } catch {
    return false;
  } finally {
    await tokensAktualisieren(client, tokensJson, speichern);
  }
}


/* ------------------------------------------------------ Profilvorschau */

export type GarminProfilVorschlag = {
  displayName?: string;
  gewichtKg?: number;
  gewichtDatum?: string;
  groesseCm?: number;
  geburtsdatum?: string;
};

export type ProfilVorschauErgebnis = {
  vorschlag: GarminProfilVorschlag;
  berichte: GarminEndpunktReport[];
};

function textWert(wert: unknown): string | undefined {
  if (typeof wert !== 'string') return undefined;
  const text = wert.trim();
  return text.length > 0 && text.length <= 80 ? text : undefined;
}

function profilName(profil: Record<string, unknown>): string | undefined {
  for (const schluessel of ['fullName', 'displayName', 'userName']) {
    const name = textWert(profil[schluessel]);
    if (name) return name;
  }
  return undefined;
}

/**
 * Körpergröße aus dem untypisierten Garmin-Körperprofil. Akzeptiert nur
 * plausible Werte: Zentimeter 100 bis 250 oder Meter 1,0 bis 2,5.
 * Alle anderen Werte bleiben bewusst ungesetzt (kein Raten).
 */
export function profilGroesse(
  roh: Record<string, unknown> | null,
): number | undefined {
  for (const quelle of [roh, objekt(roh?.userProfile)]) {
    if (!quelle) continue;
    for (const schluessel of ['height', 'heightCm', 'heightCM']) {
      const wert = zahl(quelle[schluessel]);
      if (wert == null) continue;
      if (wert >= 100 && wert <= 250) return Math.round(wert);
      if (wert >= 1 && wert <= 2.5) return Math.round(wert * 100);
    }
  }
  return undefined;
}

/**
 * Geburtsdatum nur im vollen JJJJ-MM-TT-Format und nur, wenn das daraus
 * abgeleitete Lebensalter plausibel (10 bis 100 Jahre) ist.
 */
export function profilGeburtsdatum(
  roh: Record<string, unknown> | null,
  heuteYmd: string,
): string | undefined {
  for (const quelle of [roh, objekt(roh?.userProfile)]) {
    if (!quelle) continue;
    for (const schluessel of ['birthDate', 'birthdate', 'dob']) {
      const datum = datumsWert(quelle[schluessel]);
      if (!datum) continue;
      const jahr = Number(datum.slice(0, 4));
      const heuteJahr = Number(heuteYmd.slice(0, 4));
      if (!Number.isFinite(jahr) || !Number.isFinite(heuteJahr)) continue;
      if (heuteJahr - jahr < 10 || heuteJahr - jahr > 100) continue;
      return datum;
    }
  }
  return undefined;
}

function datumsWert(wert: unknown): string | undefined {
  if (typeof wert !== 'string' && typeof wert !== 'number') return undefined;
  const datum = String(wert).slice(0, 10);
  return /^\d{4}-\d{2}-\d{2}$/.test(datum) ? datum : undefined;
}

function zeitWert(wert: unknown): number {
  if (typeof wert === 'number' && Number.isFinite(wert)) return wert;
  if (typeof wert === 'string' && wert.trim() !== '') {
    const numerisch = Number(wert);
    if (Number.isFinite(numerisch)) return numerisch;
    const parsed = Date.parse(wert);
    if (Number.isFinite(parsed)) return parsed;
  }
  return 0;
}

function objekt(wert: unknown): Record<string, unknown> | null {
  return wert && typeof wert === 'object' && !Array.isArray(wert)
    ? wert as Record<string, unknown>
    : null;
}

type WiegeKandidat = {
  gewichtKg: number;
  datum: string;
  zeit: number;
};

/** Latester valider Einzelwert, niemals der Durchschnitt des Zeitraums. */
export function neuestenWiegeWert(
  roh: Record<string, unknown> | null,
): { gewichtKg: number; gewichtDatum: string } | null {
  const summaries = roh?.dailyWeightSummaries;
  if (!Array.isArray(summaries)) return null;
  let bester: WiegeKandidat | null = null;

  for (const summaryRoh of summaries) {
    const summary = objekt(summaryRoh);
    if (!summary) continue;
    const summaryDatum = datumsWert(summary.summaryDate);
    const eintraege: Record<string, unknown>[] = [];
    const latest = objekt(summary.latestWeight);
    if (latest) eintraege.push(latest);
    if (Array.isArray(summary.allWeightMetrics)) {
      for (const eintrag of summary.allWeightMetrics) {
        const objektEintrag = objekt(eintrag);
        if (objektEintrag) eintraege.push(objektEintrag);
      }
    }

    for (const eintrag of eintraege) {
      const gramm = zahl(eintrag.weight);
      if (gramm == null) continue;
      const gewichtKg = Math.round(gramm / 100) / 10;
      if (gewichtKg < 30 || gewichtKg > 300) continue;

      const zeitRoh = zeitWert(eintrag.timestampGMT);
      let datum = datumsWert(eintrag.calendarDate)
        ?? datumsWert(eintrag.date)
        ?? summaryDatum;
      if (!datum && zeitRoh > 0) {
        datum = new Date(zeitRoh).toISOString().slice(0, 10);
      }
      if (!datum) continue;
      const zeit = zeitRoh > 0
        ? zeitRoh
        : Date.parse(`${datum}T00:00:00.000Z`);
      if (!Number.isFinite(zeit)) continue;

      if (
        !bester || zeit > bester.zeit ||
        (zeit === bester.zeit && datum > bester.datum)
      ) {
        bester = { gewichtKg, datum, zeit };
      }
    }
  }

  return bester
    ? { gewichtKg: bester.gewichtKg, gewichtDatum: bester.datum }
    : null;
}

function ymdMinusTage(ymd: string, tage: number): string {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(ymd)) throw new Error('Ungültiges Datum.');
  const datum = new Date(`${ymd}T00:00:00.000Z`);
  datum.setUTCDate(datum.getUTCDate() - tage);
  return datum.toISOString().slice(0, 10);
}

/**
 * Partiale Onboarding-Werte. Ein fachlicher Teilausfall wird berichtet und
 * verwirft weder den Login noch die erfolgreich gelesenen anderen Werte.
 */
export async function profilVorschau(
  tokensJson: string,
  speichern?: TokenSpeicher,
  heuteYmd = ymdVorTagen(0),
): Promise<ProfilVorschauErgebnis> {
  const client = clientAusTokens(tokensJson);
  const garmin = new Garmin(client);
  const berichte: GarminEndpunktReport[] = [];
  const vorschlag: GarminProfilVorschlag = {};
  try {
    const profil = await endpunktAbruf(
      'Garmin-Profil',
      () => garmin.getUserProfile(),
      berichte,
    );
    const displayName = profilName(profil ?? {});
    if (displayName) vorschlag.displayName = displayName;

    const koerperRoh = await endpunktAbruf(
      'Garmin-Körperprofil',
      () => client.connectapi('/userprofile-service/userprofile/settings'),
      berichte,
    );
    const koerperObj = objekt(koerperRoh);
    const groesse = profilGroesse(koerperObj);
    if (groesse != null) vorschlag.groesseCm = groesse;
    const geburtsdatum = profilGeburtsdatum(koerperObj, heuteYmd);
    if (geburtsdatum) vorschlag.geburtsdatum = geburtsdatum;

    const wiegeDaten = await endpunktAbruf(
      'Garmin-Wiegedaten',
      () => garmin.getWeighIns(ymdMinusTage(heuteYmd, 3650), heuteYmd),
      berichte,
    );
    const gewicht = neuestenWiegeWert(wiegeDaten);
    if (gewicht) {
      vorschlag.gewichtKg = gewicht.gewichtKg;
      vorschlag.gewichtDatum = gewicht.gewichtDatum;
    }
    return { vorschlag, berichte };
  } finally {
    await tokensAktualisieren(client, tokensJson, speichern);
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
  speichern?: TokenSpeicher,
): Promise<LoginTag> {
  const client = clientAusTokens(tokensJson);
  const garmin = new Garmin(client);
  const berichte: GarminEndpunktReport[] = [];
  const tag: LoginTag = { date: datum, berichte };

  /* 1 - Tageszusammenfassung */
  const roh = (await endpunktAbruf(
    'Tageszusammenfassung',
    () => client.connectapi(`/usersummary-service/usersummary/daily?calendarDate=${datum}`),
    berichte,
  )) as Record<string, unknown> | null;

  if (roh) {
    const bisRoh = roh.wellnessEndTimeLocal;
    if (typeof bisRoh === 'string' && bisRoh.length >= 16) tag.datenBis = bisRoh;

    const schrittBlock = roh.steps as Record<string, unknown> | undefined;
    const schritte = zahl(schrittBlock?.value) ?? zahl(roh.totalSteps);
    if (schritte != null) tag.steps = Math.round(schritte);

    const dist =
      zahl(schrittBlock?.distanceInMeters) ?? zahl(roh.totalDistanceMeters);
    if (dist != null) tag.distanceMeters = Math.round(dist);

    const kcalBlock = roh.calories as Record<string, unknown> | undefined;
    const aktiv =
      zahl(kcalBlock?.burnedActive) ??
      zahl(kcalBlock?.activeKilocalories) ??
      zahl(roh.activeKilocalories);
    const gesamt =
      zahl(kcalBlock?.burnedTotal) ?? zahl(roh.totalKilocalories) ?? zahl(roh.burnedKilocalories);
    const ruhe = zahl(kcalBlock?.burnedResting) ?? zahl(roh.bmrKilocalories);
    if (aktiv != null) tag.activeCalories = Math.round(aktiv);
    if (gesamt != null) tag.totalCalories = Math.round(gesamt);
    else if (aktiv != null && ruhe != null) tag.totalCalories = Math.round(aktiv + ruhe);
    if (ruhe != null) tag.restingCalories = Math.round(ruhe);

    const rest =
      zahl(roh.restingHeartRate) ??
      zahl((roh.heartRate as Record<string, unknown> | undefined)?.restingValue) ??
      zahl((roh.heartRate as Record<string, unknown> | undefined)?.restingHeartRate);
    if (rest != null) tag.restingHr = Math.round(rest);

    const minHr =
      zahl(roh.minHeartRate) ??
      zahl((roh.heartRate as Record<string, unknown> | undefined)?.minValue);
    const maxHr =
      zahl(roh.maxHeartRate) ??
      zahl((roh.heartRate as Record<string, unknown> | undefined)?.maxValue);
    if (minHr != null) tag.minHr = Math.round(minHr);
    if (maxHr != null) tag.maxHr = Math.round(maxHr);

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
    if (spo2Tag != null) tag.spo2Avg = Math.round(spo2Tag * 10) / 10;
    const atemTag = zahl(roh.avgWakingRespirationValue);
    if (atemTag != null) tag.respiration = Math.round(atemTag * 10) / 10;

    const hrvBlock = roh.hrv as Record<string, unknown> | undefined;
    const hrvWert = zahl(hrvBlock?.lastNightAvg) ?? zahl(hrvBlock?.weeklyAvg) ?? zahl(roh.hrvValue);
    if (hrvWert != null) tag.hrv = Math.round(hrvWert);
    const hrvStatus =
      (typeof hrvBlock?.status === 'string' ? hrvBlock.status : null) ??
      (typeof roh.hrvStatus === 'string' ? roh.hrvStatus : null);
    if (hrvStatus) tag.hrvStatus = hrvStatus;
  }

  /* 2 - Schlaf mit Phasen */
  const schlaf = (await endpunktAbruf(
    'Schlaf',
    () => client.connectapi(
      `/wellness-service/wellness/dailySleepData?date=${datum}&nonSleepBufferMinutes=60`,
    ),
    berichte,
  )) as Record<string, unknown> | null;

  if (schlaf) {
    const dto = (schlaf.dailySleepDTO ?? {}) as Record<string, unknown>;
    const gesamt = sek(dto.sleepTimeSeconds);
    if (gesamt != null) tag.sleepSecs = gesamt;
    const tief = sek(dto.deepSleepSeconds);
    if (tief != null) tag.deepSecs = tief;
    const rem = sek(dto.remSleepSeconds);
    if (rem != null) tag.remSecs = rem;
    const leicht = sek(dto.lightSleepSeconds);
    if (leicht != null) tag.lightSecs = leicht;
    const wach = sek(dto.awakeSleepSeconds);
    if (wach != null) tag.awakeSecs = wach;

    const score = dto.sleepScores as Record<string, unknown> | undefined;
    const block = score?.overall as { value?: number; qualifierKey?: string } | undefined;
    if (typeof block?.value === 'number') tag.sleepScore = Math.round(block.value);
    if (typeof block?.qualifierKey === 'string') tag.sleepQuality = block.qualifierKey;

    const stressWert = zahl(dto.avgSleepStress);
    if (stressWert != null) tag.sleepStress = Math.round(stressWert);
    const schlafHr = zahl(dto.sleepingHeartRate) ?? zahl(dto.avgHeartRate);
    if (schlafHr != null) tag.sleepHr = Math.round(schlafHr);

    const spo2Block = schlaf.wellnessSpO2SleepSummaryDTO as Record<string, unknown> | undefined;
    const spo2Nacht = zahl(spo2Block?.averageValue) ?? zahl(spo2Block?.averageSPO2);
    if (spo2Nacht != null) tag.spo2Night = Math.round(spo2Nacht * 10) / 10;

    const respBlock = schlaf.wellnessRespirationSummaryDTO as Record<string, unknown> | undefined;
    const atemNacht = zahl(respBlock?.averageValue);
    if (atemNacht != null) tag.respirationNight = Math.round(atemNacht * 10) / 10;
  }

  /* 2a - HRV, falls nicht schon in der Zusammenfassung */
  if (tag.hrv == null) {
    const hrvRoh = (await endpunktAbruf(
      'HRV',
      () => client.connectapi(`/hrv-service/hrv/${datum}`),
      berichte,
    )) as Record<string, unknown> | null;
    const hrvSummary = hrvRoh?.hrvSummary as Record<string, unknown> | undefined;
    const hrvWert2 = zahl(hrvSummary?.lastNightAvg) ?? zahl(hrvSummary?.weeklyAvg);
    if (hrvWert2 != null) tag.hrv = Math.round(hrvWert2);
  }

  /* 2b - Etagen (eigener Endpunkt) */
  const etagenRoh = (await endpunktAbruf(
    'Etagen',
    () => client.connectapi(`/usersummary-service/stats/floors/daily/${datum}/${datum}`),
    berichte,
  )) as Array<Record<string, unknown>> | null;
  if (Array.isArray(etagenRoh) && etagenRoh.length) {
    const werte = etagenRoh[0]?.values as Record<string, unknown> | undefined;
    const hoch = zahl(werte?.wellnessFloorsAscended);
    if (hoch != null) tag.floors = Math.round(hoch);
  }

  /* 3 - Training Readiness (seltenere Änderung, im leichten Lauf ausgespart) */
  if (!opts.leicht) {
    const ready = (await endpunktAbruf(
      'Training Readiness',
      () => garmin.getTrainingReadiness(datum),
      berichte,
    )) as Array<Record<string, unknown>> | null;
    if (Array.isArray(ready) && ready.length) {
      const letzte = ready[ready.length - 1];
      if (letzte) {
        const score = zahl(letzte.score);
        if (score != null) tag.readiness = Math.round(score);
        if (typeof letzte.level === 'string') tag.readinessLevel = letzte.level;
      }
    }

    /* 4 - Trainingsstatus und VO2max (dieselbe Antwort) */
    const status = (await endpunktAbruf(
      'Trainingsstatus und VO2max',
      () => client.connectapi(`/metrics-service/metrics/trainingstatus/aggregated/${datum}`),
      berichte,
    )) as Record<string, unknown> | null;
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

  await tokensAktualisieren(client, tokensJson, speichern);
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
  speichern?: TokenSpeicher,
  nurDatums?: ReadonlySet<string>,
): Promise<LoginTag[]> {
  const anzahl = Math.max(1, Math.min(365, tage));
  const ergebnis: LoginTag[] = [];
  let aktuell = tokensJson;
  const internSpeichern: TokenSpeicher = async (neu) => {
    aktuell = neu;
    await speichern?.(neu);
  };
  for (let i = anzahl - 1; i >= 0; i--) {
    const ymd = ymdVorTagen(i);
    if (nurDatums && !nurDatums.has(ymd)) continue;
    try {
      ergebnis.push(await tagVoll(aktuell, ymd, { leicht: i > 0 }, internSpeichern));
    } catch (e) {
      ergebnis.push({
        date: ymd,
        berichte: [{ endpunkt: 'Tagesabruf', ok: false, fehler: garminFehlerKurz(e), datum: ymd }],
      });
    }
  }
  return ergebnis;
}

/** Aktivitäten der letzten N Tage über den Login-Zugang. */
export async function aktivitaeten(
  tokensJson: string,
  tage = 90,
  speichern?: TokenSpeicher,
): Promise<AktivitaetenErgebnis> {
  const client = clientAusTokens(tokensJson);
  const berichte: GarminEndpunktReport[] = [];
  try {
    const garmin = new Garmin(client);
    const limit = Math.min(300, Math.max(20, tage * 3));
    const roh = (await endpunktAbruf(
      'Aktivitätenliste',
      () => garmin.getActivities(0, limit),
      berichte,
    )) as Array<Record<string, unknown>> | null;
    if (!Array.isArray(roh)) return { aktivitaeten: [], berichte };
    const grenzeYmd = ymdVorTagen(tage);
    const liste = roh.filter((a) => {
      const datum = String(a.startTimeLocal ?? a.startTimeGMT ?? '').slice(0, 10);
      return datum >= grenzeYmd;
    });
    return { aktivitaeten: liste, berichte };
  } finally {
    await tokensAktualisieren(client, tokensJson, speichern);
  }
}

/** Details werden bewusst begrenzt, damit weder Payload noch Aufrufzahl explodieren. */
export async function aktivitaetDetails(
  tokensJson: string,
  aktivitaetId: string,
  speichern?: TokenSpeicher,
): Promise<{ details: Record<string, unknown> | null; bericht: GarminEndpunktReport }> {
  const client = clientAusTokens(tokensJson);
  const berichte: GarminEndpunktReport[] = [];
  try {
    const garmin = new Garmin(client);
    const details = await endpunktAbruf(
      'Aktivitätsdetails ' + aktivitaetId,
      () => garmin.getActivityDetails(aktivitaetId, 600, 1200),
      berichte,
    );
    return {
      details: details && typeof details === 'object'
        ? details as Record<string, unknown>
        : null,
      bericht: berichte[0] ?? { endpunkt: 'Aktivitätsdetails ' + aktivitaetId, ok: false, fehler: 'Keine Antwort.' },
    };
  } finally {
    await tokensAktualisieren(client, tokensJson, speichern);
  }
}

export interface GarminDienste {
  anmelden: typeof anmelden;
  bestaetigeMfa: typeof bestaetigeMfa;
  profilVorschau: typeof profilVorschau;
  tokensGueltig: typeof tokensGueltig;
  tagVoll: typeof tagVoll;
  historieVoll: typeof historieVoll;
  aktivitaeten: typeof aktivitaeten;
  aktivitaetDetails: typeof aktivitaetDetails;
}

export const standardGarminDienste: GarminDienste = {
  anmelden,
  bestaetigeMfa,
  profilVorschau,
  tokensGueltig,
  tagVoll,
  historieVoll,
  aktivitaeten,
  aktivitaetDetails,
};
