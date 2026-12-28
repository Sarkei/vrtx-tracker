import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/calc.dart';
import 'package:vrtx_tracker/core/training_engine.dart';

void main() {
  group('KalorienBudget 1.7', () {
    test('Rest und Fortschritt bleiben bei Überschreitung eindeutig', () {
      const budget = KalorienBudget(ziel: 2400, gegessen: 2500);
      expect(budget.rest, -100);
      expect(budget.anteil, 1);
    });

    test('Fortschritt wird an beiden Enden begrenzt', () {
      expect(const KalorienBudget(ziel: 2400, gegessen: 1200).anteil, 0.5);
      expect(const KalorienBudget(ziel: 2400, gegessen: -50).anteil, 0);
      expect(const KalorienBudget(ziel: 0, gegessen: 100).anteil, 0);
    });
  });

  group('Generatorwochentage 1.7', () {
    test('zwei bis sechs Trainingstage enthalten Ruhetage', () {
      expect(generatorWochentage(2), [1, 4]);
      expect(generatorWochentage(3), [1, 3, 5]);
      expect(generatorWochentage(4), [1, 2, 4, 5]);
      expect(generatorWochentage(5), [1, 2, 3, 5, 6]);
      expect(generatorWochentage(6), [1, 2, 3, 4, 5, 6]);
      for (var tage = 2; tage <= 6; tage++) {
        final wochentage = generatorWochentage(tage);
        expect(wochentage.length, tage);
        expect(wochentage.toSet().length, tage);
        expect(wochentage.every((tag) => tag >= 1 && tag <= 7), isTrue);
        if (tage < 6) {
          expect(wochentage.contains(7), isFalse);
        }
      }
    });

    test(
      'ungueltige Umfaenge und unveraenderliche Rückgaben werden abgelehnt',
      () {
        expect(() => generatorWochentage(1), throwsArgumentError);
        expect(() => generatorWochentage(7), throwsArgumentError);
        final tage = generatorWochentage(3);
        expect(() => tage.add(7), throwsUnsupportedError);
      },
    );
  });
}
