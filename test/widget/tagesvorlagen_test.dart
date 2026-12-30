import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/core/util.dart';
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/data/tagesvorlagen.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/common.dart';
import 'package:vrtx_tracker/ui/ernaehrung/tagesvorlagen.dart';

import 'test_harness.dart';

const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
};

Future<DiaryEntry> _eintrag(
  AppDb db,
  String mahlzeit,
  String name,
  double kcal, {
  String tag = '2026-12-28',
}) async {
  final id = await db
      .into(db.diaryEntries)
      .insert(
        DiaryEntriesCompanion.insert(
          clientId: neueEindeutigeClientId('widget-quelle'),
          foodId: const Value(7),
          tagYmd: tag,
          mahlzeit: mahlzeit,
          name: name,
          gramm: const Value(100),
          portionAmount: const Value(1),
          portionUnit: const Value('Portion'),
          kcal: kcal,
          eiweiss: const Value(10),
          kohlenhydrate: const Value(20),
          fett: const Value(5),
          ballaststoffe: const Value(3),
          zucker: const Value(2),
          salz: const Value(0.5),
        ),
      );
  return (db.select(
    db.diaryEntries,
  )..where((t) => t.id.equals(id))).getSingle();
}

Future<void> _pump(
  WidgetTester tester,
  AppDb db,
  ApiClient api,
  DateTime datum,
  List<DiaryEntry> eintraege, {
  double breite = 375,
}) async {
  await pumpMitEinstellungen(
    tester,
    Scaffold(
      body: VrtxPage(
        children: [TagesvorlagenBereich(datum: datum, eintraege: eintraege)],
      ),
    ),
    einstellungen: _lokal,
    overrides: [
      dbProvider.overrideWithValue(db),
      apiClientProvider.overrideWithValue(api),
    ],
    groesse: Size(breite, 812),
  );
}

Future<void> _cleanup(WidgetTester tester, ApiClient api) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 20));
  api.dispose();
}

void main() {
  testWidgets('Leerzustand speichert alle vier Mahlzeiten über den Dialog', (
    tester,
  ) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final anfragen = <http.Request>[];
    final api = mockApi([], anfragen);
    await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 12)), () async {
      final eintraege = <DiaryEntry>[
        await _eintrag(db, 'fruehstueck', 'Haferflocken', 300),
        await _eintrag(db, 'mittag', 'Reis mit Gemüse', 600),
        await _eintrag(db, 'abend', 'Ofenlachs', 500),
        await _eintrag(db, 'snack', 'Skyr', 150),
      ];
      await _pump(tester, db, api, DateTime.utc(2026, 12, 28), eintraege);

      expect(find.byKey(const Key('tagesvorlagen_leer')), findsOneWidget);
      await tester.tap(find.text('Tag als Vorlage speichern'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tagesvorlage_save_confirm')));
      await tester.pumpAndSettle();
      expect(find.text('Bitte gib einen Namen ein.'), findsOneWidget);
      expect(await db.select(db.dayTemplates).get(), isEmpty);

      await tester.enterText(
        find.byKey(const Key('tagesvorlage_name_field')),
        '  Voller Tag  ',
      );
      await tester.tap(find.byKey(const Key('tagesvorlage_save_confirm')));
      await tester.pumpAndSettle();

      final vorlage = await db.select(db.dayTemplates).getSingle();
      expect(vorlage.name, 'Voller Tag');
      final items = await db.select(db.dayTemplateItems).get();
      expect(items, hasLength(4));
      expect(items.map((i) => i.mahlzeit).toSet(), mahlzeiten.toSet());
      expect(find.text('Voller Tag'), findsOneWidget);
      expect(
        find.text('Frühstück · Mittagessen · Abendessen · Snack'),
        findsOneWidget,
      );
      expect(anfragen, isEmpty);
      await _cleanup(tester, api);
    });
  });

  testWidgets('Doppel-Tipp wendet eine Tagesvorlage nur einmal an', (
    tester,
  ) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final anfragen = <http.Request>[];
    final api = mockApi([], anfragen);
    await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 12)), () async {
      final quellen = <DiaryEntry>[
        await _eintrag(db, 'fruehstueck', 'Haferflocken', 300),
        await _eintrag(db, 'mittag', 'Reis', 600),
        await _eintrag(db, 'abend', 'Lachs', 500),
        await _eintrag(db, 'snack', 'Skyr', 150),
      ];
      final id = await tagesvorlageSpeichern(
        db,
        name: 'Voller Tag',
        eintraege: quellen,
      );
      final vorlage = await (db.select(
        db.dayTemplates,
      )..where((t) => t.id.equals(id))).getSingle();
      await _eintrag(db, 'abend', 'Bestand', 450, tag: '2026-12-29');
      await _pump(tester, db, api, DateTime.utc(2026, 12, 29), const []);

      final knapp = find.byKey(
        Key('tagesvorlage_anwenden_${vorlage.clientId}'),
      );
      await tester.tap(knapp);
      await tester.tap(knapp);
      await tester.pumpAndSettle();

      final ziel = await (db.select(
        db.diaryEntries,
      )..where((t) => t.tagYmd.equals('2026-12-29'))).get();
      expect(ziel, hasLength(5));
      expect(ziel.where((e) => e.name == 'Bestand'), hasLength(1));
      expect(
        ziel.where((e) => e.name != 'Bestand').map((e) => e.clientId).toSet(),
        hasLength(4),
      );
      expect(tester.takeException(), isNull);
      expect(anfragen, isEmpty);
      await _cleanup(tester, api);
    });
  });

  testWidgets('Aktionen stapeln bei 320 px über die volle Breite', (
    tester,
  ) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final anfragen = <http.Request>[];
    final api = mockApi([], anfragen);
    await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 12)), () async {
      final quelle = await _eintrag(db, 'snack', 'Skyr', 150);
      final id = await tagesvorlageSpeichern(
        db,
        name: 'Snackvorlage',
        eintraege: [quelle],
      );
      final vorlage = await (db.select(
        db.dayTemplates,
      )..where((t) => t.id.equals(id))).getSingle();
      await _pump(
        tester,
        db,
        api,
        DateTime.utc(2026, 12, 28),
        const [],
        breite: 320,
      );

      final anwendenRect = tester.getRect(
        find.byKey(Key('tagesvorlage_anwenden_${vorlage.clientId}')),
      );
      final loeschenRect = tester.getRect(
        find.byKey(Key('tagesvorlage_loeschen_${vorlage.clientId}')),
      );
      expect(anwendenRect.width, greaterThan(200));
      expect(loeschenRect.width, anwendenRect.width);
      expect(loeschenRect.top, greaterThan(anwendenRect.bottom));
      expect(tester.takeException(), isNull);
      expect(anfragen, isEmpty);
      await _cleanup(tester, api);
    });
  });

  testWidgets('Löschen erst nach Bestätigung und ohne Tagebuchänderung', (
    tester,
  ) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final anfragen = <http.Request>[];
    final api = mockApi([], anfragen);
    await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 12)), () async {
      final quelle = await _eintrag(db, 'snack', 'Skyr', 150);
      final id = await tagesvorlageSpeichern(
        db,
        name: 'Snackvorlage',
        eintraege: [quelle],
      );
      final vorlage = await (db.select(
        db.dayTemplates,
      )..where((t) => t.id.equals(id))).getSingle();
      final items = await db.select(db.dayTemplateItems).get();
      await tagesvorlageAnwenden(
        db,
        vorlage: vorlage,
        items: items,
        tagYmd: '2026-12-29',
      );
      final vorher = await db.select(db.diaryEntries).get();
      await _pump(tester, db, api, DateTime.utc(2026, 12, 29), const []);

      final loeschenKnopf = find.byKey(
        Key('tagesvorlage_loeschen_${vorlage.clientId}'),
      );
      await tester.tap(loeschenKnopf);
      await tester.pumpAndSettle();
      expect(find.text('Tagesvorlage löschen?'), findsOneWidget);
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect((await db.select(db.dayTemplates).getSingle()).deletedAt, isNull);

      await tester.tap(loeschenKnopf);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tagesvorlage_delete_confirm')));
      await tester.pumpAndSettle();

      final geloescht = await db.select(db.dayTemplates).getSingle();
      expect(geloescht.deletedAt, isNotNull);
      expect(await db.select(db.dayTemplateItems).get(), isEmpty);
      final nachher = await db.select(db.diaryEntries).get();
      expect(nachher.map((e) => e.id), vorher.map((e) => e.id));
      expect(nachher.map((e) => e.clientId), vorher.map((e) => e.clientId));
      expect(find.byKey(const Key('tagesvorlagen_leer')), findsOneWidget);
      expect(anfragen, isEmpty);
      await _cleanup(tester, api);
    });
  });
}
