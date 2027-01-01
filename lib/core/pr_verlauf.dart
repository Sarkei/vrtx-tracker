import 'calc.dart';

/// Reine Verlaufs-Aggregation für die PR-Historie pro Übung (C6).
/// Bewusst ohne Flutter-/Drift-Abhängigkeit, damit sie in Unit-Tests
/// ohne Emulator geprüft werden kann. Die e1RM-Berechnung selbst liegt
/// unverändert in [e1RM] (Epley, `calc.dart`) — hier wird nur aggregiert.

/// Ein erledigter oder offener Satz, reduziert auf die Felder, die die
/// PR-Aggregation braucht. `startedAt` ist der Beginn der zugehörigen
/// Session (`workout_sessions.started_at`); `session_sets` trägt kein
/// eigenes verlässliches Leistungsdatum.
class PrSatzEintrag {
  final String uebung;
  final DateTime startedAt;
  final bool done;
  final double? gewichtKg;
  final int? wiederholungen;

  const PrSatzEintrag({
    required this.uebung,
    required this.startedAt,
    required this.done,
    required this.gewichtKg,
    required this.wiederholungen,
  });
}

/// Verlauf und Bestleistung einer einzelnen Übung.
class PrHistorie {
  /// Bestes e1RM je lokalem Kalendertag, aufsteigend nach Datum sortiert.
  /// Direkt als Eingabe für `WerteVerlaufDiagramm`/`WerteVerlaufKarte`
  /// verwendbar.
  final List<(DateTime, double)> werte;

  /// Aktuelle Bestleistung: höchstes e1RM aller einbezogenen Sätze.
  /// Null, wenn es keinen gültigen Satz gibt.
  final double? prE1RmKg;

  /// Kalendertag, an dem [prE1RmKg] zuerst erreicht wurde.
  final DateTime? prDatum;

  /// Schwerster einbezogener Satz (höchstes Gewicht) und sein Tag.
  final double? schwerstesGewichtKg;
  final DateTime? schwerstesDatum;

  final int einbezogeneSaetze;
  final int ausgeschlosseneSaetze;

  const PrHistorie({
    required this.werte,
    required this.prE1RmKg,
    required this.prDatum,
    required this.schwerstesGewichtKg,
    required this.schwerstesDatum,
    required this.einbezogeneSaetze,
    required this.ausgeschlosseneSaetze,
  });

  static const leer = PrHistorie(
    werte: [],
    prE1RmKg: null,
    prDatum: null,
    schwerstesGewichtKg: null,
    schwerstesDatum: null,
    einbezogeneSaetze: 0,
    ausgeschlosseneSaetze: 0,
  );

  bool get istLeer => werte.isEmpty;
}

/// Aggregiert die Sätze einer Übung zu Tages-Bestwerten des e1RM.
///
/// Einbezogen werden nur Sätze mit `done == true`, deren e1RM nach
/// [e1RM] gültig ist (Gewicht > 0, 1–20 Wiederholungen). Alle übrigen
/// Sätze dieser Übung zählen als ausgeschlossen; Sätze anderer Übungen
/// werden weder einbezogen noch ausgeschlossen gezählt. Pro lokalem
/// Kalendertag (aus `startedAt` in lokaler Zeit) zählt nur das beste
/// e1RM des Tages.
PrHistorie prVerlaufBerechnen(
  Iterable<PrSatzEintrag> saetze, {
  required String uebung,
}) {
  final proTag = <DateTime, double>{};
  var einbezogen = 0;
  var ausgeschlossen = 0;
  double? schwerstesGewicht;
  DateTime? schwerstesDatum;

  for (final satz in saetze) {
    if (satz.uebung != uebung) continue;
    final wert = satz.done
        ? (satz.gewichtKg == null || satz.wiederholungen == null
              ? null
              : e1RM(
                  wiederholungen: satz.wiederholungen!,
                  gewichtKg: satz.gewichtKg!,
                ))
        : null;
    if (wert == null) {
      ausgeschlossen += 1;
      continue;
    }
    einbezogen += 1;
    final lokal = satz.startedAt.toLocal();
    final tag = DateTime(lokal.year, lokal.month, lokal.day);
    final bisher = proTag[tag];
    if (bisher == null || wert > bisher) proTag[tag] = wert;
    final gewicht = satz.gewichtKg!;
    if (schwerstesGewicht == null || gewicht > schwerstesGewicht) {
      schwerstesGewicht = gewicht;
      schwerstesDatum = tag;
    }
  }

  final werte =
      proTag.entries.map((eintrag) => (eintrag.key, eintrag.value)).toList()
        ..sort((a, b) => a.$1.compareTo(b.$1));

  double? pr;
  DateTime? prDatum;
  for (final (tag, wert) in werte) {
    if (pr == null || wert > pr) {
      pr = wert;
      prDatum = tag;
    }
  }

  return PrHistorie(
    werte: werte,
    prE1RmKg: pr,
    prDatum: prDatum,
    schwerstesGewichtKg: schwerstesGewicht,
    schwerstesDatum: schwerstesDatum,
    einbezogeneSaetze: einbezogen,
    ausgeschlosseneSaetze: ausgeschlossen,
  );
}

/// PR-Historien aller Übungen in [saetze], Schlüssel ist der Übungsname.
/// Übungen ohne einen einzigen gültigen Satz fehlen in der Map.
Map<String, PrHistorie> prHistorienBerechnen(
  Iterable<PrSatzEintrag> saetze,
) {
  final liste = saetze.toList();
  final namen = <String>{for (final satz in liste) satz.uebung};
  final ergebnis = <String, PrHistorie>{};
  for (final name in namen) {
    final historie = prVerlaufBerechnen(liste, uebung: name);
    if (!historie.istLeer) ergebnis[name] = historie;
  }
  return ergebnis;
}
