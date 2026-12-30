import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/trainingslast.dart';

void main() {
  final von = DateTime(2026, 12, 1);
  final bis = DateTime(2026, 12, 31);

  TrainingslastSatz satz({
    required DateTime startedAt,
    bool done = true,
    double? gewichtKg = 80,
    int? wiederholungen = 10,
    int sessionId = 1,
  }) => TrainingslastSatz(
    sessionId: sessionId,
    startedAt: startedAt,
    done: done,
    gewichtKg: gewichtKg,
    wiederholungen: wiederholungen,
  );

  test('summiert erledigte Sätze je Kalendertag und sortiert aufsteigend', () {
    final daten = trainingslastBerechnen(
      [
        satz(startedAt: DateTime(2026, 12, 3, 9), sessionId: 2),
        satz(
          startedAt: DateTime(2026, 12, 2, 9),
          gewichtKg: 80,
          wiederholungen: 10,
        ),
        satz(
          startedAt: DateTime(2026, 12, 2, 10),
          gewichtKg: 60,
          wiederholungen: 12,
          sessionId: 2,
        ),
        satz(
          startedAt: DateTime(2026, 12, 3, 10),
          gewichtKg: 100,
          wiederholungen: 5,
        ),
      ],
      von: von,
      bis: bis,
    );

    expect(daten.werte, hasLength(2));
    expect(daten.werte[0].$1, DateTime(2026, 12, 2));
    expect(daten.werte[0].$2, 1520);
    expect(daten.werte[1].$1, DateTime(2026, 12, 3));
    expect(daten.werte[1].$2, 1300);
    expect(daten.einbezogeneSaetze, 4);
    expect(daten.ausgeschlosseneSaetze, 0);
  });

  test('schließt offene, fehlende und unplausible Angaben transparent aus', () {
    final daten = trainingslastBerechnen(
      [
        satz(startedAt: DateTime(2026, 12, 2), done: false),
        satz(startedAt: DateTime(2026, 12, 2), gewichtKg: null),
        satz(startedAt: DateTime(2026, 12, 2), wiederholungen: null),
        satz(startedAt: DateTime(2026, 12, 2), gewichtKg: 0),
        satz(startedAt: DateTime(2026, 12, 2), wiederholungen: 0),
        satz(startedAt: DateTime(2026, 12, 2), gewichtKg: -5),
        satz(startedAt: DateTime(2026, 12, 2), wiederholungen: -2),
        satz(startedAt: DateTime(2026, 12, 2)),
        satz(startedAt: DateTime(2027, 1, 1)),
      ],
      von: von,
      bis: bis,
    );

    expect(daten.werte, hasLength(1));
    expect(daten.werte.single.$2, 800);
    expect(daten.einbezogeneSaetze, 1);
    expect(daten.ausgeschlosseneSaetze, 7);
  });

  test('berücksichtigt beide Zeitraumgrenzen einschließlich', () {
    final daten = trainingslastBerechnen(
      [
        satz(startedAt: DateTime(2026, 11, 30, 23, 59)),
        satz(startedAt: DateTime(2026, 12, 1)),
        satz(startedAt: DateTime(2026, 12, 31, 23, 59)),
        satz(startedAt: DateTime(2027, 1, 1)),
      ],
      von: von,
      bis: bis,
    );

    expect(daten.werte, hasLength(2));
    expect(daten.einbezogeneSaetze, 2);
    expect(daten.ausgeschlosseneSaetze, 0);
  });

  test('liefert ohne Sätze einen leeren Verlauf', () {
    final daten = trainingslastBerechnen(const [], von: von, bis: bis);
    expect(daten.werte, isEmpty);
    expect(daten.einbezogeneSaetze, 0);
    expect(daten.ausgeschlosseneSaetze, 0);
  });
}
