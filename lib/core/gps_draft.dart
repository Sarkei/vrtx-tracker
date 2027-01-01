/// Reine (De-)Serialisierung des GPS-Tracking-Drafts (Paket 2.4, F8a).
///
/// Der Draft hält den Stand einer laufenden Aufzeichnung, damit die App
/// nach einem Absturz oder Neustart die Punkte anbieten kann, statt sie
/// zu verlieren. Punkte sind Tripel `[lat, lng, hoeheM]` — exakt das
/// Format, das der Tracking-Screen auch in `CardioActivities.trackJson`
/// schreibt. Bewusst ohne DB-/Flutter-Abhängigkeit (unit-testbar).
library;

import 'dart:convert';

/// Stand einer laufenden GPS-Aufzeichnung.
class GpsDraft {
  final String typ;
  final DateTime startedAt;
  final List<List<double>> punkte;

  /// Indizes in [punkte], an denen ein neues Segment beginnt (nach
  /// Pausen). Enthält bei einer frischen Aufzeichnung nur 0.
  final List<int> segmentStarts;
  final double distanzM;
  final int pausiertSek;
  final String? routeClientId;

  const GpsDraft({
    required this.typ,
    required this.startedAt,
    required this.punkte,
    this.segmentStarts = const [0],
    this.distanzM = 0,
    this.pausiertSek = 0,
    this.routeClientId,
  });

  bool get hatPunkte => punkte.isNotEmpty;
}

/// Serialisiert die Punkte als JSON-Text (Format wie trackJson).
String gpsPunkteJson(List<List<double>> punkte) => jsonEncode(punkte);

/// Liest Punkte aus einem JSON-Text; unbrauchbare Einträge werden
/// übersprungen, kaputter Text ergibt eine leere Liste.
List<List<double>> gpsPunkteParsen(String? json) {
  if (json == null || json.trim().isEmpty) return const [];
  final Object? roh;
  try {
    roh = jsonDecode(json);
  } on FormatException {
    return const [];
  }
  if (roh is! List) return const [];
  final punkte = <List<double>>[];
  for (final eintrag in roh) {
    if (eintrag is List && eintrag.length >= 2) {
      final lat = eintrag[0];
      final lng = eintrag[1];
      final hoehe = eintrag.length >= 3 ? eintrag[2] : null;
      if (lat is num && lng is num) {
        punkte.add([
          lat.toDouble(),
          lng.toDouble(),
          hoehe is num ? hoehe.toDouble() : 0.0,
        ]);
      }
    }
  }
  return punkte;
}

/// Serialisiert die Segment-Start-Indizes als JSON-Text.
String gpsSegmentStartsJson(Iterable<int> starts) =>
    jsonEncode(starts.toList()..sort());

/// Liest Segment-Start-Indizes; kaputter Text ergibt `[0]`.
List<int> gpsSegmentStartsParsen(String? json) {
  if (json == null || json.trim().isEmpty) return const [0];
  try {
    final roh = jsonDecode(json);
    if (roh is List) {
      final starts = <int>{
        0,
        for (final e in roh)
          if (e is num) e.toInt(),
      }.toList()..sort();
      return starts;
    }
  } on FormatException {
    // Fallback unten.
  }
  return const [0];
}
