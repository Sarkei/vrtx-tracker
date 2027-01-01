import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/calc.dart';
import 'package:vrtx_tracker/core/pr_verlauf.dart';

void main() {
  PrSatzEintrag satz({
    String uebung = 'Kniebeuge',
    required DateTime startedAt,
    bool done = true,
    double? gewichtKg = 100,
    int? wiederholungen = 5,
  }) => PrSatzEintrag(
    uebung: uebung,
    startedAt: startedAt,
    done: done,
    gewichtKg: gewichtKg,
    wiederholungen: wiederholungen,
  );

  test('leere Historie liefert leeres Ergebnis ohne PR', () {
    final historie = prVerlaufBerechnen(const [], uebung: 'Kniebeuge');
    expect(historie.werte, isEmpty);
    expect(historie.prE1RmKg, isNull);
    expect(historie.prDatum, isNull);
    expect(historie.schwerstesGewichtKg, isNull);
    expect(historie.einbezogeneSaetze, 0);
    expect(historie.ausgeschlosseneSaetze, 0);
  });

  test('ein Satz ergibt einen Tageswert, der zugleich PR ist', () {
    final tag = DateTime(2026, 12, 20, 18, 30);
    final historie = prVerlaufBerechnen([satz(startedAt: tag)], uebung: 'Kniebeuge');
    final erwartet = e1RM(wiederholungen: 5, gewichtKg: 100)!;
    expect(historie.werte, hasLength(1));
    expect(historie.werte.single.$1, DateTime(2026, 12, 20));
    expect(historie.werte.single.$2, closeTo(erwartet, 1e-9));
    expect(historie.prE1RmKg, closeTo(erwartet, 1e-9));
    expect(historie.prDatum, DateTime(2026, 12, 20));
    expect(historie.schwerstesGewichtKg, 100);
    expect(historie.schwerstesDatum, DateTime(2026, 12, 20));
    expect(historie.einbezogeneSaetze, 1);
  });

  test('mehrere Tage: bestes e1RM je Tag, aufsteigend sortiert', () {
    final historie = prVerlaufBerechnen([
      satz(startedAt: DateTime(2026, 12, 22, 10), gewichtKg: 90, wiederholungen: 5),
      satz(startedAt: DateTime(2026, 12, 20, 10), gewichtKg: 100, wiederholungen: 5),
      // Schwächerer Satz am selben Tag darf den Tageswert nicht senken.
      satz(startedAt: DateTime(2026, 12, 20, 11), gewichtKg: 80, wiederholungen: 5),
      satz(startedAt: DateTime(2026, 12, 21, 10), gewichtKg: 110, wiederholungen: 3),
    ], uebung: 'Kniebeuge');

    expect(historie.werte, hasLength(3));
    expect(historie.werte[0].$1, DateTime(2026, 12, 20));
    expect(historie.werte[0].$2, closeTo(e1RM(wiederholungen: 5, gewichtKg: 100)!, 1e-9));
    expect(historie.werte[1].$1, DateTime(2026, 12, 21));
    expect(historie.werte[2].$1, DateTime(2026, 12, 22));
    expect(historie.einbezogeneSaetze, 4);
    expect(historie.ausgeschlosseneSaetze, 0);
  });

  test('PR ist das Maximum über alle Tage, mit erstem Erreichungsdatum', () {
    final historie = prVerlaufBerechnen([
      satz(startedAt: DateTime(2026, 12, 20), gewichtKg: 100, wiederholungen: 5),
      satz(startedAt: DateTime(2026, 12, 22), gewichtKg: 120, wiederholungen: 5),
      satz(startedAt: DateTime(2026, 12, 24), gewichtKg: 110, wiederholungen: 5),
      // Gleiches Maximum später: PR-Datum bleibt der erste Tag.
      satz(startedAt: DateTime(2026, 12, 26), gewichtKg: 120, wiederholungen: 5),
    ], uebung: 'Kniebeuge');

    expect(historie.prE1RmKg, closeTo(e1RM(wiederholungen: 5, gewichtKg: 120)!, 1e-9));
    expect(historie.prDatum, DateTime(2026, 12, 22));
    expect(historie.schwerstesGewichtKg, 120);
    expect(historie.schwerstesDatum, DateTime(2026, 12, 22));
  });

  test('schließt offene, fehlende und ungültige Sätze aus und zählt sie', () {
    final historie = prVerlaufBerechnen([
      satz(startedAt: DateTime(2026, 12, 20), done: false),
      satz(startedAt: DateTime(2026, 12, 20), gewichtKg: null),
      satz(startedAt: DateTime(2026, 12, 20), wiederholungen: null),
      satz(startedAt: DateTime(2026, 12, 20), gewichtKg: 0),
      // Über 20 Wiederholungen liefert e1RM null (Epley-Grenze in calc.dart).
      satz(startedAt: DateTime(2026, 12, 20), wiederholungen: 25),
      satz(startedAt: DateTime(2026, 12, 20)),
    ], uebung: 'Kniebeuge');

    expect(historie.werte, hasLength(1));
    expect(historie.einbezogeneSaetze, 1);
    expect(historie.ausgeschlosseneSaetze, 5);
  });

  test('Sätze anderer Übungen werden ignoriert, nicht ausgeschlossen', () {
    final historie = prVerlaufBerechnen([
      satz(startedAt: DateTime(2026, 12, 20)),
      satz(uebung: 'Bankdrücken', startedAt: DateTime(2026, 12, 20), done: false),
      satz(uebung: 'Bankdrücken', startedAt: DateTime(2026, 12, 21), gewichtKg: 80),
    ], uebung: 'Kniebeuge');

    expect(historie.werte, hasLength(1));
    expect(historie.einbezogeneSaetze, 1);
    expect(historie.ausgeschlosseneSaetze, 0);
  });

  test('prHistorienBerechnen gruppiert pro Übung und lässt leere weg', () {
    final historien = prHistorienBerechnen([
      satz(startedAt: DateTime(2026, 12, 20)),
      satz(uebung: 'Bankdrücken', startedAt: DateTime(2026, 12, 20), gewichtKg: 80, wiederholungen: 8),
      satz(uebung: 'Klimmzug', startedAt: DateTime(2026, 12, 20), done: false),
    ]);

    expect(historien.keys, containsAll(<String>['Kniebeuge', 'Bankdrücken']));
    expect(historien.containsKey('Klimmzug'), isFalse);
    expect(historien['Bankdrücken']!.prE1RmKg,
        closeTo(e1RM(wiederholungen: 8, gewichtKg: 80)!, 1e-9));
  });
}
