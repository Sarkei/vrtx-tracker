import 'dart:convert';

/// Vorrang-Matrix für Gesundheits-Tageswerte (Hybrid-Umbau 2.4):
/// Health Connect führt die Basisdaten, Garmin liefert seine
/// Exklusivwerte und füllt bei den HC-geführten Feldern nur Lücken.
/// Diese Datei ist reine Logik (keine DB-/Plugin-Abhängigkeit) und damit
/// direkt unit-testbar. Die DB-Schicht (db.gesundheitTagSpeichern)
/// wendet [gesundheitAufloesen] in ihrer Transaktion an.

/// Quellen-Schlüssel, wie sie in `HealthDays.syncStatusJson` unter
/// `quellen` und als `quelle`-Parameter geführt werden.
const String quelleHealthConnect = 'healthConnect';
const String quelleGarmin = 'garmin';

/// Felder, bei denen Health Connect führt: Ein HC-Wert überschreibt
/// immer; Garmin schreibt nur, wenn noch kein Wert da ist oder der
/// Bestand selbst von Garmin stammt.
const List<String> hcGefuehrteFelder = [
  'schritte', 'distanzM', 'etagen', 'kcalAktiv', 'kcalGesamt',
  'kcalRuhe', 'hfRuhe', 'hfMin', 'hfMax', 'spo2', 'atem', 'hrv',
  'vo2max', 'schlafDauerS', 'tiefS', 'leichtS', 'remS', 'wachS',
];

/// Felder, die ausschließlich Garmin liefern kann (Health Connect
/// schreibt sie nie).
const List<String> garminExklusivFelder = [
  'datenBis', 'stressAvg', 'stressMax', 'bbMax', 'bbMin', 'hrvStatus',
  'fitnessAlter', 'readiness', 'readinessLevel', 'trainingsStatus',
  'fitnessTrend', 'schlafScore', 'schlafQualitaet', 'schlafStress',
  'schlafHf', 'spo2Nacht', 'atemNacht',
];

/// Ergebnis der Auflösung: die zu schreibenden Feldwerte und die
/// fortgeschriebene Provenienz (Feldname → Quelle).
class GesundheitMergeErgebnis {
  final Map<String, Object?> zielWerte;
  final Map<String, String> quellen;
  const GesundheitMergeErgebnis(this.zielWerte, this.quellen);
}

/// Entscheidet feldweise, welche eingehenden Werte in den Bestand
/// übernommen werden.
/// - [bestand]: Feldname → aktueller Wert (null = kein Wert).
/// - [bestandsQuellen]: Feldname → Quelle des Bestandswerts (aus der
///   Provenienz; fehlender Eintrag = unbekannt/Legacy, wird wie
///   'garmin' behandelt).
/// - [quelle]: Quelle der eingehenden Werte (quelleHealthConnect |
///   quelleGarmin).
/// - [eingehend]: Feldname → neuer Wert (null-Werte werden ignoriert).
/// Regeln:
/// - Garmin-exklusives Feld: nur Garmin darf schreiben (neuer Wert
///   gewinnt dann immer).
/// - HC-geführtes Feld: HC gewinnt immer. Garmin schreibt nur, wenn
///   der Bestand leer ist oder selbst von Garmin stammt.
/// - Feld in keiner Liste: neuer Wert gewinnt (Legacy-Verhalten).
/// Die zurückgegebene Provenienz enthält einen Eintrag für jedes Feld
/// mit nicht-null Wert im Ergebnis-Bestand (Zielwert bzw. Bestand).
GesundheitMergeErgebnis gesundheitAufloesen({
  required Map<String, Object?> bestand,
  required Map<String, String> bestandsQuellen,
  required String quelle,
  required Map<String, Object?> eingehend,
}) {
  final ziel = <String, Object?>{};
  final quellen = <String, String>{};
  final felder = <String>{...bestand.keys, ...eingehend.keys};
  for (final feld in felder) {
    final alt = bestand[feld];
    final neu = eingehend[feld];
    final altQuelle = bestandsQuellen[feld];
    var uebernehmen = false;
    if (neu != null) {
      if (garminExklusivFelder.contains(feld)) {
        uebernehmen = quelle == quelleGarmin;
      } else if (hcGefuehrteFelder.contains(feld)) {
        uebernehmen = quelle == quelleHealthConnect ||
            alt == null ||
            altQuelle == null ||
            altQuelle == quelleGarmin;
      } else {
        uebernehmen = true;
      }
    }
    final ergebnisWert = uebernehmen ? neu : alt;
    if (uebernehmen) ziel[feld] = neu;
    if (ergebnisWert != null) {
      quellen[feld] = uebernehmen
          ? quelle
          : (altQuelle ?? quelleGarmin);
    }
  }
  return GesundheitMergeErgebnis(ziel, quellen);
}

/// Liest das `quellen`-Objekt aus einem syncStatusJson. Defektes oder
/// fehlendes JSON ergibt eine leere Map (Legacy-Zeile ohne Provenienz).
Map<String, String> quellenAusJson(String? syncStatusJson) {
  if (syncStatusJson == null || syncStatusJson.trim().isEmpty) {
    return const {};
  }
  try {
    final decoded = jsonDecode(syncStatusJson);
    if (decoded is Map<String, dynamic>) {
      final roh = decoded['quellen'];
      if (roh is Map) {
        return {
          for (final e in roh.entries)
            if (e.value is String) e.key.toString(): e.value as String,
        };
      }
    }
  } catch (_) {
    // Defektes JSON: wie ohne Provenienz behandeln.
  }
  return const {};
}

/// Quelle eines Felds aus der Tages-Provenienz (für die UI-Anzeige);
/// null, wenn kein Wert/keine Provenienz vorliegt.
String? quelleFuerFeld(String? syncStatusJson, String feld) =>
    quellenAusJson(syncStatusJson)[feld];
