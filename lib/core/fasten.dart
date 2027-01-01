/// Intervallfasten-Timer (C8): reine Status-Logik.
///
/// Der Timer kennt nur zwei Angaben: den Startzeitpunkt und die
/// Zielstunden. Alles andere (vergangene Zeit, verbleibende Zeit,
/// Fortschritt, Zielzeitpunkt) wird aus Start + Ziel + Jetzt
/// abgeleitet — es gibt keinen mitlaufenden Zähler, der gespeichert
/// werden müsste. Deshalb überlebt der Timer einen App-Neustart:
/// Nach dem Laden wird der Status einfach gegen die aktuelle Zeit
/// neu berechnet (siehe [fastenStatus]).
///
/// Persistenz: [FastenZustand] wird als JSON in den
/// SharedPreferences abgelegt (Schlüssel in state/fasten.dart),
/// analog zur Einkaufsliste (C7). Kein Sync, kein DB-Schema.
library;

import 'dart:convert';

/// Ein vorgegebenes Fastenfenster: [stunden] Fasten, der Rest des
/// Tages ist das Essensfenster ([bezeichnung] wie „16:8“).
class FastenZiel {
  final int stunden;
  final String bezeichnung;

  const FastenZiel(this.stunden, this.bezeichnung);

  Duration get dauer => Duration(hours: stunden);
}

/// Die in der UI angebotenen Fastenfenster.
const fastenZiele = <FastenZiel>[
  FastenZiel(16, '16:8'),
  FastenZiel(18, '18:6'),
  FastenZiel(20, '20:4'),
];

/// Ziel, solange der Nutzer nichts anderes gewählt hat.
const standardFastenZielStunden = 16;

/// Liefert das Ziel zu [stunden]; unbekannte Werte fallen auf das
/// Standardziel zurück, damit ein defekter Bestand nie ein Fenster
/// außerhalb der angebotenen Auswahl erzeugt.
FastenZiel fastenZielFuerStunden(int stunden) => fastenZiele.firstWhere(
  (ziel) => ziel.stunden == stunden,
  orElse: () => fastenZiele.first,
);

/// Persistierter Zustand des Fasten-Timers.
class FastenZustand {
  /// Startzeitpunkt des laufenden Fastens; null, wenn kein Fasten läuft.
  final DateTime? start;

  /// Gewähltes Fastenziel in Stunden (einer der Werte aus [fastenZiele]).
  final int zielStunden;

  const FastenZustand({
    this.start,
    this.zielStunden = standardFastenZielStunden,
  });

  bool get laeuft => start != null;

  Map<String, dynamic> toJson() => {
    'start': start?.toIso8601String(),
    'zielStunden': zielStunden,
  };

  /// Tolerantes Lesen: Ein unlesbarer oder fehlender Start ergibt
  /// „nicht gestartet“, ein unbekanntes Ziel das Standardziel.
  factory FastenZustand.fromJson(Map<String, dynamic> json) {
    final startRoh = json['start'];
    final zielRoh = json['zielStunden'];
    return FastenZustand(
      start: startRoh is String ? DateTime.tryParse(startRoh) : null,
      zielStunden: fastenZielFuerStunden(
        zielRoh is num ? zielRoh.toInt() : standardFastenZielStunden,
      ).stunden,
    );
  }
}

/// Serialisiert den Zustand als JSON (Persistenz in den
/// SharedPreferences, siehe state/fasten.dart).
String fastenZustandZuJson(FastenZustand zustand) =>
    jsonEncode(zustand.toJson());

/// Liest den Zustand aus JSON. Defekte oder leere Inhalte ergeben
/// den Ausgangszustand (nicht gestartet, Standardziel) statt eines
/// Fehlers.
FastenZustand fastenZustandAusJson(String? roh) {
  if (roh == null || roh.trim().isEmpty) return const FastenZustand();
  try {
    final daten = jsonDecode(roh);
    if (daten is! Map<String, dynamic>) return const FastenZustand();
    return FastenZustand.fromJson(daten);
  } catch (_) {
    return const FastenZustand();
  }
}

enum FastenPhase { nichtGestartet, laeuft, abgeschlossen }

/// Aus [FastenZustand] und dem aktuellen Zeitpunkt abgeleiteter
/// Anzeige-Status des Fasten-Timers.
class FastenStatus {
  final FastenPhase phase;

  /// Startzeitpunkt; null bei [FastenPhase.nichtGestartet].
  final DateTime? start;

  /// Zeitpunkt, an dem das Ziel erreicht ist (Start + Zielstunden);
  /// null bei [FastenPhase.nichtGestartet].
  final DateTime? zielZeit;

  /// Seit dem Start vergangene Zeit; bei [FastenPhase.abgeschlossen]
  /// wächst sie über die Zieldauer hinaus weiter, bis gestoppt wird.
  final Duration vergangen;

  /// Bis zum Ziel verbleibende Zeit; 0, sobald das Ziel erreicht ist.
  /// Ohne laufenden Timer die volle Zieldauer.
  final Duration verbleibend;

  /// Fortschritt von 0.0 bis 1.0, am Ziel bei 1.0 gekappt (auch bei
  /// Überschreitung).
  final double fortschritt;

  const FastenStatus({
    required this.phase,
    required this.start,
    required this.zielZeit,
    required this.vergangen,
    required this.verbleibend,
    required this.fortschritt,
  });
}

/// Berechnet den Status aus Startzeitpunkt, Zielstunden und [jetzt].
///
/// Ein Start in der Zukunft (z. B. nach einer Uhrzeit-Korrektur des
/// Geräts) zählt als gerade begonnen: vergangene Zeit 0, Fortschritt 0.
FastenStatus fastenStatus(FastenZustand zustand, DateTime jetzt) {
  final ziel = fastenZielFuerStunden(zustand.zielStunden);
  final start = zustand.start;
  if (start == null) {
    return FastenStatus(
      phase: FastenPhase.nichtGestartet,
      start: null,
      zielZeit: null,
      vergangen: Duration.zero,
      verbleibend: ziel.dauer,
      fortschritt: 0,
    );
  }
  final zielZeit = start.add(ziel.dauer);
  var vergangen = jetzt.difference(start);
  if (vergangen.isNegative) vergangen = Duration.zero;
  final erreicht = !jetzt.isBefore(zielZeit);
  return FastenStatus(
    phase: erreicht ? FastenPhase.abgeschlossen : FastenPhase.laeuft,
    start: start,
    zielZeit: zielZeit,
    vergangen: vergangen,
    // Aus der (ggf. gekappten) vergangenen Zeit abgeleitet, damit
    // vergangen + verbleibend immer die Zieldauer ergibt — auch bei
    // einem Start in der Zukunft.
    verbleibend: erreicht ? Duration.zero : ziel.dauer - vergangen,
    fortschritt: ziel.dauer.inMicroseconds > 0
        ? (vergangen.inMicroseconds / ziel.dauer.inMicroseconds).clamp(
            0.0,
            1.0,
          )
        : 1.0,
  );
}
