import 'package:clock/clock.dart';
import 'package:drift/drift.dart';

import '../core/util.dart';
import 'db.dart';

/// Speichert den vollständigen Tag als neue Vorlage. Die Quell-Einträge
/// bleiben unverändert; leere Mahlzeiten erzeugen keine Item-Zeilen.
Future<int> tagesvorlageSpeichern(
  AppDb db, {
  required String name,
  required List<DiaryEntry> eintraege,
}) async {
  final nameBereinigt = name.trim();
  if (nameBereinigt.isEmpty) {
    throw ArgumentError('Der Name der Tagesvorlage darf nicht leer sein.');
  }
  if (eintraege.isEmpty) {
    throw ArgumentError('Eine Tagesvorlage benötigt mindestens einen Eintrag.');
  }
  if (eintraege.any((e) => !mahlzeiten.contains(e.mahlzeit))) {
    throw ArgumentError('Die Tagesvorlage enthält eine ungültige Mahlzeit.');
  }
  final jetzt = clock.now();
  return db.transaction(() async {
    final id = await db
        .into(db.dayTemplates)
        .insert(
          DayTemplatesCompanion.insert(
            clientId: neueEindeutigeClientId('dt'),
            name: nameBereinigt,
            updatedAt: Value(jetzt),
          ),
        );
    for (var index = 0; index < eintraege.length; index++) {
      final e = eintraege[index];
      await db
          .into(db.dayTemplateItems)
          .insert(
            DayTemplateItemsCompanion.insert(
              templateId: id,
              foodId: Value(e.foodId),
              mahlzeit: e.mahlzeit,
              name: e.name,
              gramm: Value(e.gramm),
              portionAmount: Value(e.portionAmount),
              portionUnit: Value(e.portionUnit),
              kcal: e.kcal,
              eiweiss: Value(e.eiweiss),
              kohlenhydrate: Value(e.kohlenhydrate),
              fett: Value(e.fett),
              ballaststoffe: Value(e.ballaststoffe),
              zucker: Value(e.zucker),
              salz: Value(e.salz),
              sortIndex: Value(index),
            ),
          );
    }
    return id;
  });
}

/// Fügt ausschließlich neue Tagebucheinträge ein. Bei jedem Aufruf entstehen
/// frische clientId-Werte, auch wenn die Uhr in Tests nicht weiterläuft.
Future<int> tagesvorlageAnwenden(
  AppDb db, {
  required DayTemplate vorlage,
  required List<DayTemplateItem> items,
  required String tagYmd,
}) async {
  if (datumKurz(tagYmd) != tagYmd) {
    throw ArgumentError.value(tagYmd, 'tagYmd', 'Ungültiges Datum');
  }
  final jetzt = clock.now();
  return db.transaction(() async {
    var angelegt = 0;
    for (final i in items) {
      if (i.templateId != vorlage.id) {
        throw ArgumentError(
          'Ein Item gehört nicht zur angegebenen Tagesvorlage.',
        );
      }
      if (!mahlzeiten.contains(i.mahlzeit)) {
        throw ArgumentError(
          'Die Tagesvorlage enthält eine ungültige Mahlzeit.',
        );
      }
      await db
          .into(db.diaryEntries)
          .insert(
            DiaryEntriesCompanion.insert(
              clientId: neueEindeutigeClientId('e'),
              foodId: Value(i.foodId),
              tagYmd: tagYmd,
              mahlzeit: i.mahlzeit,
              name: i.name,
              gramm: Value(i.gramm),
              portionAmount: Value(i.portionAmount),
              portionUnit: Value(i.portionUnit),
              kcal: i.kcal,
              eiweiss: Value(i.eiweiss),
              kohlenhydrate: Value(i.kohlenhydrate),
              fett: Value(i.fett),
              ballaststoffe: Value(i.ballaststoffe),
              zucker: Value(i.zucker),
              salz: Value(i.salz),
              updatedAt: Value(jetzt),
            ),
          );
      angelegt++;
    }
    return angelegt;
  });
}

/// Soft-Delete der Vorlage und eigener Tombstone. Angewendete Tagebucheinträge
/// werden bewusst nicht angefasst.
Future<void> tagesvorlageLoeschen(AppDb db, DayTemplate vorlage) async {
  await db.transaction(() async {
    final jetzt = clock.now();
    await (db.update(
      db.dayTemplates,
    )..where((t) => t.id.equals(vorlage.id))).write(
      DayTemplatesCompanion(
        deletedAt: Value(jetzt),
        updatedAt: Value(jetzt),
        synced: const Value(false),
      ),
    );
    await (db.delete(
      db.dayTemplateItems,
    )..where((t) => t.templateId.equals(vorlage.id))).go();
    await db.tombstone('day_template', vorlage.clientId);
  });
}
