import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/nutrition_parser.dart';

void main() {
  const foods = [
    NutritionFoodRef(name: 'Haferflocken', portionG: 40, portionLabel: 'Portion'),
    NutritionFoodRef(name: 'Apfel', portionG: 150, portionLabel: '1 Stück'),
    NutritionFoodRef(name: 'Reis gekocht', portionG: 200),
  ];

  test(' Grammangabe vor dem Lebensmittel wird erkannt', () {
    final result = parseNutritionText('150 g Haferflocken', foods);
    expect(result.erkannt, isTrue);
    expect(result.food?.name, 'Haferflocken');
    expect(result.gramm, 150);
    expect(result.unit, 'g');
  });

  test('umgekehrte Reihenfolge und Komma werden erkannt', () {
    final result = parseNutritionText('Reis gekocht 125,5 g', foods);
    expect(result.erkannt, isTrue);
    expect(result.gramm, 125.5);
  });

  test('Stück verwendet die hinterlegte Portionsgrammatur', () {
    final result = parseNutritionText('2 Stück Apfel', foods);
    expect(result.erkannt, isTrue);
    expect(result.gramm, 300);
    expect(result.unit, 'Stück');
  });

  test('Kilogramm wird in Gramm umgerechnet', () {
    final result = parseNutritionText('1,5 kg Haferflocken', foods);
    expect(result.gramm, 1500);
    expect(result.amount, 1500);
  });

  test('unbekanntes Lebensmittel wird nicht mit erfundenen Werten akzeptiert', () {
    final result = parseNutritionText('100 g Unbekannt', foods);
    expect(result.erkannt, isFalse);
    expect(result.fehler, isNotNull);
  });

  test('Nährwerte werden linear aus der bestätigten Grammangabe berechnet', () {
    expect(naehrwertFuerMenge(370, 150), closeTo(555, 0.001));
    expect(naehrwertFuerMenge(370, null), 0);
  });
}
