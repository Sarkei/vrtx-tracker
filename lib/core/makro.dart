/// Makro-Stile und Zielwerte. Bewusst ohne Flutter-Abhängigkeit, damit sie
/// in Unit-Tests ohne Emulator geprüft werden können.

library;

enum MakroStyle { standard, highProtein, lowCarb, keto, lowFat, carbCycling }

extension MakroStyleX on MakroStyle {
  String get schluessel => switch (this) {
        MakroStyle.standard => 'standard',
        MakroStyle.highProtein => 'high_protein',
        MakroStyle.lowCarb => 'low_carb',
        MakroStyle.keto => 'keto',
        MakroStyle.lowFat => 'low_fat',
        MakroStyle.carbCycling => 'carb_cycling',
      };

  String get name => switch (this) {
        MakroStyle.standard => 'Standard',
        MakroStyle.highProtein => 'High Protein',
        MakroStyle.lowCarb => 'Low Carb',
        MakroStyle.keto => 'Keto',
        MakroStyle.lowFat => 'Low Fat',
        MakroStyle.carbCycling => 'Carb Cycling',
      };

  String get beschreibung => switch (this) {
        MakroStyle.standard =>
          'Ausgewogene Verteilung für den Alltag. Eiweiß 1,6 g je kg Körpergewicht, Fett etwa 30 Prozent der Kalorien, Kohlenhydrate als Rest.',
        MakroStyle.highProtein =>
          'Viel Eiweiß für Muskelaufbau und Sättigung. Eiweiß 2,2 g je kg Körpergewicht, Fett etwa 30 Prozent, Kohlenhydrate als Rest.',
        MakroStyle.lowCarb =>
          'Wenige Kohlenhydrate (etwa 20 Prozent der Kalorien), Eiweiß 1,8 g je kg Körpergewicht, Fett als Rest.',
        MakroStyle.keto =>
          'Sehr kohlenhydratarm: maximal 25 g Kohlenhydrate, Eiweiß 1,8 g je kg Körpergewicht, Fett als Rest.',
        MakroStyle.lowFat =>
          'Fettarm mit viel Eiweiß und Kohlenhydraten. Eiweiß 2,0 g je kg Körpergewicht, Fett etwa 20 Prozent, Kohlenhydrate als Rest.',
        MakroStyle.carbCycling =>
          'Kohlenhydrate im Wechsel: an Trainingstagen etwa 50 Prozent der Kalorien, an Ruhetagen etwa 25 Prozent. Eiweiß 1,8 g je kg Körpergewicht, Fett als Rest.',
      };

  /// Carb Cycling hängt vom Tagetyp ab, alle anderen Stile nicht.
  bool get tagabhaengig => this == MakroStyle.carbCycling;
}

/// Normalisiert Stil-Schlüssel aus Onboarding, Server und älteren Installationen.
MakroStyle? makroStyleVonSchluessel(Object? wert) {
  if (wert is MakroStyle) return wert;
  if (wert is! String) return null;
  for (final style in MakroStyle.values) {
    if (style.schluessel == wert) return style;
  }
  return null;
}

/// Tagesziele in Gramm. Die Werte runden auf ganze Gramm; geringe
/// Rundungsdifferenzen zur Kalorienzahl sind beabsichtigt und unkritisch.
class MakroZiele {
  final MakroStyle style;
  final bool trainingstag;
  final int kcalZiel;
  final int eiweissG;
  final int kohlenhydrateG;
  final int fettG;

  const MakroZiele({
    required this.style,
    required this.trainingstag,
    required this.kcalZiel,
    required this.eiweissG,
    required this.kohlenhydrateG,
    required this.fettG,
  });
}

int _gramm(double wert) => wert <= 0 ? 0 : wert.round();

/// Ziele aus Stil, Körpergewicht und Kalorienziel. Carb Cycling unterscheidet
/// Trainings- und Ruhetage, alle anderen Stile ignorieren [trainingstag].
MakroZiele makroZiele({
  required MakroStyle style,
  required double gewichtKg,
  required int kcalZiel,
  required bool trainingstag,
}) {
  final kcal = kcalZiel.toDouble();
  double grammFettAusAnteil(double anteil) => (kcal * anteil) / 9;
  double grammKhAusAnteil(double anteil) => (kcal * anteil) / 4;

  int eiweiss;
  int kohlenhydrate;
  int fett;

  switch (style) {
    case MakroStyle.standard:
      eiweiss = _gramm(1.6 * gewichtKg);
      fett = _gramm(grammFettAusAnteil(0.30));
      kohlenhydrate =
          _gramm((kcal - eiweiss * 4 - fett * 9) / 4);
    case MakroStyle.highProtein:
      eiweiss = _gramm(2.2 * gewichtKg);
      fett = _gramm(grammFettAusAnteil(0.30));
      kohlenhydrate =
          _gramm((kcal - eiweiss * 4 - fett * 9) / 4);
    case MakroStyle.lowCarb:
      eiweiss = _gramm(1.8 * gewichtKg);
      kohlenhydrate = _gramm(grammKhAusAnteil(0.20));
      fett = _gramm((kcal - eiweiss * 4 - kohlenhydrate * 4) / 9);
    case MakroStyle.keto:
      eiweiss = _gramm(1.8 * gewichtKg);
      kohlenhydrate = 25;
      fett = _gramm((kcal - eiweiss * 4 - 100) / 9);
    case MakroStyle.lowFat:
      eiweiss = _gramm(2.0 * gewichtKg);
      fett = _gramm(grammFettAusAnteil(0.20));
      kohlenhydrate =
          _gramm((kcal - eiweiss * 4 - fett * 9) / 4);
    case MakroStyle.carbCycling:
      eiweiss = _gramm(1.8 * gewichtKg);
      if (trainingstag) {
        kohlenhydrate = _gramm(grammKhAusAnteil(0.50));
        fett = _gramm((kcal - eiweiss * 4 - kohlenhydrate * 4) / 9);
      } else {
        kohlenhydrate = _gramm(grammKhAusAnteil(0.25));
        fett = _gramm((kcal - eiweiss * 4 - kohlenhydrate * 4) / 9);
      }
  }

  return MakroZiele(
    style: style,
    trainingstag: trainingstag,
    kcalZiel: kcalZiel,
    eiweissG: eiweiss,
    kohlenhydrateG: kohlenhydrate,
    fettG: fett,
  );
}
