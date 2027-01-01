/// Reine Aggregations- und Merge-Logik für Health Connect (Paket 2.2, C9).
///
/// Health Connect ist eine ZUSÄTZLICHE Quelle neben Garmin. Garmin bleibt
/// führend: Health Connect füllt ausschließlich Felder, die für einen Tag
/// noch fehlen (NULL). Die Aggregation roher Einzelwerte zu Tageswerten
/// und die Entscheidung, welche Felder gefüllt werden dürfen, liegen hier
/// bewusst ohne Plugin- und DB-Abhängigkeit, damit sie direkt unit-testbar
/// sind. Das Plugin selbst ist hinter `HealthConnectQuelle`
/// (`lib/data/health_connect.dart`) gekapselt.
library;

/// Art eines rohen Einzelwerts aus Health Connect.
enum HealthWertArt {
  schritte,
  schlafSitzung,
  schlafTief,
  schlafLeicht,
  schlafRem,
  schlafWach,
  herzfrequenz,
  ruhepuls,
  gewicht,
}

/// Ein roher Einzelwert. [wert] ist die numerische Größe in der
/// typischen Einheit (Schritte: Anzahl, Herzfrequenz/Ruhepuls: bpm,
/// Gewicht: kg). Bei Schlafw­erten zählt das Intervall [von]–[bis]
/// (Dauer in Sekunden), nicht [wert].
class HealthRohWert {
  final HealthWertArt art;
  final double wert;
  final DateTime von;
  final DateTime bis;

  const HealthRohWert({
    required this.art,
    required this.wert,
    required this.von,
    required this.bis,
  });
}

/// Aggregierte Tageswerte aus Health Connect. Fehlende Arten bleiben null.
class HealthTagWerte {
  final String tagYmd;
  int? schritte;
  int? schlafDauerS;
  int? tiefS;
  int? leichtS;
  int? remS;
  int? wachS;
  int? hfRuhe;
  int? hfMin;
  int? hfMax;
  double? gewichtKg;

  HealthTagWerte(this.tagYmd);

  bool get hatWerte =>
      schritte != null ||
      schlafDauerS != null ||
      hfRuhe != null ||
      hfMin != null ||
      hfMax != null ||
      gewichtKg != null;
}

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Gruppiert rohe Werte zu Tageswerten, aufsteigend nach Tag sortiert.
///
/// Zuordnung zum Tag:
/// - Schritte, Herzfrequenz, Ruhepuls und Gewicht: lokaler Tag von `von`.
/// - Schlaf: lokaler Tag von `bis` (der Aufwachtag), wie bei Garmin.
/// Schlaf-Dauer: Summe der Phasen, wenn Phasen vorliegen, sonst die
/// Sitzungsdauer. Ruhepuls: gerundeter Mittelwert des Tages. Gewicht:
/// der zeitlich letzte Wert des Tages.
List<HealthTagWerte> healthTageAggregieren(List<HealthRohWert> werte) {
  final tage = <String, HealthTagWerte>{};
  final sitzungS = <String, int>{};
  final phasenS = <String, int>{};
  final ruhepulsSumme = <String, double>{};
  final ruhepulsAnzahl = <String, int>{};
  final gewichtStand = <String, DateTime>{};

  HealthTagWerte tag(String schluessel) =>
      tage.putIfAbsent(schluessel, () => HealthTagWerte(schluessel));

  int dauerS(HealthRohWert w) {
    final s = w.bis.difference(w.von).inSeconds;
    return s > 0 ? s : 0;
  }

  for (final w in werte) {
    switch (w.art) {
      case HealthWertArt.schritte:
        final t = tag(_ymd(w.von));
        t.schritte = (t.schritte ?? 0) + w.wert.round();
      case HealthWertArt.herzfrequenz:
        final t = tag(_ymd(w.von));
        final bpm = w.wert.round();
        t.hfMin = t.hfMin == null ? bpm : (bpm < t.hfMin! ? bpm : t.hfMin!);
        t.hfMax = t.hfMax == null ? bpm : (bpm > t.hfMax! ? bpm : t.hfMax!);
      case HealthWertArt.ruhepuls:
        final schluessel = _ymd(w.von);
        tag(schluessel);
        ruhepulsSumme[schluessel] = (ruhepulsSumme[schluessel] ?? 0) + w.wert;
        ruhepulsAnzahl[schluessel] = (ruhepulsAnzahl[schluessel] ?? 0) + 1;
      case HealthWertArt.gewicht:
        final schluessel = _ymd(w.von);
        final t = tag(schluessel);
        final bisher = gewichtStand[schluessel];
        if (bisher == null || !w.von.isBefore(bisher)) {
          gewichtStand[schluessel] = w.von;
          t.gewichtKg = w.wert;
        }
      case HealthWertArt.schlafSitzung:
        final schluessel = _ymd(w.bis);
        tag(schluessel);
        sitzungS[schluessel] = (sitzungS[schluessel] ?? 0) + dauerS(w);
      case HealthWertArt.schlafTief:
        final schluessel = _ymd(w.bis);
        final t = tag(schluessel);
        final d = dauerS(w);
        t.tiefS = (t.tiefS ?? 0) + d;
        phasenS[schluessel] = (phasenS[schluessel] ?? 0) + d;
      case HealthWertArt.schlafLeicht:
        final schluessel = _ymd(w.bis);
        final t = tag(schluessel);
        final d = dauerS(w);
        t.leichtS = (t.leichtS ?? 0) + d;
        phasenS[schluessel] = (phasenS[schluessel] ?? 0) + d;
      case HealthWertArt.schlafRem:
        final schluessel = _ymd(w.bis);
        final t = tag(schluessel);
        final d = dauerS(w);
        t.remS = (t.remS ?? 0) + d;
        phasenS[schluessel] = (phasenS[schluessel] ?? 0) + d;
      case HealthWertArt.schlafWach:
        final schluessel = _ymd(w.bis);
        final t = tag(schluessel);
        final d = dauerS(w);
        t.wachS = (t.wachS ?? 0) + d;
        phasenS[schluessel] = (phasenS[schluessel] ?? 0) + d;
    }
  }

  for (final t in tage.values) {
    final anzahl = ruhepulsAnzahl[t.tagYmd] ?? 0;
    if (anzahl > 0) {
      t.hfRuhe = (ruhepulsSumme[t.tagYmd]! / anzahl).round();
    }
    final phasen = phasenS[t.tagYmd] ?? 0;
    final sitzung = sitzungS[t.tagYmd] ?? 0;
    if (phasen > 0) {
      t.schlafDauerS = phasen;
    } else if (sitzung > 0) {
      t.schlafDauerS = sitzung;
    }
  }

  return tage.values.where((t) => t.hatWerte).toList()
    ..sort((a, b) => a.tagYmd.compareTo(b.tagYmd));
}

/// Namen der HealthDays-Felder, die Health Connect grundsätzlich füllen
/// darf (Garmin bleibt führend, siehe [healthFuellFelder]).
const List<String> healthConnectFelder = [
  'schritte',
  'schlafDauerS',
  'tiefS',
  'leichtS',
  'remS',
  'wachS',
  'hfRuhe',
  'hfMin',
  'hfMax',
];

/// Merge-Regel (Garmin führend): Liefert die Teilmenge von
/// [healthConnectFelder], für die der Bestand ([bestand], Feldname →
/// aktueller Wert) noch keinen Wert hat und Health Connect
/// ([healthWerte], Feldname → Wert) einen Wert liefert. Felder mit
/// Bestandswert tauchen nie im Ergebnis auf.
List<String> healthFuellFelder({
  required Map<String, Object?> bestand,
  required Map<String, Object?> healthWerte,
}) {
  return [
    for (final feld in healthConnectFelder)
      if (bestand[feld] == null && healthWerte[feld] != null) feld,
  ];
}
