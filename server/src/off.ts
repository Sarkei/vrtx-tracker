/**
 * OpenFoodFacts als Lebensmitteldatenbank: Suche, Barcode-Abruf,
 * Normalisierung auf 100 g Nährwerte.
 */
export interface OffLebensmittel {
  id: string;
  name: string;
  marke: string | null;
  barcode: string | null;
  kcal100: number | null;
  eiweiss100: number | null;
  kohlen100: number | null;
  fett100: number | null;
  ballaststoffe100: number | null;
  zucker100: number | null;
  salz100: number | null;
  portionG: number | null;
}

const UA = 'VRTX-Tracker/1.0 (selbst gehostet; Kontakt über die App)';

function zahl(v: unknown): number | null {
  if (typeof v === 'number' && Number.isFinite(v) && v >= 0) return v;
  if (typeof v === 'string' && v.trim() !== '') {
    const n = Number(v);
    if (Number.isFinite(n) && n >= 0) return n;
  }
  return null;
}

export function normalisiere(p: Record<string, unknown>): OffLebensmittel | null {
  const nutriments = (p.nutriments ?? {}) as Record<string, unknown>;
  const kcal =
    zahl(nutriments['energy-kcal_100g']) ??
    (zahl(nutriments['energy_100g']) != null
      ? Math.round(((zahl(nutriments['energy_100g']) ?? 0) / 4.184) * 10) / 10
      : null);
  const name =
    (typeof p.product_name_de === 'string' && p.product_name_de) ||
    (typeof p.product_name === 'string' && p.product_name) ||
    (typeof p.generic_name === 'string' && p.generic_name) ||
    '';
  if (!name && kcal == null) return null;
  const portionRoh = typeof p.serving_size === 'string' ? p.serving_size : '';
  const portionMatch = portionRoh.match(/([\d.,]+)\s*g/i);
  const portionG = portionMatch
    ? Number(String(portionMatch[1]).replace(',', '.'))
    : null;
  return {
    id: String(p.id ?? p.code ?? ''),
    name: name || 'Unbenanntes Produkt',
    marke: typeof p.brands === 'string' ? p.brands.split(',')[0]?.trim() ?? null : null,
    barcode: typeof p.code === 'string' ? p.code : null,
    kcal100: kcal,
    eiweiss100: zahl(nutriments['proteins_100g']),
    kohlen100: zahl(nutriments['carbohydrates_100g']),
    fett100: zahl(nutriments['fat_100g']),
    ballaststoffe100: zahl(nutriments['fiber_100g']),
    zucker100: zahl(nutriments['sugars_100g']),
    salz100: zahl(nutriments['salt_100g']),
    portionG: portionG != null && portionG > 0 ? portionG : null,
  };
}

export async function offSuche(begriff: string, sprache = 'de'): Promise<OffLebensmittel[]> {
  const url =
    `https://world.openfoodfacts.org/cgi/search.pl?search_terms=${encodeURIComponent(begriff)}` +
    `&search_simple=1&action=process&json=1&page_size=24&fields=` +
    encodeURIComponent(
      'code,id,product_name,product_name_de,generic_name,brands,serving_size,nutriments',
    );
  const res = await fetch(url, { headers: { 'User-Agent': UA, 'Accept-Language': sprache } });
  if (!res.ok) throw new Error(`OpenFoodFacts-Suche fehlgeschlagen (${res.status}).`);
  const daten = (await res.json()) as { products?: Array<Record<string, unknown>> };
  const liste = Array.isArray(daten.products) ? daten.products : [];
  return liste
    .map(normalisiere)
    .filter((l): l is OffLebensmittel => l !== null && l.kcal100 != null)
    .slice(0, 20);
}

export async function offBarcode(code: string): Promise<OffLebensmittel | null> {
  const url = `https://world.openfoodfacts.org/api/v2/product/${encodeURIComponent(code)}.json`;
  const res = await fetch(url, { headers: { 'User-Agent': UA } });
  if (!res.ok) return null;
  const daten = (await res.json()) as { status?: number; product?: Record<string, unknown> };
  if (daten.status !== 1 || !daten.product) return null;
  return normalisiere(daten.product);
}
