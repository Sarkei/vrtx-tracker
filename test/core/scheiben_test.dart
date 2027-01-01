import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/scheiben.dart';

void main() {
  test('exakter Treffer: 100 kg auf 20-kg-Stange', () {
    final e = scheibenFuer(zielKg: 100);
    // Pro Seite 40 kg = 25 + 15.
    expect(e.proSeite, [25, 15]);
    expect(e.erreichtKg, 100);
    expect(e.restKg, 0);
    expect(e.exakt, isTrue);
    expect(e.unterStange, isFalse);
    expect(e.anzahlProSeite, {25: 1, 15: 1});
  });

  test('exakter Treffer mit Wiederholungen: 140 kg', () {
    final e = scheibenFuer(zielKg: 140);
    // Pro Seite 60 kg = 25 + 25 + 10.
    expect(e.proSeite, [25, 25, 10]);
    expect(e.erreichtKg, 140);
    expect(e.exakt, isTrue);
  });

  test('kleinste Scheibe: 22,5 kg ist exakt erreichbar', () {
    final e = scheibenFuer(zielKg: 22.5);
    expect(e.proSeite, [1.25]);
    expect(e.erreichtKg, 22.5);
    expect(e.exakt, isTrue);
  });

  test('Rest-Fall: 101 kg ist nicht exakt erreichbar', () {
    final e = scheibenFuer(zielKg: 101);
    // Pro Seite 40,5 kg angepeilt; auflegbar sind 40 kg (25 + 15).
    expect(e.proSeite, [25, 15]);
    expect(e.erreichtKg, 100);
    expect(e.restKg, closeTo(1, 1e-9));
    expect(e.exakt, isFalse);
  });

  test('Rest-Fall knapp über der Stange: 21 kg fällt auf die Stange zurück', () {
    final e = scheibenFuer(zielKg: 21);
    // Pro Seite 0,5 kg — kleiner als die kleinste Scheibe (1,25 kg).
    expect(e.proSeite, isEmpty);
    expect(e.erreichtKg, 20);
    expect(e.restKg, closeTo(1, 1e-9));
    expect(e.exakt, isFalse);
    expect(e.unterStange, isFalse);
  });

  test('nur Stange: Ziel gleich Stangengewicht', () {
    final e = scheibenFuer(zielKg: 20);
    expect(e.proSeite, isEmpty);
    expect(e.erreichtKg, 20);
    expect(e.exakt, isTrue);
    expect(e.unterStange, isFalse);
  });

  test('unter Stangengewicht: nur leere Stange, negativer Rest', () {
    final e = scheibenFuer(zielKg: 12.5);
    expect(e.proSeite, isEmpty);
    expect(e.erreichtKg, 20);
    expect(e.restKg, closeTo(-7.5, 1e-9));
    expect(e.exakt, isFalse);
    expect(e.unterStange, isTrue);
  });

  test('15-kg-Stange: 60 kg exakt, 100 kg exakt', () {
    final e60 = scheibenFuer(zielKg: 60, stangenGewichtKg: stangeFrauenKg);
    // Pro Seite 22,5 kg = 20 + 2,5.
    expect(e60.proSeite, [20, 2.5]);
    expect(e60.erreichtKg, 60);
    expect(e60.exakt, isTrue);

    final e100 = scheibenFuer(zielKg: 100, stangenGewichtKg: 15);
    // Pro Seite 42,5 kg = 25 + 15 + 2,5.
    expect(e100.proSeite, [25, 15, 2.5]);
    expect(e100.erreichtKg, 100);
    expect(e100.exakt, isTrue);
  });

  test('15-kg-Stange: Ziel unter der Stange', () {
    final e = scheibenFuer(zielKg: 10, stangenGewichtKg: 15);
    expect(e.proSeite, isEmpty);
    expect(e.erreichtKg, 15);
    expect(e.unterStange, isTrue);
  });

  test('erreichtes Gewicht überschreitet das Ziel nie', () {
    // Ab dem Stangengewicht: darunter ist nur die leere Stange möglich
    // (eigener Test oben), ihr Gewicht liegt dann über dem Ziel.
    for (var ziel = 20.0; ziel <= 200; ziel += 0.5) {
      final e = scheibenFuer(zielKg: ziel);
      expect(e.erreichtKg, lessThanOrEqualTo(ziel + 1e-9), reason: 'Ziel $ziel');
      // Aufteilung ist absteigend sortiert.
      for (var i = 1; i < e.proSeite.length; i++) {
        expect(e.proSeite[i - 1], greaterThanOrEqualTo(e.proSeite[i]));
      }
    }
  });
}
