import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/core/util.dart';
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/common.dart';
import 'package:vrtx_tracker/ui/ernaehrung/ernaehrung_screen.dart';
import 'package:vrtx_tracker/ui/ernaehrung/hinzufuegen_screen.dart';
import 'package:vrtx_tracker/ui/ernaehrung/supplement_karte.dart';

import '../../test/widget/test_harness.dart';

const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'onboarding_version': 1,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
};

AppDb _db() => AppDb(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

Future<void> _pump(
  WidgetTester tester,
  Widget home,
  AppDb db,
  ApiClient api,
  int breite,
  bool dunkel,
) async {
  await pumpMitEinstellungen(
    tester,
    home,
    einstellungen: _lokal,
    overrides: [
      dbProvider.overrideWithValue(db),
      apiClientProvider.overrideWithValue(api),
    ],
    dunkel: dunkel,
    groesse: Size(breite.toDouble(), breite == 375 ? 812 : 800),
  );
}

Future<void> _bild(WidgetTester tester, Finder finder, String name) async {
  expect(tester.takeException(), isNull);
  await expectLater(finder, matchesGoldenFile('goldens/' + name + '.png'));
}

Future<void> _ende(WidgetTester tester, ApiClient api) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 30));
  api.dispose();
}

Future<void> _dialogSchliessen(WidgetTester tester) async {
  final abbrechen = find.descendant(
    of: find.byType(VrtxAlertDialog),
    matching: find.widgetWithText(TextButton, 'Abbrechen'),
  );
  if (abbrechen.evaluate().isNotEmpty) {
    await tester.tap(abbrechen);
  } else {
    await tester.pageBack();
  }
  await tester.pumpAndSettle();
}

Future<void> _dialogEnde(WidgetTester tester, String name) async {
  final scroll = find.descendant(
    of: find.byType(VrtxAlertDialog),
    matching: find.byType(SingleChildScrollView),
  );
  expect(scroll, findsOneWidget);
  await tester.drag(scroll, const Offset(0, -5000));
  await tester.pumpAndSettle();
  await _bild(tester, find.byType(Dialog), name + '_ende');
}

Future<void> _tagessdaten(AppDb db) async {
  final heute = clock.now();
  await db
      .into(db.diaryEntries)
      .insert(
        DiaryEntriesCompanion.insert(
          clientId: 'visual-diary',
          tagYmd: ymd(heute),
          mahlzeit: 'fruehstueck',
          name: 'Haferflocken',
          gramm: const Value(80),
          kcal: 296,
          eiweiss: const Value(10),
          kohlenhydrate: const Value(48),
          fett: const Value(6),
        ),
      );
  final templateId = await db
      .into(db.mealTemplates)
      .insert(
        MealTemplatesCompanion.insert(
          clientId: 'visual-meal-template',
          name: 'Standardfrühstück',
          mahlzeit: 'fruehstueck',
          updatedAt: Value(heute),
        ),
      );
  await db
      .into(db.mealTemplateItems)
      .insert(
        MealTemplateItemsCompanion.insert(
          templateId: templateId,
          name: 'Haferflocken',
          gramm: const Value(80),
          kcal: 296,
          sortIndex: const Value(0),
        ),
      );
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
      loader.addFont(rootBundle.load('assets/fonts/$datei'));
    }
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  for (final breite in [320, 375]) {
    for (final dunkel in [false, true]) {
      final theme = dunkel ? 'dunkel' : 'hell';
      final suffix = breite.toString() + '_' + theme;

      testWidgets('ernaehrung_editor_dialoge_' + suffix, (tester) async {
        await withClock(Clock.fixed(DateTime.utc(2026, 12, 27, 9)), () async {
          final db = _db();
          addTearDown(db.close);
          final api = mockApi([], <http.Request>[]);
          await _tagessdaten(db);
          await _pump(
            tester,
            const ErnaehrungScreen(),
            db,
            api,
            breite,
            dunkel,
          );

          final bearbeiten = find.byTooltip(
            'Haferflocken bearbeiten oder verschieben',
          );
          await tester.ensureVisible(bearbeiten);
          await tester.tap(bearbeiten);
          await tester.pumpAndSettle();
          var name = 'ernaehrung_dialog_eintrag_bearbeiten_' + suffix;
          await _bild(tester, find.byType(Dialog), name);
          await _dialogEnde(tester, name);
          await _dialogSchliessen(tester);

          final loeschen = find.byTooltip('Haferflocken löschen');
          await tester.ensureVisible(loeschen);
          await tester.tap(loeschen);
          await tester.pumpAndSettle();
          await _bild(
            tester,
            find.byType(Dialog),
            'ernaehrung_dialog_eintrag_loeschen_' + suffix,
          );
          await _dialogSchliessen(tester);

          final vorlage = find
              .byTooltip('Mahlzeit als Vorlage speichern')
              .first;
          await tester.ensureVisible(vorlage);
          await tester.tap(vorlage);
          await tester.pumpAndSettle();
          await _bild(
            tester,
            find.byType(Dialog),
            'ernaehrung_dialog_mahlzeit_vorlage_' + suffix,
          );
          await _dialogSchliessen(tester);

          final kachelText = find.text('Standardfrühstück');
          await tester.ensureVisible(kachelText);
          await tester.tap(kachelText);
          await tester.pumpAndSettle();
          await _bild(
            tester,
            find.byType(Dialog),
            'ernaehrung_dialog_zielmahlzeit_' + suffix,
          );
          await _dialogSchliessen(tester);

          final kachel = find.ancestor(
            of: kachelText,
            matching: find.byType(ListTile),
          );
          final menu = find.descendant(
            of: kachel,
            matching: find.byType(PopupMenuButton<String>),
          );
          await tester.ensureVisible(menu);
          await tester.tap(menu);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Vorlage löschen'));
          await tester.pumpAndSettle();
          await _bild(
            tester,
            find.byType(Dialog),
            'ernaehrung_dialog_vorlage_loeschen_' + suffix,
          );
          await _ende(tester, api);
        });
      });

      testWidgets('ernaehrung_portion_dialog_' + suffix, (tester) async {
        final db = _db();
        addTearDown(db.close);
        final api = mockApi([], <http.Request>[]);
        await db.lebensmittelSpeichern(
          name: 'Haferflocken',
          kcal100: 370,
          portionG: 40,
        );
        await _pump(
          tester,
          const HinzufuegenScreen(weg: 'suche', mahlzeit: 'fruehstueck'),
          db,
          api,
          breite,
          dunkel,
        );
        await tester.enterText(find.byType(TextField).first, 'Hafer');
        await tester.tap(find.byTooltip('Suchen'));
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        final treffer = find.descendant(
          of: find.byType(ListTile),
          matching: find.text('Haferflocken'),
        );
        await tester.tap(treffer);
        await tester.pumpAndSettle();
        await _bild(
          tester,
          find.byType(Dialog),
          'ernaehrung_dialog_portion_' + suffix,
        );
        await _ende(tester, api);
      });

      testWidgets('ernaehrung_manuell_dialog_' + suffix, (tester) async {
        final db = _db();
        addTearDown(db.close);
        final api = mockApi([], <http.Request>[]);
        await _pump(
          tester,
          const HinzufuegenScreen(weg: 'suche', mahlzeit: 'fruehstueck'),
          db,
          api,
          breite,
          dunkel,
        );
        await tester.tap(find.text('Manuell'));
        await tester.pumpAndSettle();
        final name = 'ernaehrung_dialog_manuell_' + suffix;
        await _bild(tester, find.byType(Dialog), name);
        await _dialogEnde(tester, name);
        await _ende(tester, api);
      });

      testWidgets('ernaehrung_supplement_dialog_' + suffix, (tester) async {
        await withClock(Clock.fixed(DateTime.utc(2026, 12, 27, 9)), () async {
          final db = _db();
          addTearDown(db.close);
          final api = mockApi([], <http.Request>[]);
          const namen = [
            'Kreatin Monohydrat',
            'Magnesium',
            'Vitamin D3',
            'Omega 3',
            'Zink',
            'Vitamin B12',
            'Eisen',
            'Probiotikum',
          ];
          for (var i = 0; i < namen.length; i++) {
            await db
                .into(db.supplements)
                .insert(
                  SupplementsCompanion.insert(
                    clientId: 'visual-supplement-$i',
                    name: namen[i],
                    dosisMg: Value(500 + i * 100),
                  ),
                );
          }
          await _pump(
            tester,
            const Scaffold(body: SafeArea(child: SupplementKarte())),
            db,
            api,
            breite,
            dunkel,
          );
          await tester.tap(find.byTooltip('Supplemente verwalten'));
          await tester.pumpAndSettle();
          final name = 'ernaehrung_dialog_supplemente_' + suffix;
          await _bild(tester, find.byType(Dialog), name);
          await _dialogEnde(tester, name);
          await _ende(tester, api);
        });
      });

      testWidgets('ernaehrung_reale_sheets_' + suffix, (tester) async {
        await withClock(Clock.fixed(DateTime.utc(2026, 12, 29, 9)), () async {
          final db = _db();
          addTearDown(db.close);
          final api = mockApi([], <http.Request>[]);
          await _pump(
            tester,
            const ErnaehrungScreen(),
            db,
            api,
            breite,
            dunkel,
          );
          final erfassen = find.text('Essen erfassen');
          await tester.ensureVisible(erfassen);
          await tester.tap(erfassen);
          await tester.pumpAndSettle();
          await _bild(
            tester,
            find.byType(VrtxBottomSheet),
            'ernaehrung_sheet_zentral_' + suffix,
          );
          await tester.tapAt(const Offset(5, 5));
          await tester.pumpAndSettle();
          final plus = find.byTooltip('Frühstück hinzufügen');
          await tester.ensureVisible(plus);
          await tester.tap(plus);
          await tester.pumpAndSettle();
          await _bild(
            tester,
            find.byType(VrtxBottomSheet),
            'ernaehrung_sheet_mahlzeit_' + suffix,
          );
          await _ende(tester, api);
        });
      });
    }
  }
}
