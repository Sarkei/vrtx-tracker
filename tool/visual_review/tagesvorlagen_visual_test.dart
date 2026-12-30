import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/data/tagesvorlagen.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/common.dart';
import 'package:vrtx_tracker/ui/ernaehrung/tagesvorlagen.dart';

import '../../test/widget/test_harness.dart';

const _breiten = [320, 375, 768, 1024, 1440];
const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'onboarding_version': 1,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
};
const _langerName =
    'Trainingsalltag mit ausfuehrlicher Tagesplanung und vielen Mahlzeiten';

Future<AppDb> _db({required bool vorlage, required bool lang}) async {
  final db = AppDb(NativeDatabase.memory());
  final eintraege = [
    ('fruehstueck', 'Haferflocken mit Beeren und Nussmus', 296.0),
    ('mittag', 'Reis mit Gemuese und Tofu', 620.0),
    ('abend', 'Ofenlachs mit Kartoffeln und Salat', 540.0),
    ('snack', 'Skyr mit Apfel', 150.0),
  ];
  final geschrieben = <DiaryEntry>[];
  for (var index = 0; index < eintraege.length; index++) {
    final e = eintraege[index];
    final name = lang
        ? '${e.$2} mit einer sehr langen Bezeichnung fuer die visuelle Pruefung'
        : e.$2;
    final id = await db
        .into(db.diaryEntries)
        .insert(
          DiaryEntriesCompanion.insert(
            clientId: 'visual-day-${index}',
            foodId: const Value(7),
            tagYmd: '2026-12-27',
            mahlzeit: e.$1,
            name: name,
            gramm: const Value(125),
            portionAmount: const Value(1.5),
            portionUnit: const Value('Portion'),
            kcal: e.$3,
            eiweiss: const Value(12),
            kohlenhydrate: const Value(30),
            fett: const Value(8),
            ballaststoffe: const Value(4),
            zucker: const Value(3),
            salz: const Value(0.5),
          ),
        );
    geschrieben.add(
      await (db.select(
        db.diaryEntries,
      )..where((t) => t.id.equals(id))).getSingle(),
    );
  }
  if (vorlage) {
    await tagesvorlageSpeichern(
      db,
      name: lang ? _langerName : 'Voller Tag',
      eintraege: geschrieben,
    );
  }
  return db;
}

Future<void> _pump(
  WidgetTester tester,
  AppDb db,
  ApiClient api,
  bool dunkel,
  int breite,
) async {
  final eintraege = await db.select(db.diaryEntries).get();
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await pumpMitEinstellungen(
    tester,
    Scaffold(
      body: SafeArea(
        child: VrtxPage(
          maxBreite: 980,
          children: [
            TagesvorlagenBereich(
              datum: DateTime.utc(2026, 12, 27),
              eintraege: eintraege,
            ),
          ],
        ),
      ),
    ),
    einstellungen: _lokal,
    overrides: [
      dbProvider.overrideWithValue(db),
      apiClientProvider.overrideWithValue(api),
    ],
    dunkel: dunkel,
    groesse: Size(breite.toDouble(), breite == 375 ? 812 : 900),
  );
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

Future<void> _cleanup(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 20));
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('IBMPlexSans');
    for (final datei in [
      'IBMPlexSans-Regular.ttf',
      'IBMPlexSans-Medium.ttf',
      'IBMPlexSans-SemiBold.ttf',
      'IBMPlexSans-Bold.ttf',
    ]) {
      loader.addFont(rootBundle.load('assets/fonts/${datei}'));
    }
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  for (final zustand in ['leer', 'befuellt', 'lang']) {
    for (final breite in _breiten) {
      for (final dunkel in [false, true]) {
        final theme = dunkel ? 'dunkel' : 'hell';
        testWidgets('tagesvorlagen_${zustand}_${breite}_${theme}', (
          tester,
        ) async {
          await withClock(Clock.fixed(DateTime.utc(2026, 12, 27, 9)), () async {
            final db = await _db(
              vorlage: zustand != 'leer',
              lang: zustand == 'lang',
            );
            addTearDown(db.close);
            final anfragen = <http.Request>[];
            final api = mockApi([], anfragen);
            addTearDown(api.dispose);
            await _pump(tester, db, api, dunkel, breite);
            final bereich = find.byKey(const Key('tagesvorlagen_bereich'));
            await tester.ensureVisible(bereich);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            await expectLater(
              bereich,
              matchesGoldenFile(
                'goldens/tagesvorlagen_${zustand}_${breite}_${theme}.png',
              ),
            );
            expect(anfragen, isEmpty);
            await _cleanup(tester);
          });
        });
      }
    }
  }

  for (final breite in [320, 375]) {
    for (final dunkel in [false, true]) {
      final theme = dunkel ? 'dunkel' : 'hell';
      testWidgets('tagesvorlagen_save_dialog_${breite}_${theme}', (
        tester,
      ) async {
        await withClock(Clock.fixed(DateTime.utc(2026, 12, 27, 9)), () async {
          final db = await _db(vorlage: false, lang: false);
          addTearDown(db.close);
          final anfragen = <http.Request>[];
          final api = mockApi([], anfragen);
          addTearDown(api.dispose);
          await _pump(tester, db, api, dunkel, breite);
          await tester.tap(find.text('Tag als Vorlage speichern'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byType(VrtxAlertDialog),
            matchesGoldenFile(
              'goldens/tagesvorlagen_save_dialog_${breite}_${theme}.png',
            ),
          );
          await tester.tap(find.text('Abbrechen'));
          await tester.pumpAndSettle();
          await _cleanup(tester);
        });
      });

      testWidgets('tagesvorlagen_delete_dialog_${breite}_${theme}', (
        tester,
      ) async {
        await withClock(Clock.fixed(DateTime.utc(2026, 12, 27, 9)), () async {
          final db = await _db(vorlage: true, lang: true);
          addTearDown(db.close);
          final anfragen = <http.Request>[];
          final api = mockApi([], anfragen);
          addTearDown(api.dispose);
          await _pump(tester, db, api, dunkel, breite);
          final vorlage = await db.select(db.dayTemplates).getSingle();
          await tester.tap(
            find.byKey(Key('tagesvorlage_loeschen_${vorlage.clientId}')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byType(VrtxAlertDialog),
            matchesGoldenFile(
              'goldens/tagesvorlagen_delete_dialog_${breite}_${theme}.png',
            ),
          );
          await tester.tap(find.text('Abbrechen'));
          await tester.pumpAndSettle();
          await _cleanup(tester);
        });
      });
    }
  }
}
