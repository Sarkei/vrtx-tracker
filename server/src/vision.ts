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
