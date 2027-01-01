import 'package:vrtx_tracker/core/util.dart';
import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/ernaehrung/ernaehrung_screen.dart';
import 'package:vrtx_tracker/ui/common.dart';

import 'test_harness.dart';

const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
};

void main() {
  testWidgets(
    'Erfassen über Mahlzeit-Plus, Portion und Bearbeiten und Löschen bleiben konsistent',
    (tester) async {
      final db = AppDb(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);
      await db.lebensmittelSpeichern(
        name: 'Haferflocken',
        kcal100: 370,
        eiweiss100: 13,
        kohlen100: 60,
        fett100: 7,
        ballaststoffe100: 10,
        zucker100: 1,
        salz100: 0.02,
        portionG: 50,
      );
      final api = mockApi([], <http.Request>[]);
      await pumpMitEinstellungen(
        tester,
        const ErnaehrungScreen(),
        einstellungen: _lokal,
        overrides: [
          dbProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(api),
        ],
        groesse: const Size(320, 800),
      );
      expect(tester.takeException(), isNull, reason: 'Initialer Aufbau');
      expect(find.text('Schnellerfassung'), findsNothing);
      expect(find.text('Körper und Wasser'), findsNothing);

      final plus = find.byTooltip('Frühstück hinzufügen');
      await tester.scrollUntilVisible(
        plus,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(plus);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Suchen oder manuell'));
      await tester.pumpAndSettle();

      final suche = find.widgetWithText(TextField, 'Lebensmittel suchen');
      await tester.enterText(suche, 'Haferflocken');
      await tester.tap(find.byTooltip('Suchen'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(ListTile),
          matching: find.text('Haferflocken'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Eintrag bestätigen'), findsNothing);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Menge in Gramm'),
        '150',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(VrtxAlertDialog),
          matching: find.widgetWithText(FilledButton, 'Hinzufügen'),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Nach dem Hinzufügen');

      final eintrag = await db.select(db.diaryEntries).getSingle();
      expect(eintrag.kcal, 555);
      expect(eintrag.ballaststoffe, 15);
      expect(eintrag.portionAmount, 150);
      expect(eintrag.portionUnit, 'g');

      final bearbeiten = find.byTooltip(
        'Haferflocken bearbeiten oder verschieben',
      );
      await tester.scrollUntilVisible(
        bearbeiten,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(bearbeiten);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Bearbeiten-Dialog');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Kalorien in kcal'),
        '600',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(VrtxAlertDialog),
          matching: find.widgetWithText(FilledButton, 'Speichern'),
        ),
      );
      await tester.pumpAndSettle();
      expect((await db.select(db.diaryEntries).getSingle()).kcal, 600);

      final loeschen = find.byTooltip('Haferflocken löschen');
      await tester.scrollUntilVisible(
        loeschen,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(loeschen);
      // Kein pumpAndSettle: Die Undo-SnackBar läuft nach 5 s ab, und
      // Settle würde die Fake-Zeit durch Stream-Neuaufbauten darüber
      // hinwegziehen. Nur die Einblend-Animation abwarten.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      // F15: Kein Bestätigungsdialog mehr – der Eintrag wird direkt per
      // Soft-Delete gelöscht und per SnackBar-Undo wiederherstellbar.
      expect(find.byType(VrtxAlertDialog), findsNothing);
      expect(
        (await db.select(db.diaryEntries).getSingle()).deletedAt,
        isNotNull,
      );
      expect(
        (await db.select(db.syncTombstones).getSingle()).entityType,
        'diary',
      );
      // Die SnackBars haengen an echten Timern (das Loeschen laeuft ueber
      // die Drift-Isolate in Echtzeit weiter): Fake-Zeit per pump() spult
      // sie nicht vor — die Bearbeiten-SnackBar (4 s) blockiert sonst die
      // Warteschlange und die Undo-SnackBar wird nie aktiv. Deshalb hier
      // ausnahmsweise Echtzeit abwarten (runAsync), bis die erste SnackBar
      // abgelaufen und die Undo-SnackBar aufgebaut ist.
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(seconds: 5));
      });
      // Diagnose: Fake-Uhr und jeweils aktive SnackBar mitprotokollieren.
      var undoSichtbar = false;
      for (var i = 0; i < 100 && !undoSichtbar; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        undoSichtbar = find.text('Rückgängig').evaluate().isNotEmpty;
        if (i % 10 == 0 || undoSichtbar) {
          final bars = tester
              .widgetList<SnackBar>(find.byType(SnackBar))
              .map(
                (b) =>
                    '${b.content is Text ? (b.content as Text).data : '?'}/'
                    '${b.action?.label}',
              )
              .join(' | ');
          // ignore: avoid_print
          print(
            'DEBUG-SCHRITT $i uhr=${tester.binding.clock.now()} bars=[$bars]',
          );
        }
      }
      expect(find.text('Rückgängig'), findsOneWidget);

      await tester.tap(find.text('Rückgängig'));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(seconds: 1));
      });
      await tester.pumpAndSettle();
      expect(
        (await db.select(db.diaryEntries).getSingle()).deletedAt,
        isNull,
      );
      expect(await db.select(db.syncTombstones).get(), isEmpty);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      api.dispose();
    },
  );

  testWidgets(
    'Zentraler Erfassen-Button wählt Mahlzeit und Erfassungsart in einem Schritt',
    (tester) async {
      final db = AppDb(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);
      final api = mockApi([], <http.Request>[]);
      await pumpMitEinstellungen(
        tester,
        const ErnaehrungScreen(),
        einstellungen: _lokal,
        overrides: [
          dbProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(api),
        ],
        groesse: const Size(360, 800),
      );

      final erfassen = find.text('Essen erfassen');
      await tester.scrollUntilVisible(
        erfassen,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(erfassen);
      await tester.pumpAndSettle();

      for (final name in mahlzeitNamen.values) {
        expect(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text(name),
          ),
          findsOneWidget,
          reason: 'Chip $name',
        );
      }
      expect(
        find.text('Barcode scannen'),
        findsNothing,
        reason: 'Lokalmodus ohne Server',
      );
      expect(find.text('Foto vom Gericht'), findsNothing);

      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Abendessen'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Suchen oder manuell'));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(TextField, 'Lebensmittel suchen'),
        findsOneWidget,
      );

      // Statt tester.pageBack(): Die gepushte Route wird direkt per
      // Navigator geschlossen (pageBack fand in der CI keinen
      // BackButton-Widget-Typ, obwohl die Route regulär gepusht ist).
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      api.dispose();
    },
  );

  testWidgets(
    'Mahlzeit wird als Vorlage gespeichert und auf das Datum angewendet',
    (tester) async {
      final db = AppDb(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);
      await db
          .into(db.diaryEntries)
          .insert(
            DiaryEntriesCompanion.insert(
              clientId: 'entry-0001',
              tagYmd: ymd(DateTime.now()),
              mahlzeit: 'fruehstueck',
              name: 'Haferflocken',
              gramm: const Value(80),
              kcal: 300,
              ballaststoffe: const Value(8),
            ),
          );
      final api = mockApi([], <http.Request>[]);
      await pumpMitEinstellungen(
        tester,
        const ErnaehrungScreen(),
        einstellungen: _lokal,
        overrides: [
          dbProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(api),
        ],
        groesse: const Size(360, 800),
      );

      final lesezeichen = find
          .byTooltip('Mahlzeit als Vorlage speichern')
          .first;
      await tester.scrollUntilVisible(
        lesezeichen,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(lesezeichen);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Standardfrühstück');
      await tester.tap(
        find.descendant(
          of: find.byType(VrtxAlertDialog),
          matching: find.widgetWithText(FilledButton, 'Speichern'),
        ),
      );
      await tester.pumpAndSettle();
      final vorlage = await db.select(db.mealTemplates).getSingle();
      expect(vorlage.name, 'Standardfrühstück');
      expect(await db.select(db.mealTemplateItems).get(), hasLength(1));

      final kachel = find.text('Standardfrühstück');
      await tester.scrollUntilVisible(
        kachel,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(kachel);
      await tester.pumpAndSettle();
      expect(find.text('Zielmahlzeit wählen'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(VrtxAlertDialog),
          matching: find.widgetWithText(FilledButton, 'Anwenden'),
        ),
      );
      await tester.pumpAndSettle();
      expect(await db.select(db.diaryEntries).get(), hasLength(2));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      api.dispose();
    },
  );
}
