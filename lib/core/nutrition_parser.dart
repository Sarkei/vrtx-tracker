// Deterministischer Parser für schnelle Ernährungseinträge.
// Er erfindet keine Nährwerte: Die ausgewählte Referenz stammt aus der
// vorhandenen Lebensmittelbibliothek und wird anschließend bestätigt.

class NutritionFoodRef {
  final String name;
  final double? portionG;
  final String? portionLabel;

  const NutritionFoodRef({
    required this.name,
    this.portionG,
    this.portionLabel,
  });
}

class NutritionParseResult {
  final String originalText;
  final NutritionFoodRef? food;
  final double amount;
  final String unit;
  final double? gramm;
  final String? fehler;

  const NutritionParseResult({
    required this.originalText,
    required this.food,
    required this.amount,
    required this.unit,
    required this.gramm,
    this.fehler,
  });

  bool get erkannt => food != null && fehler == null;
}

String _normalisieren(String wert) {
  return wert
      .toLowerCase()
      .replaceAll('ä', 'a')
      .replaceAll('ö', 'o')
      .replaceAll('ü', 'u')
      .replaceAll('ß', 'ss')
      .trim();
}

NutritionParseResult parseNutritionText(
  String text,
  List<NutritionFoodRef> foods,
) {
  final original = text.trim();
  if (original.isEmpty) {
    return const NutritionParseResult(
      originalText: '',
      food: null,
      amount: 0,
      unit: 'g',
      gramm: null,
      fehler: 'Bitte beschreibe ein Lebensmittel und optional eine Menge.',
    );
  }

  final pattern = RegExp(
    r'^\s*(?:(\d+(?:[.,]\d+)?)\s*(kg|g|gramm|ml|milliliter|stück|stueck|stk\.?)?\s+)?(.+?)\s*$',
    caseSensitive: false,
  );
  final match = pattern.firstMatch(original);
  if (match == null) {
    return NutritionParseResult(
      originalText: original,
      food: null,
      amount: 0,
      unit: 'g',
      gramm: null,
      fehler: 'Die Eingabe konnte nicht gelesen werden. Beispiel: 150 g Haferflocken.',
    );
  }

  var amount = double.tryParse((match.group(1) ?? '1').replaceAll(',', '.')) ?? 1;
  var unit = (match.group(2) ?? '').toLowerCase();
  var name = (match.group(3) ?? '').trim();

  final reverse = RegExp(
    r'^(.+?)\s+(\d+(?:[.,]\d+)?)\s*(kg|g|gramm|ml|milliliter|stück|stueck|stk\.?)\s*$',
    caseSensitive: false,
  ).firstMatch(original);
  if (reverse != null) {
    name = reverse.group(1)!.trim();
    amount = double.tryParse(reverse.group(2)!.replaceAll(',', '.')) ?? amount;
    unit = reverse.group(3)!.toLowerCase();
  }

  if (unit.isEmpty) {
    unit = 'portion';
  }
  final normalizedName = _normalisieren(name);
  NutritionFoodRef? gefunden;
  for (final food in foods) {
    if (_normalisieren(food.name) == normalizedName) {
      gefunden = food;
      break;
    }
  }
  if (gefunden == null) {
    for (final food in foods) {
      if (_normalisieren(food.name).contains(normalizedName) ||
          normalizedName.contains(_normalisieren(food.name))) {
        gefunden = food;
        break;
      }
    }
  }
  if (gefunden == null) {
    return NutritionParseResult(
      originalText: original,
      food: null,
      amount: amount,
      unit: unit,
      gramm: null,
      fehler: 'Kein passendes Lebensmittel gefunden. Wähle einen Treffer aus der Suche.',
    );
  }

  double? gramm;
  var normaleEinheit = unit;
  if (unit == 'kg') {
    gramm = amount * 1000;
    normaleEinheit = 'g';
    amount = amount * 1000;
  } else if (unit == 'g' || unit == 'gramm' || unit == 'ml' || unit == 'milliliter') {
    gramm = amount;
    normaleEinheit = (unit == 'ml' || unit == 'milliliter') ? 'ml' : 'g';
  } else if (unit == 'stück' || unit == 'stueck' || unit.startsWith('stk')) {
    normaleEinheit = 'Stück';
    gramm = gefunden.portionG == null ? null : amount * gefunden.portionG!;
  } else {
    normaleEinheit = 'Portion';
    gramm = gefunden.portionG == null ? null : amount * gefunden.portionG!;
  }

  if (amount <= 0 || amount > 10000) {
    return NutritionParseResult(
      originalText: original,
      food: gefunden,
      amount: amount,
      unit: normaleEinheit,
      gramm: gramm,
      fehler: 'Bitte gib eine realistische Menge ein.',
    );
  }
  if ((normaleEinheit == 'Stück' || normaleEinheit == 'Portion') && gramm == null) {
    return NutritionParseResult(
      originalText: original,
      food: gefunden,
      amount: amount,
      unit: normaleEinheit,
      gramm: null,
      fehler: 'Für dieses Lebensmittel fehlt eine Grammangabe je Portion. Bitte Gramm wählen.',
    );
  }

  return NutritionParseResult(
    originalText: original,
    food: gefunden,
    amount: amount,
    unit: normaleEinheit,
    gramm: gramm,
  );
}

double naehrwertFuerMenge(double wert100, double? gramm) {
  if (gramm == null || gramm <= 0) return 0;
  return wert100 * gramm / 100;
}
