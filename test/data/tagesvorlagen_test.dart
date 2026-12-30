import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/util.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/data/tagesvorlagen.dart';

Future<DiaryEntry> _eintrag(
  AppDb db,
  String mahlzeit,
  String name,
  double kcal,
) async {
  final id = await db
      .into(db.diaryEntries)
      .insert(
        DiaryEntriesCompanion.insert(
          clientId: neueEindeutigeClientId('quelle'),
          foodId: const Value(7),
          tagYmd: '2026-12-28',
          mahlzeit: mahlzeit,
          name: name,
          gramm: const Value(125.5),
          portionAmount: const Value(1.5),
          portionUnit: const Value('Portion'),
          kcal: kcal,
          eiweiss: const Value(12.5),
          kohlenhydrate: const Value(30.25),
          fett: const Value(8.75),
          ballaststoffe: const Value(4.5),
          zucker: const Value(3.25),
          salz: const Value(0.75),
          updatedAt: Value(DateTime.utc(2026, 12, 28, 8)),
        ),
      );
  return (db.select(
    db.diaryEntries,
  )..where((t) => t.id.equals(id))).getSingle();
}

void main() {
  test(
    'Tagesvorlage speichert alle vier Mahlzeiten mit Portionen und Nährwerten',
    () async {
      final db = AppDb(NativeDatabase.memory());
      addTearDown(db.close);
      await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 12)), () async {
        final eintraege = <DiaryEntry>[
          await _eintrag(db, 'fruehstueck', 'Haferflocken', 300),
          await _eintrag(db, 'mittag', 'Reis mit Gemüse', 600),
          await _eintrag(db, 'abend', 'Ofenlachs', 500),
          await _eintrag(db, 'snack', 'Skyr', 150),
        ];

        final id = await tagesvorlageSpeichern(
          db,
          name: '  Mein voller Tag  ',
          eintraege: eintraege,
        );
        final vorlage = await (db.select(
          db.dayTemplates,
        )..where((t) => t.id.equals(id))).getSingle();
        final items =
            await (db.select(db.dayTemplateItems)
                  ..where((t) => t.templateId.equals(id))
                  ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
                .get();

        expect(vorlage.name, 'Mein voller Tag');
        expect(vorlage.synced, isFalse);
        expect(items, hasLength(4));
        expect(items.map((i) => i.mahlzeit), mahlzeiten);
        expect(items.map((i) => i.name), eintraege.map((e) => e.name));
        for (var index = 0; index < items.length; index++) {
          final item = items[index];
          final quelle = eintraege[index];
          expect(item.foodId, 7);
          expect(item.gramm, 125.5);
          expect(item.portionAmount, 1.5);
          expect(item.portionUnit, 'Portion');
          expect(item.kcal, quelle.kcal);
          expect(item.eiweiss, 12.5);
          expect(item.kohlenhydrate, 30.25);
          expect(item.fett, 8.75);
          expect(item.ballaststoffe, 4.5);
          expect(item.zucker, 3.25);
          expect(item.salz, 0.75);
          expect(item.sortIndex, index);
        }
      });
    },
  );

  test(
    'Anwenden erhält Bestände und erzeugt bei fester Uhr eindeutige neue IDs',
    () async {
      final db = AppDb(NativeDatabase.memory());
      addTearDown(db.close);
      await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 12)), () async {
        final quelle = await _eintrag(db, 'fruehstueck', 'Haferflocken', 300);
        final id = await tagesvorlageSpeichern(
          db,
          name: 'Frühstück',
          eintraege: [quelle],
        );
        final vorlage = await (db.select(
          db.dayTemplates,
        )..where((t) => t.id.equals(id))).getSingle();
        final items = await (db.select(
          db.dayTemplateItems,
        )..where((t) => t.templateId.equals(id))).get();
        await db
            .into(db.diaryEntries)
            .insert(
              DiaryEntriesCompanion.insert(
                clientId: 'bestand-unveraendert',
                tagYmd: '2026-12-29',
                mahlzeit: 'abend',
                name: 'Bestand',
                kcal: 450,
              ),
            );

        expect(
          await tagesvorlageAnwenden(
            db,
            vorlage: vorlage,
            items: items,
            tagYmd: '2026-12-29',
          ),
          1,
        );
        expect(
          await tagesvorlageAnwenden(
            db,
            vorlage: vorlage,
            items: items,
            tagYmd: '2026-12-29',
          ),
          1,
        );

        final ziel = await (db.select(
          db.diaryEntries,
        )..where((t) => t.tagYmd.equals('2026-12-29'))).get();
        expect(ziel, hasLength(3));
        expect(
          ziel.where((e) => e.clientId == 'bestand-unveraendert'),
          hasLength(1),
        );
        final neueIds = ziel
            .where((e) => e.clientId != 'bestand-unveraendert')
            .map((e) => e.clientId)
            .toList();
        expect(neueIds.toSet(), hasLength(2));
        expect(neueIds, everyElement(startsWith('e_')));
        expect(ziel.where((e) => e.name == 'Haferflocken').map((e) => e.kcal), [
          300,
          300,
        ]);
        expect(await db.select(db.diaryEntries).get(), hasLength(4));
      });
    },
  );

  test('Löschen soft-deleted Vorlage und Items, lässt Tagebuch und Tombstone korrekt', () async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 12)), () async {
      final quelle = await _eintrag(db, 'snack', 'Skyr', 150);
      final id = await tagesvorlageSpeichern(
        db,
        name: 'Snack',
        eintraege: [quelle],
      );
      final vorlage = await (db.select(
        db.dayTemplates,
      )..where((t) => t.id.equals(id))).getSingle();
      final items = await (db.select(
        db.dayTemplateItems,
      )..where((t) => t.templateId.equals(id))).get();
      await tagesvorlageAnwenden(
        db,
        vorlage: vorlage,
        items: items,
        tagYmd: '2026-12-29',
      );
      final vorDemLoeschen = await db.select(db.diaryEntries).get();

      await tagesvorlageLoeschen(db, vorlage);

      final geloescht = await (db.select(
        db.dayTemplates,
      )..where((t) => t.id.equals(id))).getSingle();
      expect(geloescht.deletedAt, isNotNull);
      expect(geloescht.synced, isFalse);
      expect(await db.select(db.dayTemplateItems).get(), isEmpty);
      final tombstone = await db.select(db.syncTombstones).getSingle();
      expect(tombstone.entityType, 'day_template');
      expect(tombstone.entityId, vorlage.clientId);
      expect(tombstone.synced, isFalse);
      final nachDemLoeschen = await db.select(db.diaryEntries).get();
      expect(nachDemLoeschen.map((e) => e.id), vorDemLoeschen.map((e) => e.id));
      expect(
        nachDemLoeschen.map((e) => e.clientId),
        vorDemLoeschen.map((e) => e.clientId),
      );
    });
  });
}
