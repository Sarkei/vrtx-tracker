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
  distanz,
  kcalGesamt,
  kcalAktiv,
  kcalRuhe,
  etagen,
  spo2,
  atem,
  hrv,
  vo2max,
  koerperFett,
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
  final String quelle;

  const HealthRohWert({
    required this.art,
    required this.wert,
    required this.von,
    required this.bis,
    this.quelle = 'unbekannt',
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
  int? distanzM;
  int? kcalGesamt;
  int? kcalAktiv;
  int? kcalRuhe;
  String? kcalQuelleName;
  DateTime? kcalStand;
  int? etagen;
  double? spo2;
  double? atem;
  double? hrv;
  double? vo2max;
  double? koerperFettProzent;

  HealthTagWerte(this.tagYmd);

  bool get hatWerte =>
      schritte != null ||
      schlafDauerS != null ||
      hfRuhe != null ||
      hfMin != null ||
      hfMax != null ||
      gewichtKg != null ||
      distanzM != null ||
      kcalGesamt != null ||
      kcalAktiv != null ||
      kcalRuhe != null ||
      etagen != null ||
      spo2 != null ||
      atem != null ||
      hrv != null ||
      vo2max != null ||
      koerperFettProzent != null;
}

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class _KcalGruppe {
  final String quelle;
  int? gesamt;
  int? aktiv;
  int? ruhe;
  DateTime? stand;

  _KcalGruppe(this.quelle);

  bool get vollstaendig => gesamt != null && aktiv != null && ruhe != null;

  void hinzufuegen(HealthRohWert w) {
    switch (w.art) {
      case HealthWertArt.kcalGesamt:
        gesamt = (gesamt ?? 0) + w.wert.round();
      case HealthWertArt.kcalAktiv:
        aktiv = (aktiv ?? 0) + w.wert.round();
      case HealthWertArt.kcalRuhe:
        ruhe = (ruhe ?? 0) + w.wert.round();
      default:
        return;
    }
    final bisher = stand;
    if (bisher == null || !w.bis.isBefore(bisher)) {
      stand = w.bis;
    }
  }

  void ableiten() {
    if (gesamt == null && aktiv != null && ruhe != null) {
      gesamt = aktiv! + ruhe!;
    } else if (gesamt != null && aktiv != null) {
      final abgeleitet = gesamt! - aktiv!;
      ruhe = abgeleitet > 0 ? abgeleitet : 0;
    } else if (gesamt != null && aktiv == null) {
      ruhe = gesamt;
    }
  }
}

/// Gruppiert rohe Werte zu Tageswerten, aufsteigend nach Tag sortiert.
///
/// Zuordnung zum Tag:
/// - Schritte, Herzfrequenz, Ruhepuls und Gewicht: lokaler Tag von `von`.
/// - Schlaf: lokaler Tag von `bis` (der Aufwachtag), wie bei Garmin.
/// Schlaf-Dauer: Summe der Phasen, wenn Phasen vorliegen, sonst die
/// Sitzungsdauer. Ruhepuls: gerundeter Mittelwert des Tages. Gewicht:
/// der zeitlich letzte Wert des Tages.
List<HealthTagWerte> healthTageAggregieren(
  List<HealthRohWert> werte, {
  DateTime? jetzt,
}) {
  final referenzzeit = jetzt ?? DateTime.now();
  final tage = <String, HealthTagWerte>{};
  final sitzungS = <String, int>{};
  final phasenS = <String, int>{};
  final ruhepulsSumme = <String, double>{};
  final ruhepulsAnzahl = <String, int>{};
  final gewichtStand = <String, DateTime>{};
  final spo2Summe = <String, double>{};
  final spo2Anzahl = <String, int>{};
  final atemSumme = <String, double>{};
  final atemAnzahl = <String, int>{};
  final hrvSumme = <String, double>{};
  final hrvAnzahl = <String, int>{};
  final vo2maxStand = <String, DateTime>{};
  final koerperFettStand = <String, DateTime>{};
  final kcalGruppen = <String, Map<String, _KcalGruppe>>{};

  HealthTagWerte tag(String schluessel) =>
      tage.putIfAbsent(schluessel, () => HealthTagWerte(schluessel));

  void kcalHinzufuegen(HealthRohWert w) {
    final schluessel = _ymd(w.von);
    tag(schluessel);
    final gruppen = kcalGruppen.putIfAbsent(
      schluessel,
      () => <String, _KcalGruppe>{},
    );
    gruppen.putIfAbsent(w.quelle, () => _KcalGruppe(w.quelle)).hinzufuegen(w);
  }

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
      case HealthWertArt.distanz:
        final t = tag(_ymd(w.von));
        t.distanzM = (t.distanzM ?? 0) + w.wert.round();
      case HealthWertArt.kcalGesamt:
      case HealthWertArt.kcalAktiv:
      case HealthWertArt.kcalRuhe:
        kcalHinzufuegen(w);
      case HealthWertArt.etagen:
        final t = tag(_ymd(w.von));
        t.etagen = (t.etagen ?? 0) + w.wert.round();
      case HealthWertArt.spo2:
        final schluessel = _ymd(w.von);
        tag(schluessel);
        spo2Summe[schluessel] = (spo2Summe[schluessel] ?? 0) + w.wert;
        spo2Anzahl[schluessel] = (spo2Anzahl[schluessel] ?? 0) + 1;
      case HealthWertArt.atem:
        final schluessel = _ymd(w.von);
        tag(schluessel);
        atemSumme[schluessel] = (atemSumme[schluessel] ?? 0) + w.wert;
        atemAnzahl[schluessel] = (atemAnzahl[schluessel] ?? 0) + 1;
      case HealthWertArt.hrv:
        final schluessel = _ymd(w.von);
        tag(schluessel);
        hrvSumme[schluessel] = (hrvSumme[schluessel] ?? 0) + w.wert;
        hrvAnzahl[schluessel] = (hrvAnzahl[schluessel] ?? 0) + 1;
      case HealthWertArt.vo2max:
        final schluessel = _ymd(w.von);
        final t = tag(schluessel);
        final bisher = vo2maxStand[schluessel];
        if (bisher == null || !w.von.isBefore(bisher)) {
          vo2maxStand[schluessel] = w.von;
          t.vo2max = w.wert;
        }
      case HealthWertArt.koerperFett:
        final schluessel = _ymd(w.von);
        final t = tag(schluessel);
        final bisher = koerperFettStand[schluessel];
        if (bisher == null || !w.von.isBefore(bisher)) {
          koerperFettStand[schluessel] = w.von;
          t.koerperFettProzent = w.wert;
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
    final gruppen = kcalGruppen[t.tagYmd];
    if (gruppen != null) {
      for (final g in gruppen.values) {
        g.ableiten();
      }
      _KcalGruppe? ausgewaehlt;
      for (final g in gruppen.values) {
        if (g.gesamt == null) continue;
        final bisher = ausgewaehlt;
        if (bisher == null ||
            (g.vollstaendig && !bisher.vollstaendig) ||
            (g.vollstaendig == bisher.vollstaendig &&
                g.gesamt! > bisher.gesamt!)) {
          ausgewaehlt = g;
        }
      }
      if (ausgewaehlt != null) {
        t.kcalGesamt = ausgewaehlt.gesamt;
        t.kcalAktiv = ausgewaehlt.aktiv;
        t.kcalRuhe = ausgewaehlt.ruhe;
        t.kcalQuelleName = ausgewaehlt.quelle;
        final stand = ausgewaehlt.stand;
        t.kcalStand = stand != null && stand.isAfter(referenzzeit)
            ? referenzzeit
            : stand;
      }
    }
    final anzahl = ruhepulsAnzahl[t.tagYmd] ?? 0;
    if (anzahl > 0) {
      t.hfRuhe = (ruhepulsSumme[t.tagYmd]! / anzahl).round();
    }
    final anzahlSpo2 = spo2Anzahl[t.tagYmd] ?? 0;
    if (anzahlSpo2 > 0) {
      t.spo2 = spo2Summe[t.tagYmd]! / anzahlSpo2;
    }
    final anzahlAtem = atemAnzahl[t.tagYmd] ?? 0;
    if (anzahlAtem > 0) {
      t.atem = atemSumme[t.tagYmd]! / anzahlAtem;
    }
    final anzahlHrv = hrvAnzahl[t.tagYmd] ?? 0;
    if (anzahlHrv > 0) {
      t.hrv = hrvSumme[t.tagYmd]! / anzahlHrv;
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

/// Eine Aktivität (Workout) aus Health Connect, bereits auf die
/// App-Typen gemappt. Herzfrequenz liefert der Workout-Datensatz des
/// Plugins nicht — die Felder bleiben dann null.
class HealthAktivitaet {
  final DateTime start;
  final DateTime ende;
  final String typ;
  final double? distanzM;
  final int? kcal;
  final int? hfAvg;
  final int? hfMax;

  const HealthAktivitaet({
    required this.start,
    required this.ende,
    required this.typ,
    this.distanzM,
    this.kcal,
    this.hfAvg,
    this.hfMax,
  });

  int get dauerS => ende.difference(start).inSeconds;
}

/// Mappt den Workout-Typ-Namen des health-Plugins (Enum-Name, z. B.
/// 'running') auf die in CardioActivities verwendeten typ-Strings.
String healthAktivitaetsTyp(String pluginName) {
  final name = pluginName.toLowerCase();
  if (name.contains('swim')) return 'schwimmen';
  if (name.contains('cycling') || name.contains('biking')) return 'radfahren';
  if (name.contains('running') || name.contains('jogging')) return 'laufen';
  if (name.contains('walking') || name.contains('walk')) return 'gehen';
  return 'sonstiges';
}
