/**
 * Foto-Analyse von Gerichten über ein OpenAI-kompatibles Vision-Modell
 * (Standard: Mistral Small, konfigurierbar über die Umgebung). Der Server
 * erzwingt ein striktes JSON-Schema und normalisiert die Antwort.
 */
import { Buffer } from 'node:buffer';
import type { Konfig } from './config.js';

export const ERLAUBTE_BILD_MIME_TYPES = ['image/jpeg', 'image/png', 'image/webp'] as const;
export type BildMimeType = (typeof ERLAUBTE_BILD_MIME_TYPES)[number];

export function bildDataUri(bildBase64: string, mimeType: BildMimeType): string {
  return `data:${mimeType};base64,${bildBase64}`;
}

export function pruefeBildBase64(
  bildBase64: string,
  deklarierterMimeType?: string,
): BildMimeType {
  const normalisiert = bildBase64.trim();
  if (
    !normalisiert ||
    normalisiert.length % 4 !== 0 ||
    !/^[A-Za-z0-9+/]*={0,2}$/.test(normalisiert)
  ) {
    throw new Error('Das Foto konnte nicht gelesen werden. Bitte wähle es erneut aus.');
  }
  const bytes = Buffer.from(normalisiert, 'base64');
  if (bytes.toString('base64') !== normalisiert) {
    throw new Error('Das Foto konnte nicht gelesen werden. Bitte wähle es erneut aus.');
  }
  if (bytes.length > 15_000_000) {
    throw new Error('Das Foto ist zu groß. Bitte verwende ein kleineres Bild.');
  }

  let erkannt: BildMimeType | null = null;
  if (bytes.length >= 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    erkannt = 'image/jpeg';
  } else if (
    bytes.length >= 8 &&
    bytes[0] === 0x89 && bytes[1] === 0x50 && bytes[2] === 0x4e && bytes[3] === 0x47 &&
    bytes[4] === 0x0d && bytes[5] === 0x0a && bytes[6] === 0x1a && bytes[7] === 0x0a
  ) {
    erkannt = 'image/png';
  } else if (
    bytes.length >= 12 &&
    bytes.subarray(0, 4).toString('ascii') === 'RIFF' &&
    bytes.subarray(8, 12).toString('ascii') === 'WEBP'
  ) {
    erkannt = 'image/webp';
  }
  if (!erkannt) {
    throw new Error('Das Bildformat wird nicht unterstützt. Bitte verwende JPEG, PNG oder WebP.');
  }
  if (deklarierterMimeType && deklarierterMimeType !== erkannt) {
    throw new Error('Die Bilddatei entspricht nicht dem angegebenen Format. Bitte wähle das Foto erneut aus.');
  }
  return erkannt;
}

/** Upstream-Statuscodes, bei denen ein einzelner Wiederholungsversuch
 * sinnvoll ist (transiente Überlastung/Neustart beim Anbieter). */
const WIEDERHOLBARE_STATUS = new Set([429, 500, 502, 503, 504, 529]);

const warte = (ms: number) => new Promise<void>((r) => setTimeout(r, ms));

async function sendeVisionAnfrage(
  konfig: Konfig,
  init: { method: string; headers: Record<string, string>; body: string },
  fetchImpl: typeof fetch = fetch,
) {
  let letzterFehler: unknown = null;
  for (let versuch = 1; versuch <= 2; versuch += 1) {
    const controller = new AbortController();
    const zeitgeber = setTimeout(
      () => controller.abort(),
      konfig.vision.timeoutMs ?? 110000,
    );
    try {
      const antwort = await fetchImpl(konfig.vision.url, {
        ...init,
        signal: controller.signal,
      });
      if (WIEDERHOLBARE_STATUS.has(antwort.status) && versuch < 2) {
        // Antwort-Body verwerfen, damit die Verbindung frei wird, dann
        // mit kurzer Pause erneut versuchen (transiente Upstream-Fehler
        // waren in der Praxis die Ursache für sporadische 502 in der App).
        await antwort.arrayBuffer().catch(() => undefined);
        console.warn(
          `[vision] Upstream-Status ${antwort.status} (Versuch ${versuch}) — Wiederholung folgt.`,
        );
        await warte(800);
        continue;
      }
      return antwort;
    } catch (fehler) {
      if (controller.signal.aborted) {
        throw new Error('Das Vision-Modell hat nicht rechtzeitig geantwortet. Bitte versuche es erneut.');
      }
      letzterFehler = fehler;
      if (versuch < 2) {
        console.warn(
          `[vision] Netzwerkfehler (Versuch ${versuch}): ${fehler instanceof Error ? fehler.message : String(fehler)} — Wiederholung folgt.`,
        );
        await warte(800);
        continue;
      }
      throw fehler;
    } finally {
      clearTimeout(zeitgeber);
    }
  }
  throw letzterFehler instanceof Error
    ? letzterFehler
    : new Error('Vision-Anfrage fehlgeschlagen.');
}

/** Protokolliert einen Upstream-Fehler mit Status und gekürztem Body im
 * Server-Log. Bisher war ein 502 in der App serverseitig überhaupt nicht
 * nachvollziehbar, weil Fehler nirgends protokolliert wurden. */
export async function visionFehlerProtokoll(
  kontext: string,
  res: Response,
): Promise<void> {
  let auszug = '';
  try {
    auszug = (await res.text()).replace(/\s+/g, ' ').slice(0, 300);
  } catch {
    auszug = '(Body nicht lesbar)';
  }
  console.error(
    `[vision] ${kontext}: Upstream-Status ${res.status}${auszug ? ` — ${auszug}` : ''}`,
  );
}

/** Fehlertext zu einem Upstream-Status: 401/403 bedeutet fast immer einen
 * falschen oder abgelaufenen API-Key — das wird klar benannt statt der
 * generischen Statusmeldung, damit eine Server-Fehlkonfiguration (falscher
 * VISION_API_KEY) sofort erkennbar ist. */
export function visionStatusFehler(status: number): Error {
  if (status === 401 || status === 403) {
    return new Error(
      'Vision-API-Key ungültig oder abgelaufen — Server-Konfiguration (VISION_API_KEY) prüfen.',
    );
  }
  return new Error(`Vision-Modell antwortete mit ${status}. Bitte versuche es später erneut.`);
}

export interface VisionGericht {
  name: string;
  mengeG: number | null;
  kcal: number | null;
  eiweissG: number | null;
  kohlenhydrateG: number | null;
  fettG: number | null;
}

export interface VisionErgebnis {
  gerichte: VisionGericht[];
  hinweis: string | null;
}

function nummer(v: unknown): number | null {
  if (typeof v === 'number' && Number.isFinite(v) && v >= 0) return Math.round(v * 10) / 10;
  return null;
}

function text(v: unknown): string | null {
  return typeof v === 'string' && v.trim() !== '' ? v.trim() : null;
}

/** Antworttext des Modells in strukturierte Gerichte überführen. */
export function parseVisionAntwort(roh: string): VisionErgebnis {
  let inhalt = roh.trim();
  const zaun = inhalt.match(/```(?:json)?\s*([\s\S]*?)```/);
  if (zaun?.[1]) inhalt = zaun[1].trim();
  const start = inhalt.indexOf('{');
  const ende = inhalt.lastIndexOf('}');
  if (start >= 0 && ende > start) inhalt = inhalt.slice(start, ende + 1);
  const geparst = JSON.parse(inhalt) as Record<string, unknown>;
  const gerichteRoh = Array.isArray(geparst.gerichte) ? geparst.gerichte : [];
  const gerichte: VisionGericht[] = [];
  for (const g of gerichteRoh) {
    if (!g || typeof g !== 'object') continue;
    const obj = g as Record<string, unknown>;
    const name = text(obj.name);
    if (!name) continue;
    gerichte.push({
      name,
      mengeG: nummer(obj.menge_g),
      kcal: nummer(obj.kcal),
      eiweissG: nummer(obj.eiweiss_g),
      kohlenhydrateG: nummer(obj.kohlenhydrate_g),
      fettG: nummer(obj.fett_g),
    });
  }
  if (!gerichte.length) throw new Error('Das Modell hat kein Gericht erkannt.');
  return { gerichte, hinweis: text(geparst.hinweis) };
}

const SYSTEM_PROMPT =
  'Du bist ein Ernährungsberater. Analysiere das Foto einer Mahlzeit. ' +
  'Erkenne die Gerichte und schätze Portion und Nährwerte so genau wie möglich. ' +
  'Antworte AUSSCHLIESSLICH mit JSON in exakt dieser Struktur, ohne Markdown: ' +
  '{"gerichte":[{"name":"...","menge_g":0,"kcal":0,"eiweiss_g":0,"kohlenhydrate_g":0,"fett_g":0}], ' +
  '"hinweis":"kurze Einordnung auf Deutsch"}. ' +
  'Falls nichts Essbares zu sehen ist: {"gerichte":[],"hinweis":"Erklärung"}.';

export async function analysiereFoto(
  bildBase64: string,
  konfig: Konfig,
  nutzerHinweis?: string | null,
  mimeType: BildMimeType = 'image/jpeg',
  fetchImpl: typeof fetch = fetch,
): Promise<VisionErgebnis> {
  if (!konfig.vision.key) {
    throw new Error('VISION_API_KEY ist nicht konfiguriert.');
  }
  const nutzerText =
    'Analysiere dieses Gericht.' +
    (nutzerHinweis ? ` Nutzerhinweis: ${nutzerHinweis}` : '');
  const res = await sendeVisionAnfrage(konfig, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${konfig.vision.key}`,
    },
    body: JSON.stringify({
      model: konfig.vision.modell,
      temperature: 0.2,
      max_tokens: 1024,
      messages: [
        { role: 'system', content: SYSTEM_PROMPT },
        {
          role: 'user',
          content: [
            { type: 'text', text: nutzerText },
            {
              type: 'image_url',
              image_url: { url: bildDataUri(bildBase64, mimeType) },
            },
          ],
        },
      ],
    }),
  }, fetchImpl);
  if (!res.ok) {
    await visionFehlerProtokoll('Foto-Analyse', res);
    throw visionStatusFehler(res.status);
  }
  const daten = (await res.json()) as {
    choices?: Array<{ message?: { content?: string } }>;
  };
  const inhalt = daten.choices?.[0]?.message?.content;
  if (typeof inhalt !== 'string' || !inhalt.trim()) {
    throw new Error('Das Vision-Modell lieferte keine Antwort.');
  }
  return parseVisionAntwort(inhalt);
}


/* ------------------------------------------------- Körperfettanteil-Schätzung */

export interface KfaErgebnis {
  kfaProzent: number;
  bereichMin: number;
  bereichMax: number;
  hinweis: string | null;
}

export function parseKfaAntwort(roh: string): KfaErgebnis {
  let inhalt = roh.trim();
  const zaun = inhalt.match(/```(?:json)?\s*([\s\S]*?)```/);
  if (zaun?.[1]) inhalt = zaun[1].trim();
  const start = inhalt.indexOf('{');
  const ende = inhalt.lastIndexOf('}');
  if (start >= 0 && ende > start) inhalt = inhalt.slice(start, ende + 1);
  const geparst = JSON.parse(inhalt) as Record<string, unknown>;
  const kfa = nummer(geparst.kfa_prozent);
  if (kfa === null || kfa <= 0 || kfa > 70) {
    throw new Error('Das Modell konnte den Körperfettanteil nicht sinnvoll schätzen.');
  }
  const min = nummer(geparst.bereich_min);
  const max = nummer(geparst.bereich_max);
  return {
    kfaProzent: kfa,
    bereichMin: min !== null && min < kfa ? min : Math.round((kfa - 1.5) * 10) / 10,
    bereichMax: max !== null && max > kfa ? max : Math.round((kfa + 1.5) * 10) / 10,
    hinweis: text(geparst.hinweis),
  };
}

const KFA_SYSTEM_PROMPT =
  'Du bist ein Sportwissenschaftler. Analysiere das Foto einer Person im Badekleid ' +
  'oder Sportoutfit und schätze den Körperfettanteil anhand der sichtbaren Körperform. ' +
  'Berücksichtige den mitgelieferten Kontext (Größe, Gewicht, Alter, Geschlecht), wenn vorhanden. ' +
  'Antworte AUSSCHLIESSLICH mit JSON in exakt dieser Struktur, ohne Markdown: ' +
  '{"kfa_prozent":0.0,"bereich_min":0.0,"bereich_max":0.0,"hinweis":"kurze Einordnung auf Deutsch"}. ' +
  'bereich_min und bereich_max sind die Grenzen einer realistischen Unsicherheit. ' +
  'Falls keine Person oder keine geeignete Aufnahme zu sehen ist: ' +
  '{"kfa_prozent":0,"hinweis":"Erklärung"}.';

export async function analysiereKfaFoto(
  bildBase64: string,
  konfig: Konfig,
  kontext?: { groesseCm?: number; gewichtKg?: number; alter?: number; geschlecht?: string } | null,
  mimeType: BildMimeType = 'image/jpeg',
  fetchImpl: typeof fetch = fetch,
): Promise<KfaErgebnis> {
  if (!konfig.vision.key) {
    throw new Error('VISION_API_KEY ist nicht konfiguriert.');
  }
  const teile: string[] = ['Schätze den Körperfettanteil auf diesem Foto.'];
  if (kontext) {
    if (kontext.groesseCm) teile.push('Körpergröße: ' + kontext.groesseCm + ' cm.');
    if (kontext.gewichtKg) teile.push('Gewicht: ' + kontext.gewichtKg + ' kg.');
    if (kontext.alter) teile.push('Alter: ' + kontext.alter + ' Jahre.');
    if (kontext.geschlecht) teile.push('Geschlecht: ' + kontext.geschlecht + '.');
  }
  const res = await sendeVisionAnfrage(konfig, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: 'Bearer ' + konfig.vision.key,
    },
    body: JSON.stringify({
      model: konfig.vision.modell,
      temperature: 0.2,
      max_tokens: 512,
      messages: [
        { role: 'system', content: KFA_SYSTEM_PROMPT },
        {
          role: 'user',
          content: [
            { type: 'text', text: teile.join(' ') },
            {
              type: 'image_url',
              image_url: { url: bildDataUri(bildBase64, mimeType) },
            },
          ],
        },
      ],
    }),
  }, fetchImpl);
  if (!res.ok) {
    await visionFehlerProtokoll('KFA-Analyse', res);
    throw visionStatusFehler(res.status);
  }
  const daten = (await res.json()) as {
    choices?: Array<{ message?: { content?: string } }>;
  };
  const inhalt = daten.choices?.[0]?.message?.content;
  if (typeof inhalt !== 'string' || !inhalt.trim()) {
    throw new Error('Das Vision-Modell lieferte keine Antwort.');
  }
  return parseKfaAntwort(inhalt);
}
