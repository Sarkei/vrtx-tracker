/// Reine Logik des Scheibenrechners (C6): Welche Scheiben kommen pro
/// Seite auf die Stange, um ein Zielgewicht möglichst exakt zu treffen?
/// Bewusst ohne Flutter-Abhängigkeit, damit sie in Unit-Tests ohne
/// Emulator geprüft werden kann.
library;

/// Verfügbare Scheiben in kg, absteigend. Die Reihenfolge ist zugleich
/// die Greedy-Reihenfolge (größte Scheibe zuerst, innen nach außen).
const scheibenSortenKg = <double>[25, 20, 15, 10, 5, 2.5, 1.25];

/// Übliche Stangengewichte in kg: 20 (Männer) und 15 (Frauen).
const stangeMaennerKg = 20.0;
const stangeFrauenKg = 15.0;

/// Ergebnis einer Scheibenberechnung.
class ScheibenErgebnis {
  /// Vorgegebenes Zielgewicht in kg.
  final double zielKg;

  /// Gewicht der leeren Stange in kg.
  final double stangenGewichtKg;

  /// Scheiben für EINE Seite, absteigend sortiert (innen nach außen).
  /// Die andere Seite trägt dieselben Scheiben.
  final List<double> proSeite;

  /// Tatsächlich erreichbares Gesamtgewicht:
  /// Stange + 2 × Summe von [proSeite].
  final double erreichtKg;

  const ScheibenErgebnis({
    required this.zielKg,
    required this.stangenGewichtKg,
    required this.proSeite,
    required this.erreichtKg,
  });

  /// Nicht auflegbarer Rest: Ziel minus erreichtem Gewicht.
  /// Negativ, wenn das Ziel unter dem Stangengewicht liegt.
  double get restKg => zielKg - erreichtKg;

  /// True, wenn das Zielgewicht exakt erreicht wird.
  bool get exakt => restKg.abs() < 1e-9;

  /// True, wenn das Ziel unter dem Stangengewicht liegt; dann ist nur
  /// die leere Stange möglich ([erreichtKg] == Stangengewicht).
  bool get unterStange => zielKg < stangenGewichtKg - 1e-9;

  /// Anzahl je Scheibengröße für eine Seite, absteigend nach Größe.
  Map<double, int> get anzahlProSeite {
    final anzahl = <double, int>{};
    for (final scheibe in proSeite) {
      anzahl[scheibe] = (anzahl[scheibe] ?? 0) + 1;
    }
    return anzahl;
  }
}

/// Greedy-Aufteilung für [zielKg] bei gegebener Stange.
///
/// Pro Seite wird das halbe über der Stange liegende Gewicht von der
/// größten zur kleinsten Scheibe aufgefüllt. Was mit den vorhandenen
/// Scheiben nicht exakt aufgeht, bleibt als Rest stehen: Erreicht wird
/// dann das nächstniedrigere auflegbare Gewicht (nie mehr als das Ziel).
/// Ziele auf oder unter dem Stangengewicht ergeben nur die leere Stange.
ScheibenErgebnis scheibenFuer({
  required double zielKg,
  double stangenGewichtKg = stangeMaennerKg,
}) {
  final ziel = zielKg.isFinite && zielKg > 0 ? zielKg : 0.0;
  final stange = stangenGewichtKg.isFinite && stangenGewichtKg > 0
      ? stangenGewichtKg
      : stangeMaennerKg;
  if (ziel <= stange) {
    return ScheibenErgebnis(
      zielKg: ziel,
      stangenGewichtKg: stange,
      proSeite: const [],
      erreichtKg: stange,
    );
  }
  var restProSeite = (ziel - stange) / 2;
  final proSeite = <double>[];
  for (final scheibe in scheibenSortenKg) {
    while (restProSeite >= scheibe - 1e-9) {
      proSeite.add(scheibe);
      restProSeite -= scheibe;
    }
  }
  final summeProSeite = proSeite.fold<double>(0, (summe, s) => summe + s);
  return ScheibenErgebnis(
    zielKg: ziel,
    stangenGewichtKg: stange,
    proSeite: proSeite,
    erreichtKg: stange + 2 * summeProSeite,
  );
}
