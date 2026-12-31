import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/calorie_budget.dart';

void main() {
  final jetzt = DateTime.utc(2026, 12, 30, 12);

  CalorieBudgetInput input({
    double? gesamt = 2600,
    DateTime? stand,
    int offset = -400,
  }) => CalorieBudgetInput(
    istGesamtverbrauchKcal: gesamt,
    istAktivverbrauchKcal: 600,
    istRuheverbrauchKcal: 2000,
    gegessenKcal: 1800,
    basisBudgetKcal: 2500,
    zielOffsetKcal: offset,
    datenStand: stand ?? jetzt,
    jetzt: jetzt,
  );

  group('Kalorienbudget', () {
    test('Ist-Verbrauch und Zielbudget bleiben getrennt', () {
      final result = calculateCalorieBudget(input());
      expect(result.istGesamtverbrauchKcal, 2600);
      expect(result.zielBudgetKcal, 2100);
      expect(result.restKcal, 300);
      expect(result.zielOffsetKcal, -400);
      expect(result.hatAktuelleMessung, true);
    });

    test('Veraltete Messung bleibt sichtbar, gilt aber nicht als aktuell', () {
      final result = calculateCalorieBudget(
        input(stand: jetzt.subtract(const Duration(hours: 30))),
      );
      expect(result.istGesamtverbrauchKcal, 2600);
      expect(result.hatAktuelleMessung, false);
      expect(result.datenVeraltet, true);
      expect(result.quelle, contains('veraltet'));
    });

    test('Fehlende Messung wird nicht zu null Kalorien', () {
      final result = calculateCalorieBudget(input(gesamt: null, stand: null));
      expect(result.istGesamtverbrauchKcal, null);
      expect(result.hatAktuelleMessung, false);
      expect(result.quelle, contains('Profil'));
    });

    test('Standard- und Nutzer-Offsets sind auf plus/minus 500 begrenzt', () {
      expect(defaultCalorieOffset('abnehmen'), -400);
      expect(defaultCalorieOffset('muskeln'), 250);
      expect(defaultCalorieOffset('abnehmen', nutzerOffset: 999), 500);
      expect(defaultCalorieOffset('abnehmen', nutzerOffset: -999), -500);
    });

    test('Profilziel und Offset werden nicht doppelt verrechnet', () {
      final result = calculateCalorieBudgetFromTarget(
        profilZielKcal: 2200,
        trainingsZiel: 'abnehmen',
        nutzerOffset: -200,
        istGesamtverbrauchKcal: 2600,
        istAktivverbrauchKcal: 600,
        istRuheverbrauchKcal: 2000,
        gegessenKcal: 1800,
        datenStand: jetzt,
        jetzt: jetzt,
      );
      expect(result.basisBudgetKcal, 2400);
      expect(result.zielOffsetKcal, -200);
      expect(result.zielBudgetKcal, 2200);
      expect(result.restKcal, 400);
    });

    test('Ungültiges Basisbudget wird abgelehnt', () {
      expect(
        () => calculateCalorieBudget(input().copyWithBasis(0)),
        throwsArgumentError,
      );
    });
  });
}

extension on CalorieBudgetInput {
  CalorieBudgetInput copyWithBasis(double basis) => CalorieBudgetInput(
    istGesamtverbrauchKcal: istGesamtverbrauchKcal,
    istAktivverbrauchKcal: istAktivverbrauchKcal,
    istRuheverbrauchKcal: istRuheverbrauchKcal,
    gegessenKcal: gegessenKcal,
    basisBudgetKcal: basis,
    zielOffsetKcal: zielOffsetKcal,
    datenStand: datenStand,
    jetzt: jetzt,
  );
}
