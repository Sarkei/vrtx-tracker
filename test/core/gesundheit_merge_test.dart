import 'package:flutter_test/flutter_test.dart';

import '../../lib/core/gesundheit_merge.dart';

void main() {
  test('HC überschreibt Garmin-Wert bei schritte', () {
    final ergebnis = gesundheitAufloesen(
      bestand: const {'schritte': 8000},
      bestandsQuellen: const {'schritte': quelleGarmin},
      quelle: quelleHealthConnect,
      eingehend: const {'schritte': 9999},
    );

    expect(ergebnis.zielWerte, const {'schritte': 9999});
    expect(ergebnis.quellen, const {'schritte': quelleHealthConnect});
  });

  test('Garmin überschreibt HC-Wert bei schritte nicht', () {
    final ergebnis = gesundheitAufloesen(
      bestand: const {'schritte': 9999},
      bestandsQuellen: const {'schritte': quelleHealthConnect},
      quelle: quelleGarmin,
      eingehend: const {'schritte': 8000},
    );

    expect(ergebnis.zielWerte.containsKey('schritte'), isFalse);
    expect(ergebnis.quellen, const {'schritte': quelleHealthConnect});
  });

  test('Garmin füllt eine Lücke bei schritte', () {
    final ergebnis = gesundheitAufloesen(
      bestand: const {'schritte': null},
      bestandsQuellen: const {},
      quelle: quelleGarmin,
      eingehend: const {'schritte': 7000},
    );

    expect(ergebnis.zielWerte, const {'schritte': 7000});
    expect(ergebnis.quellen, const {'schritte': quelleGarmin});
  });

  test('Garmin überschreibt seinen eigenen Wert', () {
    final ergebnis = gesundheitAufloesen(
      bestand: const {'schritte': 7000},
      bestandsQuellen: const {'schritte': quelleGarmin},
      quelle: quelleGarmin,
      eingehend: const {'schritte': 7100},
    );

    expect(ergebnis.zielWerte, const {'schritte': 7100});
    expect(ergebnis.quellen, const {'schritte': quelleGarmin});
  });

  test('HC schreibt stressAvg nicht', () {
    final ergebnis = gesundheitAufloesen(
      bestand: const {'stressAvg': 35},
      bestandsQuellen: const {'stressAvg': quelleGarmin},
      quelle: quelleHealthConnect,
      eingehend: const {'stressAvg': 80},
    );

    expect(ergebnis.zielWerte, isEmpty);
    expect(ergebnis.quellen, const {'stressAvg': quelleGarmin});
  });

  test('Garmin schreibt stressAvg', () {
    final ergebnis = gesundheitAufloesen(
      bestand: const {'stressAvg': 35},
      bestandsQuellen: const {'stressAvg': quelleGarmin},
      quelle: quelleGarmin,
      eingehend: const {'stressAvg': 50},
    );

    expect(ergebnis.zielWerte, const {'stressAvg': 50});
    expect(ergebnis.quellen, const {'stressAvg': quelleGarmin});
  });

  test('Garmin überschreibt HC-geführtes Feld ohne Provenienz', () {
    final ergebnis = gesundheitAufloesen(
      bestand: const {'schritte': 8000},
      bestandsQuellen: const {},
      quelle: quelleGarmin,
      eingehend: const {'schritte': 9000},
    );

    expect(ergebnis.zielWerte, const {'schritte': 9000});
    expect(ergebnis.quellen, const {'schritte': quelleGarmin});
  });

  test('null-Werte im Eingehenden werden ignoriert', () {
    final ergebnis = gesundheitAufloesen(
      bestand: const {'schritte': 8000, 'stressAvg': 35},
      bestandsQuellen: const {
        'schritte': quelleHealthConnect,
        'stressAvg': quelleGarmin,
      },
      quelle: quelleGarmin,
      eingehend: const {
        'schritte': null,
        'stressAvg': null,
        'hfRuhe': null,
      },
    );

    expect(ergebnis.zielWerte, isEmpty);
    expect(ergebnis.quellen, const {
      'schritte': quelleHealthConnect,
      'stressAvg': quelleGarmin,
    });
    expect(ergebnis.quellen.containsKey('hfRuhe'), isFalse);
  });

  test('quellenAusJson behandelt gültige und fehlende Daten', () {
    expect(
      quellenAusJson(
        '{"quellen":{"schritte":"healthConnect","stressAvg":"garmin"}}',
      ),
      const {
        'schritte': quelleHealthConnect,
        'stressAvg': quelleGarmin,
      },
    );
    expect(quellenAusJson('{'), isEmpty);
    expect(quellenAusJson(null), isEmpty);
    expect(quellenAusJson('{"andererWert":true}'), isEmpty);
  });

  test('quelleFuerFeld liefert den Wert oder null', () {
    const syncStatusJson =
        '{"quellen":{"schritte":"healthConnect","stressAvg":"garmin"}}';

    expect(
      quelleFuerFeld(syncStatusJson, 'schritte'),
      quelleHealthConnect,
    );
    expect(quelleFuerFeld(syncStatusJson, 'hfRuhe'), isNull);
    expect(quelleFuerFeld(null, 'schritte'), isNull);
  });
}
