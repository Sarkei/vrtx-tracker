import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/calc.dart';

void main() {
  group('e1RM nach Epley', () {
    test('8 Wiederholungen mit 80 kg', () {
      expect(e1RM(wiederholungen: 8, gewichtKg: 80)! > 100, true);
      expect(e1RM(wiederholungen: 8, gewichtKg: 80)! < 103, true);
    });
    test('Ein Maximum bleibt erhalten', () {
      expect(e1RM(wiederholungen: 1, gewichtKg: 120), closeTo(124.0, 0.01));
    });
    test('Ungültige Sätze liefern null', () {
      expect(e1RM(wiederholungen: 0, gewichtKg: 80), null);
      expect(e1RM(wiederholungen: 8, gewichtKg: -5), null);
      expect(e1RM(wiederholungen: 25, gewichtKg: 80), null);
    });
  });

  group('Cardio-Kalorien', () {
    test('Laufen verbraucht mehr als Radfahren bei gleichem Gewicht', () {
      final laufen = cardioKcal(typ: 'laufen', gewichtKg: 80, dauerSek: 1800);
      final rad = cardioKcal(typ: 'radfahren', gewichtKg: 80, dauerSek: 1800);
      expect(laufen > rad, true);
      expect(rad > 0, true);
    });
    test('Dauer null ergibt null Kalorien', () {
      expect(cardioKcal(typ: 'laufen', gewichtKg: 80, dauerSek: 0), 0);
    });
  });

  group('BMR und TDEE', () {
    test('Mifflin-St-Jeor für einen 80 kg Mann', () {
      final wert = bmr(gewichtKg: 80, groesseCm: 180, alter: 22, wieMann: true);
      expect((wert - 1820).abs() < 1, true);
    });
    test('Frauen liegen unter Männern bei gleichen Daten', () {
      final mann = bmr(gewichtKg: 80, groesseCm: 180, alter: 22, wieMann: true);
      final frau = bmr(
        gewichtKg: 80,
        groesseCm: 180,
        alter: 22,
        wieMann: false,
      );
      expect(frau < mann, true);
    });
    test('Aktivitätsfaktor wird begrenzt', () {
      final tdee1 = tdee(
        gewichtKg: 80,
        groesseCm: 180,
        alter: 22,
        wieMann: true,
        aktivitaetsfaktor: 99,
      );
      final tdee2 = tdee(
        gewichtKg: 80,
        groesseCm: 180,
        alter: 22,
        wieMann: true,
        aktivitaetsfaktor: 1.9,
      );
      expect(tdee1, tdee2);
    });
  });

  group('Pace und Distanz', () {
    test('5 km in 30 Minuten ergeben 6:00 min/km', () {
      final sek = paceSekProKm(dauerSek: 1800, distanzM: 5000)!;
      expect(sek, 360);
    });
    test('Ohne Distanz kein Pace', () {
      expect(paceMinProKm(dauerSek: 1800, distanzM: 0), null);
    });
    test('kmh aus 10 km in 30 Minuten', () {
      expect(kmh(dauerSek: 1800, distanzM: 10000), 20);
    });
  });

  group('Haversine', () {
    test('Kurze Strecke in Frankfurt ist rund 1000 Meter', () {
      final d = haversineM(50.1109, 8.6821, 50.1109, 8.6965);
      expect(d > 900, true);
      expect(d < 1300, true);
    });
    test('Punktfolge summiert Teilstrecken', () {
      final d = streckeM([
        [50.0, 8.0],
        [50.01, 8.0],
        [50.02, 8.0],
      ]);
      expect(d > 2000, true);
    });
  });

  group('Makro-Summen', () {
    test('Summiert Kalorien und Makros', () {
      final s = makroSumme([
        {'kcal': 500.0, 'eiweiss': 30.0, 'kohlenhydrate': 50.0, 'fett': 10.0},
        {'kcal': 300.0, 'eiweiss': 10.0, 'kohlenhydrate': 20.0, 'fett': 8.0},
      ]);
      expect(s.kcal, 800);
      expect(s.eiweiss, 40);
    });
    test('Fehlende Makros zählen als null', () {
      final s = makroSumme([
        {'kcal': 100.0},
      ]);
      expect(s.eiweiss, 0);
    });
  });

  group('Tagesform', () {
    test('Gute Werte ergeben hohe Tagesform', () {
      final form = tagesform(
        schlafScore: 90,
        bodyBattery: 80,
        stressAvg: 20,
        schritte: 10000,
      );
      expect(form, isNotNull);
      expect(form! > 75, true);
    });
    test('Schlechter Schlaf drückt die Tagesform', () {
      final form = tagesform(
        schlafScore: 40,
        bodyBattery: 30,
        stressAvg: 60,
        schritte: 2000,
      );
      expect(form, isNotNull);
      expect(form! < 50, true);
    });
    test('Ohne Daten bleibt die Tagesform null', () {
      expect(tagesform(), null);
    });
  });

  group('Portionen und Overload', () {
    test('Portionsrechnung', () {
      expect(portionsKcal(kcal100: 372, gramm: 50), 186);
    });
    test('Unter Ziel: Wiederholungen steigern', () {
      final v = overloadVorschlag(letzteReps: 7, letztesGewicht: 80);
      expect(v.contains('8 Wdh'), true);
    });
    test('Über Ziel: Gewicht steigt', () {
      final v = overloadVorschlag(letzteReps: 12, letztesGewicht: 80);
      expect(v.contains('kg'), true);
    });
  });
}
