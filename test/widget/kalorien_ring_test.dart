import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../lib/core/kalorien_block.dart';
import '../../lib/core/makro.dart';
import '../../lib/ui/widgets/kalorien_ring.dart';

MakroZiele _ziele() => makroZiele(
  style: MakroStyle.standard,
  gewichtKg: 80,
  kcalZiel: 2820,
  trainingstag: false,
);

String _renderedText(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((text) => text.data ?? '')
    .join('\n');

void main() {
  testWidgets('zeigt Ringwerte und Quelle ohne Budgetzahlen', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: KalorienRingKarte(
            block: KalorienBlock(
              gesamt: 1800,
              aktiv: 300,
              passiv: 1500,
              quelle: 'healthConnect',
              stand: DateTime(2027, 1, 2, 13, 45),
            ),
            eiweissG: 10,
            kohlenhydrateG: 50,
            fettG: 20,
            ziele: _ziele(),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('kalorien_ring_karte')), findsOneWidget);
    expect(find.byKey(const Key('kalorien_ring_gesamt')), findsOneWidget);
    expect(find.text('1.800'), findsOneWidget);
    expect(find.text('Eiweiß'), findsOneWidget);
    expect(find.text('Kohlenhydrate'), findsOneWidget);
    expect(find.text('Fett'), findsOneWidget);

    final text = _renderedText(tester);
    expect(text, contains('Aktiv 300 kcal'));
    expect(text, contains('Passiv 1.500 kcal'));
    expect(text, contains('Quelle: Health Connect'));
    expect(text, contains('Datenstand: 02.01.2027 13:45'));
    expect(text, isNot(contains('2820')));
    expect(text, isNot(contains('3220')));
    expect(text, isNot(contains('2.820')));
    expect(text, isNot(contains('3.220')));
    expect(text, isNot(contains('übrig')));
    expect(text, isNot(contains('Zielbudget')));
  });

  testWidgets('blendet Makrobalken bei makrosAnzeigen false aus', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: KalorienRingKarte(
            block: KalorienBlock(gesamt: 1800),
            eiweissG: 10,
            kohlenhydrateG: 50,
            fettG: 20,
            ziele: _ziele(),
            makrosAnzeigen: false,
          ),
        ),
      ),
    );

    final karte = find.byKey(const Key('kalorien_ring_karte'));
    expect(
      find.descendant(
        of: karte,
        matching: find.byKey(const Key('kalorien_ring_gesamt')),
      ),
      findsOneWidget,
    );
    for (final label in ['Eiweiß', 'Kohlenhydrate', 'Fett']) {
      expect(
        find.descendant(of: karte, matching: find.text(label)),
        findsNothing,
      );
    }
  });

  testWidgets('leerer Block zeigt Gedankenstrich ohne Crash', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: KalorienRingKarte(
            block: const KalorienBlock(),
            eiweissG: 0,
            kohlenhydrateG: 0,
            fettG: 0,
            ziele: _ziele(),
          ),
        ),
      ),
    );

    expect(find.text('–'), findsOneWidget);
    expect(find.text('Quelle: Health Connect'), findsNothing);
    expect(find.text('Quelle: Garmin'), findsNothing);
  });
}
