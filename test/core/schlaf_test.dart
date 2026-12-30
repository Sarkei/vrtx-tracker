import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/schlaf.dart';

void main() {
  test('Fehlende Schlafdauer wird nicht aus Phasen ersetzt', () {
    const daten = SchlafTagDaten(
      dauerS: null,
      score: null,
      qualitaet: null,
      phasen: [
        SchlafPhaseWert(SchlafPhase.tief, 3600),
        SchlafPhaseWert(SchlafPhase.leicht, 7200),
        SchlafPhaseWert(SchlafPhase.rem, null),
        SchlafPhaseWert(SchlafPhase.wach, 600),
      ],
    );

    expect(daten.dauerS, isNull);
    expect(daten.phasenSumme, 11400);
    expect(daten.gemeldetePhasen, hasLength(3));
    expect(schlafDauerText(daten.dauerS), 'Nicht gespeichert');
    expect(schlafMinutenText(null), 'Nicht gespeichert');
  });

  test('Null und negative Werte bleiben fachlich getrennt', () {
    expect(schlafDauerText(0), '0 h 00 min');
    expect(schlafMinutenText(0), '0 min');
    expect(schlafDauerText(-1), 'Nicht gespeichert');
    expect(const SchlafPhaseWert(SchlafPhase.rem, -1).vorhanden, isFalse);
    expect(const SchlafPhaseWert(SchlafPhase.rem, 0).vorhanden, isTrue);
  });

  test('Dauer und Minuten werden ohne Dezimalraten formatiert', () {
    expect(schlafDauerText(25200), '7 h 00 min');
    expect(schlafDauerText(27780), '7 h 43 min');
    expect(schlafMinutenText(5400), '90 min');
  });
}
