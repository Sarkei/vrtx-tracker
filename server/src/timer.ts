/**
 * Hintergrundzeitplan: heute alle 10 Minuten, vollständige Werte und gestern
 * nur alle sechs Stunden. Ohne gültige Tokens wird nie neu angemeldet.
 */
import type { Konfig } from './config.js';
import type { DbClient } from './db.js';
import { entschluesseln } from './krypto.js';
import { garminFehlerKurz, tagVoll, type GarminEndpunktReport } from './garmin.js';
import { verarbeiteUserJobs } from './garmin-write.js';
import {
  schlafSpeichern,
  syncStatusSpeichern,
  tagSpeichern,
  tokensSpeichern,
} from './garmin-store.js';

function ymdHeute(): string {
  return new Date().toLocaleDateString('sv-SE', { timeZone: 'Europe/Berlin' });
}

function ymdGestern(): string {
  const d = new Date();
  d.setDate(d.getDate() - 1);
  return d.toLocaleDateString('sv-SE', { timeZone: 'Europe/Berlin' });
}

export function hintergrundPlan(jetzt: Date): { heuteLeicht: boolean; gestern: boolean } {
  const teile = new Intl.DateTimeFormat('en-GB', {
    timeZone: 'Europe/Berlin',
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23',
  }).formatToParts(jetzt);
  const stunde = Number(teile.find((teil) => teil.type === 'hour')?.value ?? 0);
  const minute = Number(teile.find((teil) => teil.type === 'minute')?.value ?? 0);
  const vollstaendig = minute === 0 && stunde % 6 === 0;
  return { heuteLeicht: !vollstaendig, gestern: vollstaendig };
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
      const userId = zeile.user_id;
      try {
        let tokens = entschluesseln(zeile.tokens_enc, konfig.jwtSecret, konfig.encryptionKey);
        const refreshSpeichern = async (neu: string): Promise<void> => {
          tokens = neu;
          await tokensSpeichern(db, userId, neu, konfig.jwtSecret, konfig.encryptionKey);
        };
        const plan = hintergrundPlan(new Date());
        const berichte: GarminEndpunktReport[] = [];
        const heute = await tagVoll(tokens, ymdHeute(), { leicht: plan.heuteLeicht }, refreshSpeichern);
        await tagSpeichern(db, userId, heute);
        await verarbeiteUserJobs(konfig, db, userId).catch((e: unknown) => {
          console.warn('[timer] Write-Back für Nutzer ' + userId + ' fehlgeschlagen:', garminFehlerKurz(e));
        });
        await schlafSpeichern(db, userId, heute);
        berichte.push(...(heute.berichte ?? []).map((bericht) => ({
          ...bericht,
          datum: bericht.datum ?? heute.date,
        })));
        if (plan.gestern) {
          const gestern = await tagVoll(tokens, ymdGestern(), { leicht: true }, refreshSpeichern);
          await tagSpeichern(db, userId, gestern);
          await schlafSpeichern(db, userId, gestern);
          berichte.push(...(gestern.berichte ?? []).map((bericht) => ({
            ...bericht,
            datum: bericht.datum ?? gestern.date,
          })));
        }
        const fehlerhafte = berichte.filter((bericht) => !bericht.ok);
        if (fehlerhafte.length > 0) fehler += 1;
        await syncStatusSpeichern(
          db,
          userId,
          berichte,
          fehlerhafte.length > 0 ? 'Ein oder mehrere Garmin-Endpunkte waren nicht erreichbar.' : null,
        );
      } catch (e) {
        fehler += 1;
        const meldung = garminFehlerKurz(e);
        console.warn(`[timer] Garmin-Tick für Nutzer ${userId} fehlgeschlagen:`, meldung);
        await syncStatusSpeichern(db, userId, [{
          endpunkt: 'Hintergrundabruf',
          ok: false,
          fehler: meldung,
        }], meldung).catch(() => undefined);
      }
    }
  } finally {
    laufend = false;
  }
  return { nutzer, fehler };
}

export function starteHintergrundZeitplan(konfig: Konfig, db: DbClient): void {
  const alle10 = setInterval(() => {
    void tick(konfig, db);
  }, 10 * 60_000);
  alle10.unref();
  /* Erster Lauf fünf Sekunden nach dem Start, damit der Health-Poll zuerst grün sieht. */
  setTimeout(() => {
    void tick(konfig, db);
  }, 5000).unref();
}
