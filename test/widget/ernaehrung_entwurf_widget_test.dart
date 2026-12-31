import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/ernaehrung_entwurf.dart';
import 'package:vrtx_tracker/core/recipe_scaling.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/services/ernaehrung_ki_dienst.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/ernaehrung/entwurf_dialog.dart';
import 'package:vrtx_tracker/ui/ernaehrung/rezept_editor_screen.dart';

import 'test_harness.dart';

const _einstellungen = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
};

void main() {
  testWidgets('Entwurfsdialog skaliert mit Gramm und erhält die Quelle', (
    tester,
  ) async {
    ErnaehrungEntwurf? ergebnis;
    await pumpMitEinstellungen(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: FilledButton(
            onPressed: () async {
              ergebnis = await zeigeErnaehrungEntwurfDialog(
                context,
                const ErnaehrungEntwurf(
                  name: 'Haferflocken',
                  gramm: 50,
                  portionAmount: 50,
                  portionUnit: 'g',
                  kcal: 185,
                  eiweiss: 6.5,
                  quelle: 'off',
                ),
              );
            },
            child: const Text('Öffnen'),
          ),
        ),
      ),
      einstellungen: _einstellungen,
      groesse: const Size(375, 800),
    );
    await tester.tap(find.text('Öffnen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('OpenFoodFacts'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Menge in Gramm'),
      '150',
    );
    await tester.pump();
    final kcalFeld = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, 'Kalorien in kcal'),
    );
    final eiweissFeld = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, 'Eiweiß in g'),
    );
    expect(kcalFeld.controller?.text, '555.0');
    expect(eiweissFeld.controller?.text, '19.5');

    await tester.tap(find.widgetWithText(FilledButton, 'Hinzufügen').last);
    await tester.pumpAndSettle();
    expect(ergebnis?.kcal, 555);
    expect(ergebnis?.gramm, 150);
    expect(ergebnis?.quelle, 'off');
  });

  testWidgets('Fehlende Kalorien blockieren den Entwurfsdialog', (
    tester,
  ) async {
    ErnaehrungEntwurf? ergebnis;
    await pumpMitEinstellungen(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: FilledButton(
            onPressed: () async {
              ergebnis = await zeigeErnaehrungEntwurfDialog(
                context,
                const ErnaehrungEntwurf(
                  name: 'Unbekannt',
                  gramm: 100,
                  kcal: null,
                  quelle: 'ki-text',
                  kiKonfidenz: 0.4,
                ),
              );
            },
            child: const Text('Öffnen'),
          ),
        ),
      ),
      einstellungen: _einstellungen,
      groesse: const Size(320, 800),
    );
    await tester.tap(find.text('Öffnen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('40 %'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Hinzufügen'));
    await tester.pump();
    expect(find.text('Pflichtfeld'), findsOneWidget);
    expect(ergebnis, isNull);
  });

  testWidgets('KI-Rezept speichert erst nach expliziter Kalorienergänzung', (
    tester,
  ) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final api = mockApi([], []);
    addTearDown(api.dispose);
    const rezept = Rezept(
      clientId: 'rezept-widget-1',
      name: 'KI Bowl',
      mahlzeit: 'mittag',
      quelle: 'ki-rezept',
      kiKonfidenz: 0.65,
      zutaten: [
        RezeptZutat(
          name: 'Reis',
          gramm: 200,
          kcal: null,
          quelle: 'ki-rezept',
          kiKonfidenz: 0.65,
        ),
      ],
    );
    await pumpMitEinstellungen(
      tester,
      const RezeptEditorScreen(
        kiErgebnis: RezeptKiErgebnis(
          rezept: rezept,
          warnungen: ['Ein Barcode war nicht erreichbar'],
        ),
      ),
      einstellungen: _einstellungen,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
      ],
      groesse: const Size(375, 800),
    );
    expect(tester.takeException(), isNull, reason: 'Editor initial');
    expect(find.text('Ein Barcode war nicht erreichbar'), findsOneWidget);
    expect(find.textContaining('Kcal fehlen'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rezept_speichern')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Zutatendialog geoeffnet');
    expect(find.text('Zutat bearbeiten'), findsOneWidget);
    expect(await db.select(db.mealTemplates).get(), isEmpty);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Kalorien in kcal'),
      '400',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Hinzufügen'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Zutatendialog geschlossen');
    await tester.tap(find.byKey(const Key('rezept_speichern')));
    await tester.pumpAndSettle();

    final vorlage = await db.select(db.mealTemplates).getSingle();
    final item = await db.select(db.mealTemplateItems).getSingle();
    expect(vorlage.name, 'KI Bowl');
    expect(vorlage.quelle, 'ki-rezept');
    expect(vorlage.kiKonfidenz, 0.65);
    expect(item.kcal, 400);
    expect(item.quelle, 'ki-rezept');
    expect(item.kiKonfidenz, 0.65);
  });
}
