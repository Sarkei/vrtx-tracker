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

import 'test_harness.dart';

const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
};

void main() {
  testWidgets(
      'Schnellerfassung bestätigt Nährwerte, Bearbeiten und Löschen bleiben konsistent',
      (tester) async {
    final db = AppDb(DatabaseConnection(NativeDatabase.memory(),
        closeStreamsSynchronously: true));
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
        apiClientProvider.overrideWithValue(api)
      ],
      groesse: const Size(320, 800),
    );
    expect(tester.takeException(), isNull, reason: 'Initialer Aufbau');

    final eingabe = find.byType(TextField).first;
    await tester.scrollUntilVisible(eingabe, 250,
        scrollable: find.byType(Scrollable).first);
    await tester.enterText(eingabe, '150 g Haferflocken');
    final pruefen = find.text('Prüfen und hinzufügen');
    await tester.scrollUntilVisible(pruefen, 250,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(pruefen);
    await tester.pump();
    expect(tester.takeException(), isNull,
        reason: 'Schnellerfassung nach Prüfen');
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'Bestätigungsdialog');
    expect(find.text('Eintrag bestätigen'), findsOneWidget);
    expect(find.textContaining('555 kcal'), findsOneWidget);
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Hinzufügen')));
    await tester.pumpAndSettle();

    final eintrag = await db.select(db.diaryEntries).getSingle();
    expect(eintrag.kcal, 555);
    expect(eintrag.ballaststoffe, 15);
    expect(eintrag.portionAmount, 150);
    expect(eintrag.portionUnit, 'g');

    final bearbeiten =
        find.byTooltip('Haferflocken bearbeiten oder verschieben');
    await tester.scrollUntilVisible(bearbeiten, 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(bearbeiten);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Bearbeiten-Dialog');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Kalorien in kcal'), '600');
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Speichern')));
    await tester.pumpAndSettle();
    expect((await db.select(db.diaryEntries).getSingle()).kcal, 600);

    final loeschen = find.byTooltip('Haferflocken löschen');
    await tester.scrollUntilVisible(loeschen, 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(loeschen);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Löschen')));
    await tester.pumpAndSettle();
    expect((await db.select(db.diaryEntries).getSingle()).deletedAt, isNotNull);
    expect(
        (await db.select(db.syncTombstones).getSingle()).entityType, 'diary');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    api.dispose();
  });

  testWidgets(
      'Mahlzeit wird als Vorlage gespeichert und auf das Datum angewendet',
      (tester) async {
    final db = AppDb(DatabaseConnection(NativeDatabase.memory(),
        closeStreamsSynchronously: true));
    addTearDown(db.close);
    await db.into(db.diaryEntries).insert(DiaryEntriesCompanion.insert(
          clientId: 'entry-0001',
          tagYmd: ymd(DateTime.now()),
          mahlzeit: 'fruehstueck',
          name: 'Haferflocken',
          gramm: const Value(80),
          kcal: 300,
          ballaststoffe: const Value(8),
        ));
    final api = mockApi([], <http.Request>[]);
    await pumpMitEinstellungen(
      tester,
      const ErnaehrungScreen(),
      einstellungen: _lokal,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api)
      ],
      groesse: const Size(360, 800),
    );

    final lesezeichen = find.byTooltip('Mahlzeit als Vorlage speichern').first;
    await tester.scrollUntilVisible(lesezeichen, 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(lesezeichen);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Standardfrühstück');
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Speichern')));
    await tester.pumpAndSettle();
    final vorlage = await db.select(db.mealTemplates).getSingle();
    expect(vorlage.name, 'Standardfrühstück');
    expect(await db.select(db.mealTemplateItems).get(), hasLength(1));

    final kachel = find.text('Standardfrühstück');
    await tester.scrollUntilVisible(kachel, 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(kachel);
    await tester.pumpAndSettle();
    expect(find.text('Zielmahlzeit wählen'), findsOneWidget);
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Anwenden')));
    await tester.pumpAndSettle();
    expect(await db.select(db.diaryEntries).get(), hasLength(2));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    api.dispose();
  });
}
