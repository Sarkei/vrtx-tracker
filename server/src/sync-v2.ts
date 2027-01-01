import express, { type NextFunction, type Request, type RequestHandler, type Response } from 'express';
import { z } from 'zod';
import { inTransaktion, type DbClient } from './db.js';
import { pruefeSyncKonflikt } from './sync-konflikt.js';

type AuthRequest = Request & { userId?: number };

const asyncRoute = (
  fn: (req: AuthRequest, res: Response, next: NextFunction) => Promise<void>,
): RequestHandler => {
  return (req, res, next) => {
    void fn(req as AuthRequest, res, next).catch(next);
  };
};

const satzSchema = z.object({
  name: z.string().min(1).max(200),
  muscleGroup: z.string().max(100).nullish(),
  sortIndex: z.number().int().min(0).max(1000),
  targetSets: z.number().int().min(1).max(30),
  repsMin: z.number().int().min(1).max(200),
  repsMax: z.number().int().min(1).max(200),
  weightKg: z.number().min(0).max(2000).nullish(),
  rpe: z.number().min(0).max(10).nullish(),
  restSec: z.number().int().min(0).max(3600),
  notes: z.string().max(4000).nullish(),
  blockClientId: z.string().min(1).max(80).nullish(),
  blockTyp: z.enum(['single', 'einzeln', 'supersatz', 'zirkel', 'emom', 'amrap']).nullish(),
  blockPosition: z.number().int().min(0).max(1000).nullish(),
  gruppeKey: z.string().max(80).nullish(),
  satzTyp: z.enum(['normal', 'aufwaermen', 'drop', 'restPause', 'cluster']).nullish(),
  workSec: z.number().int().min(1).max(3600).nullish(),
  intervalSec: z.number().int().min(1).max(3600).nullish(),
  rounds: z.number().int().min(1).max(10000).nullish(),
  durationMin: z.number().positive().max(180).nullish(),
  coachText: z.string().max(4000).nullish(),
});

const trainingSchema = z.object({
  vorlagen: z.array(z.object({
    clientId: z.string().min(6).max(80),
    name: z.string().min(1).max(200),
    description: z.string().max(4000).nullish(),
    focus: z.string().max(200).nullish(),
    estimatedMinutes: z.number().int().min(1).max(1000),
    updatedIso: z.string().min(6).max(80).nullish(),
    uebungen: z.array(satzSchema).max(60),
  })).max(50),
});

const itemSchema = z.object({
  foodId: z.number().int().positive().max(1000000000).nullish(),
  name: z.string().min(1).max(200),
  gramm: z.number().min(0).max(100000).nullish(),
  portionAmount: z.number().min(0).max(100000).nullish(),
  portionUnit: z.string().max(30).nullish(),
  kcal: z.number().min(0).max(100000),
  eiweiss: z.number().min(0).max(100000).nullish(),
  kohlenhydrate: z.number().min(0).max(100000).nullish(),
  fett: z.number().min(0).max(100000).nullish(),
  ballaststoffe: z.number().min(0).max(100000).nullish(),
  zucker: z.number().min(0).max(100000).nullish(),
  salz: z.number().min(0).max(100000).nullish(),
  quelle: z.string().min(1).max(80).nullish(),
  kiKonfidenz: z.number().min(0).max(1).nullish(),
  kiHinweis: z.string().max(4000).nullish(),
  sortIndex: z.number().int().min(0).max(1000),
});

const mahlzeitenSchema = z.object({
  vorlagen: z.array(z.object({
    clientId: z.string().min(6).max(80),
    name: z.string().min(1).max(200),
    mahlzeit: z.enum(['fruehstueck', 'mittag', 'abend', 'snack']),
    portionen: z.number().positive().max(1000).nullish(),
    anleitung: z.string().max(20000).nullish(),
    quelle: z.string().max(80).nullish(),
    kiKonfidenz: z.number().min(0).max(1).nullish(),
    kiHinweis: z.string().max(4000).nullish(),
    updatedIso: z.string().min(6).max(80).nullish(),
    items: z.array(itemSchema).max(100),
  })).max(50),
});

const tagesItemSchema = z.object({
  foodId: z.number().int().positive().max(1000000000).nullish(),
  mahlzeit: z.enum(['fruehstueck', 'mittag', 'abend', 'snack']),
  name: z.string().min(1).max(200),
  gramm: z.number().min(0).max(100000).nullish(),
  portionAmount: z.number().min(0).max(100000).nullish(),
  portionUnit: z.string().max(30).nullish(),
  kcal: z.number().min(0).max(100000),
  eiweiss: z.number().min(0).max(100000).nullish(),
  kohlenhydrate: z.number().min(0).max(100000).nullish(),
  fett: z.number().min(0).max(100000).nullish(),
  ballaststoffe: z.number().min(0).max(100000).nullish(),
  zucker: z.number().min(0).max(100000).nullish(),
  salz: z.number().min(0).max(100000).nullish(),
  sortIndex: z.number().int().min(0).max(1000),
});

const tagesvorlagenSchema = z.object({
  vorlagen: z.array(z.object({
    clientId: z.string().min(6).max(80),
    name: z.string().min(1).max(200),
    updatedIso: z.string().min(6).max(80).nullish(),
    items: z.array(tagesItemSchema).max(200),
  })).max(50),
  loeschungen: z.array(z.object({
    clientId: z.string().min(6).max(80),
    deletedIso: z.string().min(6).max(80),
  })).max(200),
});

const loeschSchema = z.object({
  loeschungen: z.array(z.object({
    entityType: z.enum(['session', 'cardio', 'diary', 'training_template', 'meal_template']),
    entityId: z.string().min(6).max(80),
    deletedIso: z.string().min(6).max(80),
  })).max(200),
});

export function registriereSyncV2(args: {
  app: express.Express;
  db: DbClient;
  auth: RequestHandler;
  schreibLimit: RequestHandler;
}): void {
  const { app, db, auth, schreibLimit } = args;

  app.post('/api/sync/trainingsvorlagen', auth, schreibLimit, asyncRoute(async (req, res) => {
    const geparst = trainingSchema.safeParse(req.body);
    if (!geparst.success) {
      res.status(400).json({ fehler: 'Trainingsvorlagen unvollständig oder ungültig.' });
      return;
    }
    const ergebnis = await inTransaktion(db, async (db) => {
      let gespeichert = 0;
      for (const v of geparst.data.vorlagen) {
        // F7-Konfliktregel: älterer Push / Tombstone verliert, kein Upsert.
        if (await pruefeSyncKonflikt(db, {
          tabelle: 'training_vorlagen', entityType: 'training_template',
          userId: req.userId, clientId: v.clientId, updatedIso: v.updatedIso ?? null,
        }) !== 'speichern') continue;
        const r = await db.query(
          `INSERT INTO training_vorlagen (
             user_id, client_id, name, description, focus, estimated_minutes, updated_at, deleted_at
           ) VALUES ($1,$2,$3,$4,$5,$6,COALESCE($7, now()), NULL)
           ON CONFLICT (user_id, client_id) DO UPDATE SET (
             name, description, focus, estimated_minutes, updated_at, deleted_at
           ) = (
             EXCLUDED.name, EXCLUDED.description, EXCLUDED.focus, EXCLUDED.estimated_minutes,
             EXCLUDED.updated_at, NULL
           ) WHERE training_vorlagen.updated_at IS NULL
             OR EXCLUDED.updated_at > training_vorlagen.updated_at
           RETURNING id`,
          [req.userId, v.clientId, v.name, v.description ?? null, v.focus ?? null,
            v.estimatedMinutes, v.updatedIso ?? null],
        );
        const id = r.rows[0]?.id;
        if (typeof id !== 'number') continue;
        await db.query('DELETE FROM training_vorlagen_uebungen WHERE vorlage_id = $1', [id]);
        for (const u of v.uebungen) {
          await db.query(
            `INSERT INTO training_vorlagen_uebungen (
               vorlage_id, name, muscle_group, sort_index, target_sets, reps_min, reps_max,
               weight_kg, rpe, rest_sec, notes, block_client_id, block_typ, block_position,
               gruppe_key, satz_typ, work_sec, interval_sec, rounds, duration_min, coach_text
             ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21)`,
            [id, u.name, u.muscleGroup ?? null, u.sortIndex, u.targetSets, u.repsMin,
              u.repsMax, u.weightKg ?? null, u.rpe ?? null, u.restSec, u.notes ?? null,
              u.blockClientId ?? null, u.blockTyp === 'einzeln' ? 'single' : u.blockTyp ?? 'single',
              u.blockPosition ?? 0, u.gruppeKey ?? null, u.satzTyp ?? 'normal',
              u.workSec ?? null, u.intervalSec ?? null, u.rounds ?? null,
              u.durationMin ?? null, u.coachText ?? null],
          );
        }
        gespeichert += 1;
      }
      return { gespeichert };
    });
    res.json(ergebnis);
  }));

  app.post('/api/sync/mahlzeitenvorlagen', auth, schreibLimit, asyncRoute(async (req, res) => {
    const geparst = mahlzeitenSchema.safeParse(req.body);
    if (!geparst.success) {
      res.status(400).json({ fehler: 'Mahlzeitenvorlagen unvollständig oder ungültig.' });
      return;
    }
    const ergebnis = await inTransaktion(db, async (db) => {
      let gespeichert = 0;
      for (const v of geparst.data.vorlagen) {
        // F7-Konfliktregel: älterer Push / Tombstone verliert, kein Upsert.
        if (await pruefeSyncKonflikt(db, {
          tabelle: 'mahlzeiten_vorlagen', entityType: 'meal_template',
          userId: req.userId, clientId: v.clientId, updatedIso: v.updatedIso ?? null,
        }) !== 'speichern') continue;
        const r = await db.query(
          `INSERT INTO mahlzeiten_vorlagen (
             user_id, client_id, name, mahlzeit, updated_at, deleted_at,
             portionen, anleitung, quelle, ki_konfidenz, ki_hinweis
           ) VALUES ($1,$2,$3,$4,COALESCE($5, now()), NULL,$6,$7,$8,$9,$10)
           ON CONFLICT (user_id, client_id) DO UPDATE SET (
             name, mahlzeit, updated_at, deleted_at, portionen, anleitung,
             quelle, ki_konfidenz, ki_hinweis
           ) = (EXCLUDED.name, EXCLUDED.mahlzeit, EXCLUDED.updated_at, NULL,
             EXCLUDED.portionen, EXCLUDED.anleitung, EXCLUDED.quelle,
             EXCLUDED.ki_konfidenz, EXCLUDED.ki_hinweis)
           WHERE mahlzeiten_vorlagen.updated_at IS NULL
             OR EXCLUDED.updated_at > mahlzeiten_vorlagen.updated_at
           RETURNING id`,
          [req.userId, v.clientId, v.name, v.mahlzeit, v.updatedIso ?? null,
            v.portionen ?? 1, v.anleitung ?? null, v.quelle ?? 'manuell',
            v.kiKonfidenz ?? null, v.kiHinweis ?? null],
        );
        const id = r.rows[0]?.id;
        if (typeof id !== 'number') continue;
        await db.query('DELETE FROM mahlzeiten_vorlagen_items WHERE vorlage_id = $1', [id]);
        for (const i of v.items) {
          await db.query(
            `INSERT INTO mahlzeiten_vorlagen_items (
               vorlage_id, name, gramm, portion_amount, portion_unit, kcal, eiweiss,
               kohlenhydrate, fett, ballaststoffe, zucker, salz, sort_index,
               quelle, ki_konfidenz, ki_hinweis, food_id
             ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17)`,
            [id, i.name, i.gramm ?? null, i.portionAmount ?? null, i.portionUnit ?? null,
              i.kcal, i.eiweiss ?? null, i.kohlenhydrate ?? null, i.fett ?? null,
              i.ballaststoffe ?? null, i.zucker ?? null, i.salz ?? null, i.sortIndex,
              i.quelle ?? 'manuell', i.kiKonfidenz ?? null, i.kiHinweis ?? null,
              i.foodId ?? null],
          );
        }
        gespeichert += 1;
      }
      return { gespeichert };
    });
    res.json(ergebnis);
  }));

  app.post('/api/sync/tagesvorlagen', auth, schreibLimit, asyncRoute(async (req, res) => {
    const geparst = tagesvorlagenSchema.safeParse(req.body);
    if (!geparst.success) {
      res.status(400).json({ fehler: 'Tagesvorlagen unvollständig oder ungültig.' });
      return;
    }
    const ergebnis = await inTransaktion(db, async (db) => {
      let gespeichert = 0;
      for (const v of geparst.data.vorlagen) {
        // F7-Konfliktregel: älterer Push / Tombstone verliert, kein Upsert.
        if (await pruefeSyncKonflikt(db, {
          tabelle: 'tages_vorlagen', entityType: 'day_template',
          userId: req.userId, clientId: v.clientId, updatedIso: v.updatedIso ?? null,
        }) !== 'speichern') continue;
        const r = await db.query(
          `INSERT INTO tages_vorlagen (
             user_id, client_id, name, updated_at, deleted_at
           ) VALUES ($1,$2,$3,COALESCE($4, now()), NULL)
           ON CONFLICT (user_id, client_id) DO UPDATE SET (
             name, updated_at, deleted_at
           ) = (EXCLUDED.name, EXCLUDED.updated_at, NULL)
           WHERE tages_vorlagen.updated_at IS NULL
             OR EXCLUDED.updated_at > tages_vorlagen.updated_at
           RETURNING id`,
          [req.userId, v.clientId, v.name, v.updatedIso ?? null],
        );
        const id = r.rows[0]?.id;
        if (typeof id !== 'number') continue;
        await db.query('DELETE FROM tages_vorlagen_items WHERE vorlage_id = $1', [id]);
        for (const i of v.items) {
          await db.query(
            `INSERT INTO tages_vorlagen_items (
               vorlage_id, food_id, mahlzeit, name, gramm, portion_amount, portion_unit,
               kcal, eiweiss, kohlenhydrate, fett, ballaststoffe, zucker, salz, sort_index
             ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15)`,
            [id, i.foodId ?? null, i.mahlzeit, i.name, i.gramm ?? null,
              i.portionAmount ?? null, i.portionUnit ?? null, i.kcal, i.eiweiss ?? null,
              i.kohlenhydrate ?? null, i.fett ?? null, i.ballaststoffe ?? null,
              i.zucker ?? null, i.salz ?? null, i.sortIndex],
          );
        }
        gespeichert += 1;
      }
      let geloescht = 0;
      for (const l of geparst.data.loeschungen) {
        await db.query(
          `INSERT INTO sync_tombstones (user_id, entity_type, entity_id, deleted_at)
           VALUES ($1,'day_template',$2,$3)
           ON CONFLICT (user_id, entity_type, entity_id) DO UPDATE SET deleted_at = GREATEST(sync_tombstones.deleted_at, EXCLUDED.deleted_at)`,
          [req.userId, l.clientId, l.deletedIso],
        );
        await db.query(
          `UPDATE tages_vorlagen SET deleted_at = $3, updated_at = $3
           WHERE user_id = $1 AND client_id = $2
             AND (updated_at IS NULL OR updated_at <= $3)`,
          [req.userId, l.clientId, l.deletedIso],
        );
        await db.query(
          `DELETE FROM tages_vorlagen_items WHERE vorlage_id IN (
             SELECT id FROM tages_vorlagen WHERE user_id = $1 AND client_id = $2
           )`,
          [req.userId, l.clientId],
        );
        geloescht += 1;
      }
      return { gespeichert, geloescht };
    });
    res.json(ergebnis);
  }));

  app.post('/api/sync/loeschungen', auth, schreibLimit, asyncRoute(async (req, res) => {
    const geparst = loeschSchema.safeParse(req.body);
    if (!geparst.success) {
      res.status(400).json({ fehler: 'Löschaufträge unvollständig oder ungültig.' });
      return;
    }
    const ergebnis = await inTransaktion(db, async (db) => {
      let gespeichert = 0;
      for (const l of geparst.data.loeschungen) {
        await db.query(
          `INSERT INTO sync_tombstones (user_id, entity_type, entity_id, deleted_at)
           VALUES ($1,$2,$3,$4)
           ON CONFLICT (user_id, entity_type, entity_id) DO UPDATE SET deleted_at = GREATEST(sync_tombstones.deleted_at, EXCLUDED.deleted_at)`,
          [req.userId, l.entityType, l.entityId, l.deletedIso],
        );
        const table = {
          session: 'trainings_sess',
          cardio: 'cardio_aktivitaeten',
          diary: 'tagebuch',
          training_template: 'training_vorlagen',
          meal_template: 'mahlzeiten_vorlagen',
        }[l.entityType];
        await db.query(
          'UPDATE ' + table + ` SET deleted_at = $3, updated_at = $3
           WHERE user_id = $1 AND client_id = $2
             AND (updated_at IS NULL OR updated_at <= $3)`,
          [req.userId, l.entityId, l.deletedIso],
        );
        gespeichert += 1;
      }
      return { gespeichert };
    });
    res.json(ergebnis);
  }));
}
