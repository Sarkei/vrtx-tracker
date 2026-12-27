import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/makro.dart';

void main() {
  test('Standard: Eiweiß je kg, Fett 30 Prozent, Kohlenhydrate als Rest', () {
    final z = makroZiele(
      style: MakroStyle.standard,
      gewichtKg: 80,
      kcalZiel: 2400,
      trainingstag: false,
    );
    expect(z.eiweissG, 128);
    expect(z.fettG, 80);
    expect(z.kohlenhydrateG, 292);
  });

  test('High Protein erhöht Eiweiß auf 2,2 g je kg', () {
    final z = makroZiele(
      style: MakroStyle.highProtein,
      gewichtKg: 80,
      kcalZiel: 2400,
      trainingstag: false,
    );
    expect(z.eiweissG, 176);
    expect(z.kohlenhydrateG, 244);
  });

  test('Low Carb begrenzt Kohlenhydrate auf 20 Prozent der Kalorien', () {
    final z = makroZiele(
      style: MakroStyle.lowCarb,
      gewichtKg: 80,
      kcalZiel: 2400,
      trainingstag: false,
    );
    expect(z.eiweissG, 144);
    expect(z.kohlenhydrateG, 120);
    expect(z.fettG, 149);
  });

  test('Keto begrenzt Kohlenhydrate auf 25 g unabhängig vom Kalorienziel', () {
    final z = makroZiele(
      style: MakroStyle.keto,
      gewichtKg: 80,
      kcalZiel: 2400,
      trainingstag: false,
    );
    expect(z.kohlenhydrateG, 25);
    expect(z.fettG, 192);
  });

  test('Low Fat senkt Fett auf 20 Prozent der Kalorien', () {
    final z = makroZiele(
      style: MakroStyle.lowFat,
      gewichtKg: 80,
      kcalZiel: 2400,
      trainingstag: false,
    );
    expect(z.fettG, 53);
    expect(z.kohlenhydrateG, 321);
  });

  test('Carb Cycling unterscheidet Trainings- und Ruhetag', () {
    final training = makroZiele(
      style: MakroStyle.carbCycling,
      gewichtKg: 80,
      kcalZiel: 2000,
      trainingstag: true,
    );
    final ruhe = makroZiele(
      style: MakroStyle.carbCycling,
      gewichtKg: 80,
      kcalZiel: 2000,
      trainingstag: false,
    );
    expect(training.kohlenhydrateG, 250);
    expect(ruhe.kohlenhydrateG, 125);
    expect(training.fettG, lessThan(ruhe.fettG));
    expect(training.eiweissG, ruhe.eiweissG);
  });

  test('Stil-Schlüssel sind rundlaufstabil, unbekannte bleiben null', () {
    for (final style in MakroStyle.values) {
      expect(makroStyleVonSchluessel(style.schluessel), style);
    }
    expect(makroStyleVonSchluessel('paleo'), isNull);
    expect(makroStyleVonSchluessel(null), isNull);
    expect(MakroStyle.carbCycling.tagabhaengig, isTrue);
    expect(MakroStyle.standard.tagabhaengig, isFalse);
  });
}
