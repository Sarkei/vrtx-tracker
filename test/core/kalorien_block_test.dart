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

  test('HC-Zeile ohne HC-Aktiv ignoriert gespeichertes passiv', () {
    final block = kalorienBlockAufloesen(
      _tag(
        kcalGesamt: 2500,
        kcalRuhe: 1700,
        syncStatusJson:
            '{"quellen":{"kcalGesamt":"healthConnect",'
            '"kcalRuhe":"healthConnect"}}',
      ),
    );

    expect(block.aktiv, isNull);
    expect(block.passiv, 2500);
  });

  test('Garmin-Zeile ohne Provenienz erzwingt den Summen-Zwang', () {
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
    expect(block.passiv, 1700);
    expect(block.quelle, quelleGarmin);
    expect(block.quelleName, isNull);
    expect(block.stand, DateTime.utc(2025, 1, 2, 23, 45));
  });

  test('HC-Altbestand heilt widersprüchlichen kcal-Split beim Lesen', () {
    final block = kalorienBlockAufloesen(
      _tag(
        kcalGesamt: 1924,
        kcalAktiv: 42,
        kcalRuhe: 1043,
        syncStatusJson:
            '{"quellen":{"kcalGesamt":"healthConnect",'
            '"kcalAktiv":"healthConnect","kcalRuhe":"healthConnect"},'
            '"kcalBlock":{"stand":"2025-01-02T10:15:30.000Z"}}',
      ),
    );

    expect(block.gesamt, 1924);
    expect(block.aktiv, 42);
    expect(block.passiv, 1882);
  });

  test('HC-Altbestand mit Zukunftsstand wird auf jetzt gekappt', () {
    final morgen = DateTime.now().add(const Duration(days: 1));
    final block = kalorienBlockAufloesen(
      _tag(
        kcalGesamt: 1924,
        syncStatusJson:
            '{"quellen":{"kcalGesamt":"healthConnect"},'
            '"kcalBlock":{"stand":"${morgen.toIso8601String()}"}}',
      ),
    );

    expect(block.stand, isNotNull);
    expect(block.stand!.isAfter(DateTime.now()), isFalse);
  });

  test('Garmin-Altbestand heilt widersprüchlichen kcal-Split', () {
    final block = kalorienBlockAufloesen(
      _tag(
        kcalGesamt: 2000,
        kcalAktiv: 100,
        kcalRuhe: 1500,
        syncStatusJson:
            '{"quellen":{"kcalGesamt":"garmin",'
            '"kcalAktiv":"garmin","kcalRuhe":"garmin"}}',
      ),
    );

    expect(block.gesamt, 2000);
    expect(block.aktiv, 100);
    expect(block.passiv, 1900);
  });

  test('HC-Zeile ohne HC-Aktiv setzt passiv auf gesamt', () {
    final block = kalorienBlockAufloesen(
      _tag(
        kcalGesamt: 1924,
        kcalAktiv: 42,
        kcalRuhe: 1043,
        syncStatusJson:
            '{"quellen":{"kcalGesamt":"healthConnect",'
            '"kcalAktiv":"garmin","kcalRuhe":"healthConnect"}}',
      ),
    );

    expect(block.aktiv, isNull);
    expect(block.passiv, 1924);
  });

  test('Garmin-Zukunftsstand aus datenBis wird auf jetzt gekappt', () {
    final morgen = DateTime.now().add(const Duration(days: 1));
    final block = kalorienBlockAufloesen(
      _tag(
        datenBis: morgen.toIso8601String(),
        kcalGesamt: 2000,
        kcalAktiv: 100,
        kcalRuhe: 1900,
      ),
    );

    expect(block.stand, isNotNull);
    expect(block.stand!.isAfter(DateTime.now()), isFalse);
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
