import 'package:flutter_test/flutter_test.dart';

import '../../lib/core/gesundheit_merge.dart';
import '../../lib/core/kalorien_block.dart';
import '../../lib/data/db.dart';

void main() {
  test('Gemischte Alt-Zeile leitet passiv aus HC-Werten ab', () {
    final block = kalorienBlockAufloesen(
      _tag(
        kcalGesamt: 2500,
        kcalAktiv: 800,
        kcalRuhe: 999,
        syncStatusJson:
            '{"quellen":{"kcalGesamt":"healthConnect",'
            '"kcalAktiv":"healthConnect","kcalRuhe":"garmin"}}',
      ),
    );

    expect(block.gesamt, 2500);
    expect(block.aktiv, 800);
    expect(block.passiv, 1700);
    expect(block.quelle, quelleHealthConnect);
  });

  test('HC-Zeile übernimmt stand und quelleName aus kcalBlock-JSON', () {
    final block = kalorienBlockAufloesen(
      _tag(
        kcalGesamt: 2500,
        kcalAktiv: 800,
        kcalRuhe: 1700,
        syncStatusJson:
            '{"quellen":{"kcalGesamt":"healthConnect",'
            '"kcalAktiv":"healthConnect","kcalRuhe":"healthConnect"},'
            '"kcalBlock":{"quelleName":"Samsung Health",'
            '"stand":"2025-01-02T10:15:30.000Z"}}',
      ),
    );

    expect(block.stand, DateTime.utc(2025, 1, 2, 10, 15, 30));
    expect(block.quelleName, 'Samsung Health');
    expect(block.quelle, quelleHealthConnect);
  });

  test('HC-Zeile kann aktiv aus passiv ableiten', () {
    final block = kalorienBlockAufloesen(
      _tag(
        kcalGesamt: 2500,
        kcalRuhe: 1700,
        syncStatusJson:
            '{"quellen":{"kcalGesamt":"healthConnect",'
            '"kcalRuhe":"healthConnect"}}',
      ),
    );

    expect(block.aktiv, 800);
    expect(block.passiv, 1700);
  });

  test('Garmin-Zeile ohne Provenienz behält das gespeicherte Tripel', () {
    final block = kalorienBlockAufloesen(
      _tag(
        datenBis: '2025-01-02T23:45:00.000Z',
        kcalGesamt: 2500,
        kcalAktiv: 800,
        kcalRuhe: 999,
      ),
    );

    expect(block.gesamt, 2500);
    expect(block.aktiv, 800);
    expect(block.passiv, 999);
    expect(block.quelle, quelleGarmin);
    expect(block.quelleName, isNull);
    expect(block.stand, DateTime.utc(2025, 1, 2, 23, 45));
  });

  test('Fehlender Tag oder Gesamtwert ergibt einen leeren Block', () {
    final bloecke = [
      kalorienBlockAufloesen(null),
      kalorienBlockAufloesen(_tag(kcalAktiv: 800, kcalRuhe: 1700)),
    ];

    for (final block in bloecke) {
      expect(block.hatWert, isFalse);
      expect(block.gesamt, isNull);
      expect(block.aktiv, isNull);
      expect(block.passiv, isNull);
      expect(block.quelle, isNull);
      expect(block.quelleName, isNull);
      expect(block.stand, isNull);
    }
  });
}

HealthDay _tag({
  String? datenBis,
  int? kcalAktiv,
  int? kcalGesamt,
  int? kcalRuhe,
  String? syncStatusJson,
  DateTime? aktualisiert,
}) {
  return HealthDay(
    tagYmd: '2025-01-02',
    datenBis: datenBis,
    schritte: null,
    distanzM: null,
    etagen: null,
    kcalAktiv: kcalAktiv,
    kcalGesamt: kcalGesamt,
    kcalRuhe: kcalRuhe,
    hfRuhe: null,
    hfMin: null,
    hfMax: null,
    stressAvg: null,
    stressMax: null,
    bbMax: null,
    bbMin: null,
    spo2: null,
    atem: null,
    hrv: null,
    hrvStatus: null,
    vo2max: null,
    fitnessAlter: null,
    readiness: null,
    readinessLevel: null,
    trainingsStatus: null,
    fitnessTrend: null,
    schlafDauerS: null,
    schlafScore: null,
    schlafQualitaet: null,
    tiefS: null,
    leichtS: null,
    remS: null,
    wachS: null,
    schlafStress: null,
    schlafHf: null,
    spo2Nacht: null,
    atemNacht: null,
    syncStatusJson: syncStatusJson,
    aktualisiert: aktualisiert ?? DateTime.utc(2025, 1, 2, 12),
  );
}
