import express, { type NextFunction, type Request, type RequestHandler, type Response } from 'express';
import { z } from 'zod';
import { inTransaktion, type DbClient } from './db.js';
import { pruefeSyncKonflikt } from './sync-konflikt.js';

type AuthRequest = Request & { userId?: number };

const asyncRoute = (
  fn: (req: AuthRequest, res: Response, next: NextFunction) => Promise<void>,
): RequestHandler => (req, res, next) => {
  void fn(req as AuthRequest, res, next).catch(next);
};

const clientId = z.string().min(6).max(80);
const isoString = z.string().min(6).max(80).refine(
  (wert) => Number.isFinite(Date.parse(wert)),
  'Ungültiger ISO-Zeitstempel',
);
const iso = isoString.nullish();
const tag = z.string().regex(/^\d{4}-\d{2}-\d{2}$/);
const jsonFeld = z.union([
  z.string().max(100000).refine((wert) => {
    try { JSON.parse(wert); return true; } catch { return false; }
  }),
  z.record(z.string(), z.unknown()),
  z.array(z.unknown()),
]).nullish();
const loeschungen = z.array(z.object({
  clientId,
  deletedIso: isoString,
})).max(200).default([]);

function jsonParam(wert: unknown): string | null {
  if (wert == null) return null;
  return typeof wert === 'string' ? wert : JSON.stringify(wert);
}

const planSchema = z.object({
  clientId,
  name: z.string().min(1).max(200),
  typ: z.enum(['laufen', 'radfahren', 'wandern', 'sonstiges']),
  tagYmd: tag.nullish(),
  zieldistanzM: z.number().min(0).max(10000000).nullish(),
  zieldauerS: z.number().int().min(0).max(86400).nullish(),
  intensitaetJson: jsonFeld,
  status: z.string().min(1).max(40).nullish(),
  quelle: z.string().min(1).max(80).nullish(),
  readinessHinweis: z.string().max(4000).nullish(),
  updatedIso: iso,
});

const routenSchema = z.object({
  clientId,
  name: z.string().min(1).max(200),
  profil: z.enum(['rennrad', 'gravel', 'mountainbike', 'wandern']),
  startUndZielKoordinaten: jsonFeld,
  waypointsJson: jsonFeld,
  zielDistanzM: z.number().min(0).max(10000000).nullish(),
  tatsaechlicheDistanzM: z.number().min(0).max(10000000).nullish(),
  dauerS: z.number().int().min(0).max(604800).nullish(),
  shape: z.string().max(2000000).nullish(),
  manoeverJson: jsonFeld,
  attribution: z.string().min(1).max(500).nullish(),
  updatedIso: iso,
});

const readinessSchema = z.object({
  clientId,
  tagYmd: tag,
  schlafDauerS: z.number().int().min(0).max(86400).nullish(),
  schlafQualitaet: z.number().int().min(1).max(5).nullish(),
  symptomeJson: jsonFeld,
  stress: z.number().int().min(1).max(5).nullish(),
  muskelkater: z.number().int().min(1).max(5).nullish(),
  score: z.number().int().min(0).max(100).nullish(),
  empfehlung: z.enum(['keineDaten', 'normal', 'reduzieren', 'verschieben', 'pause']).nullish(),
  erklaerung: z.string().max(20000).nullish(),
  nutzerEntscheidung: z.string().max(40).nullish(),
  updatedIso: iso,
});

async function deleteEntity(
  db: DbClient,
  userId: number | undefined,
  table: 'cardio_plaene' | 'cardio_routen' | 'readiness_checks',
  entityType: 'cardio_plan' | 'cardio_route' | 'readiness_check',
  eintrag: { clientId: string; deletedIso: string },
): Promise<void> {
  await db.query(
    `INSERT INTO sync_tombstones (user_id, entity_type, entity_id, deleted_at)
     VALUES ($1,$2,$3,$4)
     ON CONFLICT (user_id, entity_type, entity_id) DO UPDATE SET deleted_at = GREATEST(sync_tombstones.deleted_at, EXCLUDED.deleted_at)`,
    [userId, entityType, eintrag.clientId, eintrag.deletedIso],
  );
  await db.query(
    'UPDATE ' + table + ` SET deleted_at = $3, updated_at = $3
     WHERE user_id = $1 AND client_id = $2
       AND (updated_at IS NULL OR updated_at <= $3)`,
    [userId, eintrag.clientId, eintrag.deletedIso],
  );
}

export function registriereSync21(args: {
  app: express.Express;
  db: DbClient;
  auth: RequestHandler;
  schreibLimit: RequestHandler;
}): void {
  const { app, db, auth, schreibLimit } = args;

  app.post('/api/sync/cardio-plaene', auth, schreibLimit, asyncRoute(async (req, res) => {
    const geparst = z.object({
      plaene: z.array(planSchema).max(100),
      loeschungen,
    }).safeParse(req.body);
    if (!geparst.success) {
      res.status(400).json({ fehler: 'Cardio-Pläne unvollständig oder ungültig.' });
      return;
    }
    const ergebnis = await inTransaktion(db, async (tx) => {
      let gespeichert = 0;
      for (const p of geparst.data.plaene) {
        // F7-Konfliktregel: älterer Push / Tombstone verliert, kein Upsert.
        if (await pruefeSyncKonflikt(tx, {
          tabelle: 'cardio_plaene', entityType: 'cardio_plan',
          userId: req.userId, clientId: p.clientId, updatedIso: p.updatedIso ?? null,
        }) !== 'speichern') continue;
        await tx.query(
          `INSERT INTO cardio_plaene (
             user_id, client_id, name, typ, tag_ymd, zieldistanz_m, zieldauer_s,
             intensitaet_json, status, quelle, readiness_hinweis, updated_at, deleted_at
           ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8::jsonb,$9,$10,$11,COALESCE($12, now()),NULL)
           ON CONFLICT (user_id, client_id) DO UPDATE SET (
             name, typ, tag_ymd, zieldistanz_m, zieldauer_s, intensitaet_json,
             status, quelle, readiness_hinweis, updated_at, deleted_at
           ) = (
             EXCLUDED.name, EXCLUDED.typ, EXCLUDED.tag_ymd, EXCLUDED.zieldistanz_m,
             EXCLUDED.zieldauer_s, EXCLUDED.intensitaet_json, EXCLUDED.status,
             EXCLUDED.quelle, EXCLUDED.readiness_hinweis, EXCLUDED.updated_at, NULL
           ) WHERE cardio_plaene.updated_at IS NULL
             OR EXCLUDED.updated_at > cardio_plaene.updated_at`,
          [req.userId, p.clientId, p.name, p.typ, p.tagYmd ?? null,
            p.zieldistanzM ?? null, p.zieldauerS ?? null, jsonParam(p.intensitaetJson),
            p.status ?? 'geplant', p.quelle ?? 'manuell', p.readinessHinweis ?? null,
            p.updatedIso ?? null],
        );
        gespeichert += 1;
      }
      let geloescht = 0;
      for (const l of geparst.data.loeschungen) {
        await deleteEntity(tx, req.userId, 'cardio_plaene', 'cardio_plan', l);
        geloescht += 1;
      }
      return { gespeichert, geloescht };
    });
    res.json(ergebnis);
  }));

  app.post('/api/sync/cardio-routen', auth, schreibLimit, asyncRoute(async (req, res) => {
    const geparst = z.object({
      routen: z.array(routenSchema).max(100),
      loeschungen,
    }).safeParse(req.body);
    if (!geparst.success) {
      res.status(400).json({ fehler: 'Cardio-Routen unvollständig oder ungültig.' });
      return;
    }
    const ergebnis = await inTransaktion(db, async (tx) => {
      let gespeichert = 0;
      for (const r of geparst.data.routen) {
        // F7-Konfliktregel: älterer Push / Tombstone verliert, kein Upsert.
        if (await pruefeSyncKonflikt(tx, {
          tabelle: 'cardio_routen', entityType: 'cardio_route',
          userId: req.userId, clientId: r.clientId, updatedIso: r.updatedIso ?? null,
        }) !== 'speichern') continue;
        await tx.query(
          `INSERT INTO cardio_routen (
             user_id, client_id, name, profil, start_und_ziel_koordinaten,
             waypoints_json, ziel_distanz_m, tatsaechliche_distanz_m, dauer_s,
             shape, manoever_json, attribution, updated_at, deleted_at
           ) VALUES ($1,$2,$3,$4,$5::jsonb,$6::jsonb,$7,$8,$9,$10,$11::jsonb,$12,COALESCE($13, now()),NULL)
           ON CONFLICT (user_id, client_id) DO UPDATE SET (
             name, profil, start_und_ziel_koordinaten, waypoints_json,
             ziel_distanz_m, tatsaechliche_distanz_m, dauer_s, shape,
             manoever_json, attribution, updated_at, deleted_at
           ) = (
             EXCLUDED.name, EXCLUDED.profil, EXCLUDED.start_und_ziel_koordinaten,
             EXCLUDED.waypoints_json, EXCLUDED.ziel_distanz_m,
             EXCLUDED.tatsaechliche_distanz_m, EXCLUDED.dauer_s, EXCLUDED.shape,
             EXCLUDED.manoever_json, EXCLUDED.attribution, EXCLUDED.updated_at, NULL
           ) WHERE cardio_routen.updated_at IS NULL
             OR EXCLUDED.updated_at > cardio_routen.updated_at`,
          [req.userId, r.clientId, r.name, r.profil,
            jsonParam(r.startUndZielKoordinaten), jsonParam(r.waypointsJson),
            r.zielDistanzM ?? null, r.tatsaechlicheDistanzM ?? null, r.dauerS ?? null,
            r.shape ?? null, jsonParam(r.manoeverJson),
            r.attribution ?? 'OpenStreetMap contributors', r.updatedIso ?? null],
        );
        gespeichert += 1;
      }
      let geloescht = 0;
      for (const l of geparst.data.loeschungen) {
        await deleteEntity(tx, req.userId, 'cardio_routen', 'cardio_route', l);
        geloescht += 1;
      }
      return { gespeichert, geloescht };
    });
    res.json(ergebnis);
  }));

  app.post('/api/sync/readiness', auth, schreibLimit, asyncRoute(async (req, res) => {
    const geparst = z.object({
      checks: z.array(readinessSchema).max(100),
      loeschungen,
    }).safeParse(req.body);
    if (!geparst.success) {
      res.status(400).json({ fehler: 'Readiness-Daten unvollständig oder ungültig.' });
      return;
    }
    const ergebnis = await inTransaktion(db, async (tx) => {
      let gespeichert = 0;
      for (const c of geparst.data.checks) {
        // F7-Konfliktregel: älterer Push / Tombstone verliert, kein Upsert.
        if (await pruefeSyncKonflikt(tx, {
          tabelle: 'readiness_checks', entityType: 'readiness_check',
          userId: req.userId, clientId: c.clientId, updatedIso: c.updatedIso ?? null,
        }) !== 'speichern') continue;
        await tx.query(
          `INSERT INTO readiness_checks (
             user_id, client_id, tag_ymd, schlaf_dauer_s, schlaf_qualitaet,
             symptome_json, stress, muskelkater, score, empfehlung, erklaerung,
             nutzer_entscheidung, updated_at, deleted_at
           ) VALUES ($1,$2,$3,$4,$5,$6::jsonb,$7,$8,$9,$10,$11,$12,COALESCE($13, now()),NULL)
           ON CONFLICT (user_id, client_id) DO UPDATE SET (
             tag_ymd, schlaf_dauer_s, schlaf_qualitaet, symptome_json, stress,
             muskelkater, score, empfehlung, erklaerung, nutzer_entscheidung,
             updated_at, deleted_at
           ) = (
             EXCLUDED.tag_ymd, EXCLUDED.schlaf_dauer_s, EXCLUDED.schlaf_qualitaet,
             EXCLUDED.symptome_json, EXCLUDED.stress, EXCLUDED.muskelkater,
             EXCLUDED.score, EXCLUDED.empfehlung, EXCLUDED.erklaerung,
             EXCLUDED.nutzer_entscheidung, EXCLUDED.updated_at, NULL
           ) WHERE readiness_checks.updated_at IS NULL
             OR EXCLUDED.updated_at > readiness_checks.updated_at`,
          [req.userId, c.clientId, c.tagYmd, c.schlafDauerS ?? null,
            c.schlafQualitaet ?? null, jsonParam(c.symptomeJson), c.stress ?? null,
            c.muskelkater ?? null, c.score ?? null, c.empfehlung ?? null,
            c.erklaerung ?? null, c.nutzerEntscheidung ?? null, c.updatedIso ?? null],
        );
        gespeichert += 1;
      }
      let geloescht = 0;
      for (const l of geparst.data.loeschungen) {
        await deleteEntity(tx, req.userId, 'readiness_checks', 'readiness_check', l);
        geloescht += 1;
      }
      return { gespeichert, geloescht };
    });
    res.json(ergebnis);
  }));
}
