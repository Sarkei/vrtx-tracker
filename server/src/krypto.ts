/**
 * AES-256-GCM für Garmin-Zugangsdaten und Tokens. Portiert aus dem
 * Bestandsprojekt (garminLogin.ts): Schlüssel aus JWT_SECRET abgeleitet,
 * Format iv:tag:inhalt in Base64.
 *
 * F6: Optional gibt es einen getrennten Schlüssel aus der Env-Variable
 * ENCRYPTION_KEY. Ist sie gesetzt, wird NEU damit verschlüsselt; beim
 * Entschlüsseln wird zuerst der neue Schlüssel versucht und bei einem
 * GCM-Auth-Fehler auf die bisherige Ableitung aus JWT_SECRET
 * zurückgefallen — so bleiben Bestandswerte lesbar, die noch mit der
 * alten Ableitung verschlüsselt wurden (kein Datenverlust beim Umstieg).
 * Ohne ENCRYPTION_KEY bleibt das Verhalten exakt wie bisher.
 */
import { createCipheriv, createDecipheriv, createHash, randomBytes } from 'crypto';

/** Bisherige Ableitung: SHA-256 über `garmin-credentials:<JWT_SECRET>`. */
export function schluesselAusSecret(secret: string): Buffer {
  return createHash('sha256').update(`garmin-credentials:${secret}`).digest();
}

/**
 * Ableitung aus ENCRYPTION_KEY: Ein Base64-Wert, der exakt 32 Byte ergibt,
 * wird direkt als AES-256-Schlüssel genutzt; jeder andere Wert wird per
 * SHA-256 auf 32 Byte gebracht.
 */
export function schluesselAusEncryptionKey(encryptionKey: string): Buffer {
  const wert = encryptionKey.trim();
  const roh = Buffer.from(wert, 'base64');
  if (roh.length === 32) return roh;
  return createHash('sha256').update(`vrtx-encryption:${wert}`).digest();
}

function verschluesselnMit(klartext: string, schluessel: Buffer): string {
  const iv = randomBytes(12);
  const c = createCipheriv('aes-256-gcm', schluessel, iv);
  const daten = Buffer.concat([c.update(klartext, 'utf8'), c.final()]);
  return [iv.toString('base64'), c.getAuthTag().toString('base64'), daten.toString('base64')].join(':');
}

function entschluesselnMit(geheim: string, schluessel: Buffer): string {
  const teile = String(geheim).split(':');
  const [ivB, tagB, datenB] = teile;
  if (!ivB || !tagB || !datenB) throw new Error('Verschlüsselte Daten unlesbar.');
  const d = createDecipheriv('aes-256-gcm', schluessel, Buffer.from(ivB, 'base64'));
  d.setAuthTag(Buffer.from(tagB, 'base64'));
  return Buffer.concat([d.update(Buffer.from(datenB, 'base64')), d.final()]).toString('utf8');
}

export function verschluesseln(
  klartext: string,
  secret: string,
  encryptionKey?: string | null,
): string {
  const schluessel = encryptionKey
    ? schluesselAusEncryptionKey(encryptionKey)
    : schluesselAusSecret(secret);
  return verschluesselnMit(klartext, schluessel);
}

export function entschluesseln(
  geheim: string,
  secret: string,
  encryptionKey?: string | null,
): string {
  if (encryptionKey) {
    try {
      return entschluesselnMit(geheim, schluesselAusEncryptionKey(encryptionKey));
    } catch {
      // GCM-Auth-Fehler: Wert stammt vermutlich noch aus der Zeit vor
      // ENCRYPTION_KEY — mit der alten Ableitung erneut versuchen.
      return entschluesselnMit(geheim, schluesselAusSecret(secret));
    }
  }
  return entschluesselnMit(geheim, schluesselAusSecret(secret));
}
