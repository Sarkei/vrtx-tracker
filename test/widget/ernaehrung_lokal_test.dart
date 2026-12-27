import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/ernaehrung/ernaehrung_screen.dart';
import 'package:vrtx_tracker/ui/ernaehrung/hinzufuegen_screen.dart';

import 'test_harness.dart';

const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
};

Widget _startMitErfassung() {
  return Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: FilledButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const HinzufuegenScreen(
                weg: 'suche',
                mahlzeit: 'fruehstueck',
              ),
            ),
          ),
          child: const Text('Erfassung öffnen'),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('Lokalmodus sucht Lebensmittel ohne Server und blendet Scan und Foto aus', (tester) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db.lebensmittelSpeichern(
      name: 'Haferflocken',
      kcal100: 370,
      portionG: 40,
    );
    final anfragen = <http.Request>[];
    final api = mockApi([], anfragen);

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

    expect(find.text('Ernährung'), findsOneWidget);
    await tester.scrollUntilVisible(find.byTooltip('Frühstück hinzufügen').first, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byTooltip('Frühstück hinzufügen').first);
    await tester.pumpAndSettle();
    expect(find.text('Barcode scannen'), findsNothing);
    expect(find.text('Foto vom Gericht'), findsNothing);
    expect(find.text('Suchen oder manuell'), findsOneWidget);

    await tester.tap(find.text('Suchen oder manuell'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Hafer');
    await tester.tap(find.byTooltip('Suchen'));
    await tester.pumpAndSettle();

    expect(find.text('Haferflocken'), findsOneWidget);
    expect(find.textContaining('auf diesem Gerät'), findsOneWidget);
    expect(anfragen, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    api.dispose();
  });

  testWidgets('Manuelles Lebensmittel wird lokal gespeichert und ist wieder suchbar', (tester) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final anfragen = <http.Request>[];
    final api = mockApi([], anfragen);

    await pumpMitEinstellungen(
      tester,
      _startMitErfassung(),
      einstellungen: _lokal,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
      ],
      groesse: const Size(360, 800),
    );

    await tester.tap(find.text('Erfassung öffnen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manuell'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Name'), 'Testbrot');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Kalorien pro 100 g'),
      '250',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Übliche Portion in Gramm'),
      '80',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
    await tester.pumpAndSettle();

    final food = await db.select(db.foods).getSingle();
    expect(food.name, 'Testbrot');
    expect(food.kcal100, 250);
    expect(food.portionG, 80);
    final eintrag = await db.select(db.diaryEntries).getSingle();
    expect(eintrag.name, 'Testbrot');
    expect(eintrag.kcal, 200);
    expect(eintrag.mahlzeit, 'fruehstueck');
    expect(find.text('Erfassung öffnen'), findsOneWidget);

    await tester.tap(find.text('Erfassung öffnen'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Testbrot');
    await tester.tap(find.byTooltip('Suchen'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(Card, 'Testbrot'), findsOneWidget);
    expect(anfragen, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    api.dispose();
  });
}
