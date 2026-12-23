/**
 * AES-256-GCM für Garmin-Zugangsdaten und Tokens. Portiert aus dem
 * Bestandsprojekt (garminLogin.ts): Schlüssel aus JWT_SECRET abgeleitet,
 * Format iv:tag:inhalt in Base64.
 */
import { createCipheriv, createDecipheriv, createHash, randomBytes } from 'crypto';

export function schluesselAusSecret(secret: string): Buffer {
  return createHash('sha256').update(`garmin-credentials:${secret}`).digest();
}

export function verschluesseln(klartext: string, secret: string): string {
  const iv = randomBytes(12);
  const c = createCipheriv('aes-256-gcm', schluesselAusSecret(secret), iv);
  const daten = Buffer.concat([c.update(klartext, 'utf8'), c.final()]);
  return [iv.toString('base64'), c.getAuthTag().toString('base64'), daten.toString('base64')].join(':');
}

export function entschluesseln(geheim: string, secret: string): string {
  const teile = String(geheim).split(':');
  const [ivB, tagB, datenB] = teile;
  if (!ivB || !tagB || !datenB) throw new Error('Verschlüsselte Daten unlesbar.');
  const d = createDecipheriv('aes-256-gcm', schluesselAusSecret(secret), Buffer.from(ivB, 'base64'));
  d.setAuthTag(Buffer.from(tagB, 'base64'));
  return Buffer.concat([d.update(Buffer.from(datenB, 'base64')), d.final()]).toString('utf8');
}
