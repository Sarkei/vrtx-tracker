/// Getrenntes Kalorienmodell für Messwerte und Zielbudget.
/// Fehlende oder veraltete Garmin-Werte werden niemals zu 0 normalisiert.
library;

class CalorieBudgetInput {
  final double? istGesamtverbrauchKcal;
  final double? istAktivverbrauchKcal;
  final double? istRuheverbrauchKcal;
  final double gegessenKcal;
  final double basisBudgetKcal;
  final int zielOffsetKcal;
  final DateTime? datenStand;
  final DateTime jetzt;
  final Duration maxAlter;

  const CalorieBudgetInput({
    required this.istGesamtverbrauchKcal,
    required this.istAktivverbrauchKcal,
    required this.istRuheverbrauchKcal,
    required this.gegessenKcal,
    required this.basisBudgetKcal,
    this.zielOffsetKcal = 0,
    required this.datenStand,
    required this.jetzt,
    this.maxAlter = const Duration(hours: 26),
  }) : assert(zielOffsetKcal >= -500 && zielOffsetKcal <= 500);
}

class CalorieBudgetResult {
  final double? istGesamtverbrauchKcal;
  final double? istAktivverbrauchKcal;
  final double? istRuheverbrauchKcal;
  final double gegessenKcal;
  final double basisBudgetKcal;
  final int zielOffsetKcal;
  final double zielBudgetKcal;
  final double restKcal;
  final DateTime? datenStand;
  final bool datenVeraltet;
  final String quelle;

  const CalorieBudgetResult({
    required this.istGesamtverbrauchKcal,
    required this.istAktivverbrauchKcal,
    required this.istRuheverbrauchKcal,
    required this.gegessenKcal,
    required this.basisBudgetKcal,
    required this.zielOffsetKcal,
    required this.zielBudgetKcal,
    required this.restKcal,
    required this.datenStand,
    required this.datenVeraltet,
    required this.quelle,
  });

  bool get hatAktuelleMessung =>
      istGesamtverbrauchKcal != null && !datenVeraltet;

  double get fortschritt => zielBudgetKcal <= 0
      ? 0
      : (gegessenKcal / zielBudgetKcal).clamp(0.0, 1.0).toDouble();
}

CalorieBudgetResult calculateCalorieBudget(CalorieBudgetInput input) {
  if (!input.basisBudgetKcal.isFinite || input.basisBudgetKcal <= 0) {
    throw ArgumentError.value(
      input.basisBudgetKcal,
      'basisBudgetKcal',
      'Das Basisbudget muss eine positive endliche Zahl sein.',
    );
  }
  if (!input.gegessenKcal.isFinite || input.gegessenKcal < 0) {
    throw ArgumentError.value(
      input.gegessenKcal,
      'gegessenKcal',
      'Die aufgenommene Energie muss eine nichtnegative endliche Zahl sein.',
    );
  }
  final offset = input.zielOffsetKcal.clamp(-500, 500);
  final ziel = (input.basisBudgetKcal + offset)
      .clamp(1200.0, 6000.0)
      .toDouble();
  final veraltet =
      input.datenStand == null ||
      input.jetzt.difference(input.datenStand!).inMinutes.abs() >
          input.maxAlter.inMinutes;
  return CalorieBudgetResult(
    istGesamtverbrauchKcal: input.istGesamtverbrauchKcal,
    istAktivverbrauchKcal: input.istAktivverbrauchKcal,
    istRuheverbrauchKcal: input.istRuheverbrauchKcal,
    gegessenKcal: input.gegessenKcal,
    basisBudgetKcal: input.basisBudgetKcal,
    zielOffsetKcal: offset,
    zielBudgetKcal: ziel,
    restKcal: ziel - input.gegessenKcal,
    datenStand: input.datenStand,
    datenVeraltet: veraltet,
    quelle: input.istGesamtverbrauchKcal == null
        ? 'Profil- und Aktivitätsmodell'
        : veraltet
        ? 'Garmin Connect, Daten veraltet'
        : 'Garmin Connect, synchronisiert',
  );
}

/// Standard-Offset aus dem Trainingsziel. Ein expliziter Nutzer-Offset hat
/// immer Vorrang und wird auf den konfigurierbaren Bereich begrenzt.
int defaultCalorieOffset(String ziel, {int? nutzerOffset}) {
  if (nutzerOffset != null) return nutzerOffset.clamp(-500, 500);
  return switch (ziel) {
    'abnehmen' => -400,
    'muskeln' || 'muskelaufbau' => 250,
    'ausdauer' => 100,
    _ => 0,
  };
}

/// Berechnet das Budget aus einem bereits zielangepassten Profilziel.
/// Der Offset wird für die transparente Basisdarstellung herausgerechnet und
/// anschließend genau einmal wieder addiert. So entsteht keine Doppelzählung.
CalorieBudgetResult calculateCalorieBudgetFromTarget({
  required double profilZielKcal,
  required String trainingsZiel,
  required int? nutzerOffset,
  required double? istGesamtverbrauchKcal,
  required double? istAktivverbrauchKcal,
  required double? istRuheverbrauchKcal,
  required double gegessenKcal,
  required DateTime? datenStand,
  required DateTime jetzt,
  Duration maxAlter = const Duration(hours: 26),
}) {
  final offset = defaultCalorieOffset(
    trainingsZiel,
    nutzerOffset: nutzerOffset,
  );
  final basis = (profilZielKcal - offset).clamp(1.0, 6000.0).toDouble();
  return calculateCalorieBudget(
    CalorieBudgetInput(
      istGesamtverbrauchKcal: istGesamtverbrauchKcal,
      istAktivverbrauchKcal: istAktivverbrauchKcal,
      istRuheverbrauchKcal: istRuheverbrauchKcal,
      gegessenKcal: gegessenKcal,
      basisBudgetKcal: basis,
      zielOffsetKcal: offset,
      datenStand: datenStand,
      jetzt: jetzt,
      maxAlter: maxAlter,
    ),
  );
}
