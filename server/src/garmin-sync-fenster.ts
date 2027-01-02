/** Freshness-Regel des Garmin-Syncs: Tage, deren gespeicherte Zeile
 * jünger als FRISCH_MS ist, werden nicht erneut von Garmin geholt —
 * außer heute und gestern: Der laufende Tag ändert sich ständig, und
 * gestern wird erst am Folgetag endgültig (Schlaf der Nacht,
 * Tages-Endsummen). */
export const FRISCH_MS = 24 * 60 * 60_000;

export function tagWirdUebersprungen(
  datum: string,
  aktualisiertMs: number,
  jetztMs: number,
  heuteYmd: string,
  gesternYmd: string,
): boolean {
  if (datum >= gesternYmd) return false;
  if (!Number.isFinite(aktualisiertMs)) return false;
  return jetztMs - aktualisiertMs < FRISCH_MS;
}
