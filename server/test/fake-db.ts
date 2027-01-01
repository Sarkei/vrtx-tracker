import type { DbClient } from '../src/db.ts';

export interface FakeZeile {
  [spalte: string]: unknown;
}

function duplicate(): never {
  const error = new Error('duplicate key') as Error & { code?: string };
  error.code = '23505';
  throw error;
}

/** In-Memory-Testdouble für Auth, Profil, Garmin-Tokens und die besten Sync-Routen. */
export class FakeDb implements DbClient {
  users = new Map<number, FakeZeile>();
  tokens = new Map<number, string>();
  /** F7-Bestand für Sync-Konfliktprüfungen: Schlüssel `tabelle|userId|clientId`. */
  syncBestand = new Map<string, FakeZeile>();
  /** F7-Tombstones: Schlüssel `userId|entityType|entityId`, Wert deleted_at. */
  syncTombstones = new Map<string, unknown>();
  garminTage: FakeZeile[] = [];
  queries: Array<{ text: string; params: unknown[] }> = [];
  failure: ((sql: string) => boolean) | null = null;
  connects = 0;
  releases = 0;
  private nextId = 1;

  async connect(): Promise<FakeDb> {
    this.connects += 1;
    return this;
  }

  release(): void {
    this.releases += 1;
  }

  async query(text: string, params: unknown[] = []): Promise<{ rows: FakeZeile[]; rowCount: number }> {
    const sql = text.trim().replace(/\s+/g, ' ');
    this.queries.push({ text, params });
    if (sql === 'BEGIN' || sql === 'COMMIT' || sql === 'ROLLBACK') {
      return { rows: [], rowCount: 0 };
    }
    if (this.failure?.(sql)) {
      throw new Error('Injectierter Datenbankfehler');
    }

    if (sql.startsWith('INSERT INTO users')) {
      const email = String(params[0] ?? '').toLowerCase();
      const garminLogin = sql.includes('garmin_email');
      const garminEmail = garminLogin ? email : null;
      const konflikt = [...this.users.values()].some((user) =>
        user.email === email || (garminEmail != null && user.garmin_email === garminEmail));
      if (konflikt) duplicate();
      const id = this.nextId++;
      const user: FakeZeile = {
        id,
        email,
        passwort_hash: garminLogin ? null : params[1],
        auth_provider: garminLogin ? 'garmin' : 'password',
        display_name: '',
        onboarding_completed: false,
        onboarding_version: 0,
        profile_json: {},
        garmin_email: garminEmail,
      };
      this.users.set(id, user);
      return { rows: [{ id }], rowCount: 1 };
    }

    if (sql.startsWith('SELECT') && sql.includes('FROM users WHERE id = $1')) {
      const user = this.users.get(Number(params[0]));
      return { rows: user ? [{ ...user }] : [], rowCount: user ? 1 : 0 };
    }
    if (sql.startsWith('SELECT') && sql.includes('FROM users WHERE email = $1')) {
      const email = String(params[0] ?? '').toLowerCase();
      const user = [...this.users.values()].find((candidate) => candidate.email === email);
      return { rows: user ? [{ ...user }] : [], rowCount: user ? 1 : 0 };
    }
    if (sql.startsWith('SELECT') && sql.includes('FROM users WHERE garmin_email = $1')) {
      const email = String(params[0] ?? '').toLowerCase();
      const user = [...this.users.values()].find((candidate) => candidate.garmin_email === email);
      return { rows: user ? [{ ...user }] : [], rowCount: user ? 1 : 0 };
    }

    if (sql.startsWith('UPDATE users SET garmin_email')) {
      const user = this.users.get(Number(params[0]));
      if (!user) return { rows: [], rowCount: 0 };
      const email = String(params[1]).toLowerCase();
      const belegt = [...this.users.values()].some((candidate) =>
        candidate.id !== user.id && candidate.garmin_email === email);
      if (belegt) duplicate();
      user.garmin_email = email;
      user.auth_provider = user.passwort_hash ? 'garmin+password' : 'garmin';
      return { rows: [], rowCount: 1 };
    }
    if (sql.startsWith('UPDATE users SET display_name')) {
      const user = this.users.get(Number(params[0]));
      if (!user) return { rows: [], rowCount: 0 };
      user.display_name = params[1];
      user.onboarding_completed = true;
      user.onboarding_version = 1;
      user.profile_json = JSON.parse(String(params[2]));
      return { rows: [], rowCount: 1 };
    }
    if (sql.startsWith('UPDATE users SET passwort_hash')) {
      const user = this.users.get(Number(params[0]));
      if (!user) return { rows: [], rowCount: 0 };
      user.passwort_hash = params[1];
      user.auth_provider = user.garmin_email ? 'garmin+password' : 'password';
      return { rows: [], rowCount: 1 };
    }

    if (sql.startsWith('SELECT tokens_enc FROM garmin_tokens')) {
      const enc = this.tokens.get(Number(params[0]));
      return { rows: enc ? [{ tokens_enc: enc }] : [], rowCount: enc ? 1 : 0 };
    }
    if (sql.startsWith('INSERT INTO garmin_tokens')) {
      this.tokens.set(Number(params[0]), String(params[1]));
      return { rows: [], rowCount: 1 };
    }
    if (sql.startsWith('DELETE FROM garmin_tokens')) {
      this.tokens.delete(Number(params[0]));
      return { rows: [], rowCount: 1 };
    }
    if (sql.startsWith('SELECT deleted_at FROM sync_tombstones')) {
      const deletedAt = this.syncTombstones.get(`${params[0]}|${params[1]}|${params[2]}`);
      return {
        rows: deletedAt != null ? [{ deleted_at: deletedAt }] : [],
        rowCount: deletedAt != null ? 1 : 0,
      };
    }
    if (sql.startsWith('INSERT INTO sync_tombstones')) {
      const schluessel = `${params[0]}|${params[1]}|${params[2]}`;
      const bisher = this.syncTombstones.get(schluessel);
      const neuMs = Date.parse(String(params[3]));
      const altMs = bisher != null ? Date.parse(String(bisher)) : Number.NaN;
      if (!Number.isFinite(altMs) || neuMs >= altMs) {
        this.syncTombstones.set(schluessel, params[3]);
      }
      return { rows: [], rowCount: 1 };
    }
    const bestandTreffer = sql.match(
      /^SELECT updated_at, deleted_at FROM (\w+) WHERE user_id = \$1 AND client_id = \$2$/,
    );
    if (bestandTreffer) {
      const zeile = this.syncBestand.get(`${bestandTreffer[1]}|${params[0]}|${params[1]}`);
      return { rows: zeile ? [{ ...zeile }] : [], rowCount: zeile ? 1 : 0 };
    }
    if (sql.startsWith('INSERT INTO trainings_sess')) {
      return { rows: [{ id: 7 }], rowCount: 1 };
    }
    if (sql.startsWith('INSERT INTO training_vorlagen (')) {
      return { rows: [{ id: 11 }], rowCount: 1 };
    }
    if (sql.startsWith('INSERT INTO mahlzeiten_vorlagen (')) {
      return { rows: [{ id: 12 }], rowCount: 1 };
    }
    if (sql.startsWith('INSERT INTO tages_vorlagen (')) {
      return { rows: [{ id: 13 }], rowCount: 1 };
    }
    if (sql.startsWith('SELECT to_char(datum') && sql.includes('FROM garmin_tage')) {
      const rows = this.garminTage.map((row) => ({ ...row }));
      return { rows, rowCount: rows.length };
    }
    if (sql.startsWith('INSERT INTO garmin_sync_status')) {
      return { rows: [], rowCount: 1 };
    }
    if (sql.startsWith('INSERT INTO garmin_tage') || sql.startsWith('INSERT INTO garmin_schlaf') ||
        sql.startsWith('INSERT INTO garmin_aktivitaeten')) {
      return { rows: [], rowCount: 1 };
    }
    return { rows: [], rowCount: 0 };
  }
}
