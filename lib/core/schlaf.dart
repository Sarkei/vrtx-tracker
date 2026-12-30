/// Fachliche Schlafwerte ohne erfundene oder interpolierte Messdaten.
enum SchlafPhase {
  tief('Tiefschlaf'),
  leicht('Leichtschlaf'),
  rem('REM-Schlaf'),
  wach('Wachzeit');

  const SchlafPhase(this.bezeichnung);
  final String bezeichnung;
}

class SchlafPhaseWert {
  final SchlafPhase phase;
  final int? sekunden;

  const SchlafPhaseWert(this.phase, this.sekunden);

  bool get vorhanden => sekunden != null && sekunden! >= 0;
  int get sekundenOderNull => vorhanden ? sekunden! : 0;
}

class SchlafTagDaten {
  final int? dauerS;
  final int? score;
  final String? qualitaet;
  final List<SchlafPhaseWert> phasen;

  const SchlafTagDaten({
    required this.dauerS,
    required this.score,
    required this.qualitaet,
    required this.phasen,
  });

  List<SchlafPhaseWert> get gemeldetePhasen =>
      phasen.where((phase) => phase.vorhanden).toList(growable: false);

  bool get hatPhasen =>
      gemeldetePhasen.any((phase) => phase.sekundenOderNull > 0);

  int? get phasenSumme {
    final gemeldet = gemeldetePhasen;
    if (gemeldet.isEmpty) return null;
    return gemeldet.fold<int>(
      0,
      (summe, phase) => summe + phase.sekundenOderNull,
    );
  }
}

String schlafDauerText(int? sekunden) {
  if (sekunden == null || sekunden < 0) return 'Nicht gespeichert';
  final stunden = sekunden ~/ 3600;
  final minuten = (sekunden % 3600) ~/ 60;
  return '$stunden h ${minuten.toString().padLeft(2, '0')} min';
}

String schlafMinutenText(int? sekunden) {
  if (sekunden == null || sekunden < 0) return 'Nicht gespeichert';
  return '${(sekunden / 60).round()} min';
}
