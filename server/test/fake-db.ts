import type { DbClient } from '../src/db.ts';

export interface FakeZeile {
  [spalte: string]: unknown;
}

/** F4: Wertet den Zeit-Ausdruck des Pulls (Spalte oder COALESCE(...)) aus. */
function zeitAusdruckMs(zeile: FakeZeile, ausdruck: string): number | null {
  const spalten = ausdruck.startsWith('COALESCE(')
    ? ausdruck.slice('COALESCE('.length, -1).split(',').map((s) => s.trim())
    : [ausdruck.trim()];
  for (const spalte of spalten) {
    const wert = zeile[spalte];
    if (wert == null) continue;
    const ms = wert instanceof Date ? wert.getTime() : Date.parse(String(wert));
    return Number.isFinite(ms) ? ms : null;
  }
  return null;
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
  /** F6: Refresh-Tokens, Schlüssel ist der Token-Hash (wie in Postgres). */
  refreshTokens = new Map<string, FakeZeile>();
  private nextRefreshId = 1;
  /** F7-Bestand für Sync-Konfliktprüfungen: Schlüssel `tabelle|userId|clientId`. */
  syncBestand = new Map<string, FakeZeile>();
  /** F7-Tombstones: Schlüssel `userId|entityType|entityId`, Wert deleted_at. */
  syncTombstones = new Map<string, unknown>();
  garminTage: FakeZeile[] = [];
  /** F4: generische Tabellenzeilen für Pull/Export, Schlüssel Tabellenname. */
  tabellen = new Map<string, FakeZeile[]>();
  /** F4: Garmin-Token-Aktualisierungszeit je User (nur Zeit, nie Tokeninhalt). */
  garminTokenAktualisiert = new Map<number, unknown>();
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
        token_version: 0,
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
    if (sql.startsWith('UPDATE users SET token_version')) {
      const user = this.users.get(Number(params[0]));
      if (!user) return { rows: [], rowCount: 0 };
      user.token_version = Number(user.token_version ?? 0) + 1;
      return { rows: [{ token_version: user.token_version }], rowCount: 1 };
    }
    if (sql.startsWith('UPDATE users SET passwort_hash')) {
      const user = this.users.get(Number(params[0]));
      if (!user) return { rows: [], rowCount: 0 };
      user.passwort_hash = params[1];
      user.auth_provider = user.garmin_email ? 'garmin+password' : 'password';
      return { rows: [], rowCount: 1 };
    }

    if (sql.startsWith('INSERT INTO refresh_tokens')) {
      const hash = String(params[1]);
      if (this.refreshTokens.has(hash)) duplicate();
      const zeile: FakeZeile = {
        id: this.nextRefreshId++,
        user_id: Number(params[0]),
        token_hash: hash,
        ablauf: params[2],
        widerrufen: false,
      };
      this.refreshTokens.set(hash, zeile);
      return { rows: [{ id: zeile.id }], rowCount: 1 };
    }
    if (sql.startsWith('SELECT') && sql.includes('FROM refresh_tokens WHERE token_hash = $1')) {
      const zeile = this.refreshTokens.get(String(params[0]));
      return { rows: zeile ? [{ ...zeile }] : [], rowCount: zeile ? 1 : 0 };
    }
    if (sql.startsWith('UPDATE refresh_tokens SET widerrufen = true WHERE user_id')) {
      let n = 0;
      for (const zeile of this.refreshTokens.values()) {
        if (zeile.user_id === Number(params[0]) && !zeile.widerrufen) {
          zeile.widerrufen = true;
          n += 1;
        }
      }
      return { rows: [], rowCount: n };
    }
    if (sql.startsWith('UPDATE refresh_tokens SET widerrufen')) {
      const zeile = [...this.refreshTokens.values()].find((z) => z.id === Number(params[0]));
      if (zeile) zeile.widerrufen = true;
      return { rows: [], rowCount: zeile ? 1 : 0 };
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
    if (sql.startsWith('SELECT user_id, aktualisiert FROM garmin_tokens')) {
      const userId = Number(params[0]);
      const vorhanden = this.tokens.has(userId);
      return {
        rows: vorhanden
          ? [{ user_id: userId, aktualisiert: this.garminTokenAktualisiert.get(userId) ?? null }]
          : [],
        rowCount: vorhanden ? 1 : 0,
      };
    }
    const pullTreffer = sql.match(
      /^SELECT \* FROM (\w+) WHERE user_id = \$1 AND \(\$2::timestamptz IS NULL OR (.+) > \$2\)$/,
    );
    if (pullTreffer) {
      const tabelle = pullTreffer[1]!;
      const seitMs = params[1] == null ? null : Date.parse(String(params[1]));
      if (tabelle === 'sync_tombstones') {
        const rows: FakeZeile[] = [];
        for (const [schluessel, deletedAt] of this.syncTombstones) {
          const [userIdText, entityType, ...rest] = schluessel.split('|');
          if (Number(userIdText) !== Number(params[0])) continue;
          const ms = deletedAt instanceof Date
            ? deletedAt.getTime()
            : Date.parse(String(deletedAt));
          if (seitMs != null && !(Number.isFinite(ms) && ms > seitMs)) continue;
          rows.push({
            user_id: Number(userIdText),
            entity_type: entityType,
            entity_id: rest.join('|'),
            deleted_at: deletedAt,
          });
        }
        return { rows, rowCount: rows.length };
      }
      const rows = (this.tabellen.get(tabelle) ?? [])
        .filter((zeile) => Number(zeile.user_id) === Number(params[0]))
        .filter((zeile) => {
          if (seitMs == null) return true;
          const ms = zeitAusdruckMs(zeile, pullTreffer[2]!);
          return ms != null && ms > seitMs;
        })
        .map((zeile) => ({ ...zeile }));
      return { rows, rowCount: rows.length };
    }
    const kindTreffer = sql.match(/^SELECT \* FROM (\w+) WHERE (\w+) = \$1$/);
    if (kindTreffer) {
      const rows = (this.tabellen.get(kindTreffer[1]!) ?? [])
        .filter((zeile) => zeile[kindTreffer[2]!] === params[0])
        .map((zeile) => ({ ...zeile }));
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
