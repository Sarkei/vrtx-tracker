/**
 * Foto-Analyse von Gerichten über ein OpenAI-kompatibles Vision-Modell
 * (Standard: Mistral Pixtral, konfigurierbar über die Umgebung). Der Server
 * erzwingt ein striktes JSON-Schema und normalisiert die Antwort.
 */
import type { Konfig } from './config.js';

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
): Promise<VisionErgebnis> {
  if (!konfig.vision.key) {
    throw new Error('VISION_API_KEY ist nicht konfiguriert.');
  }
  const nutzerText =
    'Analysiere dieses Gericht.' +
    (nutzerHinweis ? ` Nutzerhinweis: ${nutzerHinweis}` : '');
  const res = await fetch(konfig.vision.url, {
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
              image_url: { url: `data:image/jpeg;base64,${bildBase64}` },
            },
          ],
        },
      ],
    }),
  });
  if (!res.ok) {
    const body = await res.text().catch(() => '');
    throw new Error(
      `Vision-Modell antwortete mit ${res.status}${body ? `: ${body.slice(0, 200)}` : '.'}`,
    );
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
  const res = await fetch(konfig.vision.url, {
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
              image_url: { url: 'data:image/jpeg;base64,' + bildBase64 },
            },
          ],
        },
      ],
    }),
  });
  if (!res.ok) {
    const body = await res.text().catch(() => '');
    throw new Error(
      'Vision-Modell antwortete mit ' + res.status + (body ? ': ' + body.slice(0, 200) : '.'),
    );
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
