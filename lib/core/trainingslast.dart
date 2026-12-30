/// Trainingslast ausschließlich aus tatsächlich erledigten lokalen Sätzen.
/// Die Berechnung erfindet keine Garmin-Werte und interpoliert keine Tage.
class TrainingslastSatz {
  final int sessionId;
  final DateTime startedAt;
  final bool done;
  final double? gewichtKg;
  final int? wiederholungen;

  const TrainingslastSatz({
    required this.sessionId,
    required this.startedAt,
    required this.done,
    required this.gewichtKg,
    required this.wiederholungen,
  });
}

class TrainingslastDaten {
  final List<(DateTime, double)> werte;
  final int einbezogeneSaetze;
  final int ausgeschlosseneSaetze;

  const TrainingslastDaten({
    required this.werte,
    required this.einbezogeneSaetze,
    required this.ausgeschlosseneSaetze,
  });
}

/// Summiert Gewicht × Wiederholungen je lokalem Kalendertag.
/// von und bis sind einschließlich. Sätze außerhalb des Zeitraums werden
/// weder als einbezogen noch als ausgeschlossen gezählt.
TrainingslastDaten trainingslastBerechnen(
  Iterable<TrainingslastSatz> saetze, {
  required DateTime von,
  required DateTime bis,
}) {
  final beginn = DateTime(von.year, von.month, von.day);
  final ende = DateTime(
    bis.year,
    bis.month,
    bis.day,
  ).add(const Duration(days: 1));
  final proTag = <DateTime, double>{};
  var einbezogen = 0;
  var ausgeschlossen = 0;

  for (final satz in saetze) {
    final started = satz.startedAt.toLocal();
    if (started.isBefore(beginn) || !started.isBefore(ende)) continue;
    final gewicht = satz.gewichtKg;
    final wiederholungen = satz.wiederholungen;
    if (!satz.done ||
        gewicht == null ||
        wiederholungen == null ||
        gewicht <= 0 ||
        wiederholungen <= 0) {
      ausgeschlossen += 1;
      continue;
    }
    final tag = DateTime(started.year, started.month, started.day);
    proTag[tag] = (proTag[tag] ?? 0) + gewicht * wiederholungen;
    einbezogen += 1;
  }

  final werte =
      proTag.entries.map((eintrag) => (eintrag.key, eintrag.value)).toList()
        ..sort((a, b) => a.$1.compareTo(b.$1));
  return TrainingslastDaten(
    werte: werte,
    einbezogeneSaetze: einbezogen,
    ausgeschlosseneSaetze: ausgeschlossen,
  );
}
