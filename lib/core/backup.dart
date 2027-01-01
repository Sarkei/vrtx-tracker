/// Reine Logik für das lokale JSON-Backup (C3) und den GPX-Export.
///
/// Das Backup nutzt bewusst exakt das `daten`-Format des Server-Pulls
/// (`server/src/pull-export.ts`): dieselben Gruppen-Schlüssel und
/// dieselben snake_case-Feldnamen wie die Pull-Antwort. Dadurch kann der
/// Import die Einspiel-Logik des Pulls (`pullDatenEinspielen` in
/// `lib/state/pull_sync.dart`) 1:1 wiederverwenden — inklusive der
/// F7-Konfliktregel aus `lib/core/sync_pull.dart`: Ein älteres Backup
/// überschreibt neuere lokale Daten nicht, und lokale Löschungen
/// (Tombstones) bleiben bestehen.
///
/// Ummantelt wird die Datenmenge von einer eigenen Format-Kennung
/// (`format: "vrtx-backup"`, `version: 1`), damit fremde oder kaputte
/// JSON-Inhalte vor jedem Schreiben erkannt und abgelehnt werden. Der
/// Server-Konto-Export (`format: "vrtx-konto-export"`, Version 1) trägt
/// dieselbe `daten`-Struktur und wird beim Import ebenfalls akzeptiert.
///
/// Seit Format-Version 2 (Paket 2.3) enthält das lokale Backup zusätzlich
/// Trainingspläne (WorkoutPlans/PlanDays/PlanExercises), die
/// Übungsbibliothek (Exercises) und die App-Einstellungen
/// (Einstellungen-Tabelle, ohne sensible Schlüssel). Diese drei Gruppen
/// spielt ein eigener Import-Pfad in `lib/state/backup_sync.dart` additiv
/// ein; der Server-Pull kennt sie nicht. Der Import akzeptiert Version 1
/// UND 2 — bestehende v1-Backups und der Server-Konto-Export (v1) bleiben
/// einspielbar. Garmin-Aktivitäten sind nicht enthalten (keine lokale
/// Tabelle). Zugangsdaten oder Tokens werden nie exportiert: Die
/// Einstellungen-Tabelle wird beim Export und Import um Schlüssel mit
/// Token-/Passwort-/Secret-Bezug bereinigt (siehe
/// [einstellungIstSensibel]).
///
/// Bewusst ohne DB- und Flutter-Abhängigkeiten (außer den reinen
/// Route-Modellen für die Polyline-Dekodierung), damit das Modul wie die
/// übrigen Core-Module direkt unit-testbar ist.
library;

import 'dart:convert';

import 'route_models.dart';

/// Format-Kennung des lokalen Backups.
const String backupFormat = 'vrtx-backup';

/// Format-Kennung des Server-Konto-Exports; die `daten`-Struktur ist
/// identisch zum Backup, deshalb akzeptiert der Import auch dieses Format.
const String kontoExportFormat = 'vrtx-konto-export';

/// Aktuelle Backup-Version, die neue Exporte schreiben (v2 ergänzt
/// Trainingspläne, Übungsbibliothek und Einstellungen).
const int backupVersion = 2;

/// Älteste Backup-Version, die der Import noch akzeptiert.
const int backupMinVersion = 1;

/// Ob ein Einstellungen-Schlüssel sensibel ist (Zugangsdaten, Tokens,
/// Secrets) und deshalb weder exportiert noch importiert wird.
bool einstellungIstSensibel(String schluessel) {
  final klein = schluessel.toLowerCase();
  return klein.contains('token') ||
      klein.contains('passwort') ||
      klein.contains('password') ||
      klein.contains('secret') ||
      klein.contains('jwt') ||
      klein.contains('credential') ||
      klein.contains('api_key') ||
      klein.contains('apikey');
}

/// Fehler bei ungültigem Backup-Inhalt. Die [meldung] ist für die Anzeige
/// an den Nutzer formuliert; beim Auftreten wurde nichts geschrieben.
class BackupFormatException implements Exception {
  final String meldung;

  const BackupFormatException(this.meldung);

  @override
  String toString() => meldung;
}

/// Geprüfter Backup-Inhalt: die `daten`-Menge im Pull-Format plus die
/// Kopfdaten der Datei.
class BackupInhalt {
  final String format;
  final int version;
  final DateTime? exportiertAm;

  /// Gruppen im Pull-Format (Schlüssel wie `sessions`, `cardio`, …),
  /// Werte sind Zeilenlisten.
  final Map<String, dynamic> daten;

  const BackupInhalt({
    required this.format,
    required this.version,
    required this.exportiertAm,
    required this.daten,
  });
}

/// Erzeugt den Backup-JSON-Text aus einer `daten`-Menge im Pull-Format.
///
/// Die Zeilen der Gruppen müssen bereits die Feldnamen des Pull-Formats
/// tragen; die Umwandlung aus den lokalen Drift-Tabellen erledigt
/// `backupExportieren` in `lib/state/backup_sync.dart`.
String backupJsonErstellen({
  required Map<String, dynamic> daten,
  required DateTime exportiertAm,
}) {
  return jsonEncode({
    'format': backupFormat,
    'version': backupVersion,
    'exportiertAm': exportiertAm.toUtc().toIso8601String(),
    'daten': daten,
  });
}

/// Parst und validiert einen Backup-JSON-Text. Wirft eine
/// [BackupFormatException] mit klarer Meldung, wenn der Inhalt kein
/// gültiges VRTX-Backup (oder Server-Konto-Export) der unterstützten
/// Version ist — in dem Fall darf nichts eingespielt werden.
BackupInhalt backupParsen(String text) {
  final roh = text.trim();
  if (roh.isEmpty) {
    throw const BackupFormatException(
      'Der Inhalt ist leer. Kopiere zuerst den vollständigen Inhalt einer Backup-Datei.',
    );
  }
  final Object? decoded;
  try {
    decoded = jsonDecode(roh);
  } on FormatException {
    throw const BackupFormatException(
      'Der Inhalt ist kein gültiges JSON und kein VRTX-Backup.',
    );
  }
  if (decoded is! Map<String, dynamic>) {
    throw const BackupFormatException(
      'Der Inhalt ist kein VRTX-Backup (JSON-Objekt erwartet).',
    );
  }
  final format = decoded['format'];
  if (format != backupFormat && format != kontoExportFormat) {
    throw const BackupFormatException(
      'Unbekanntes Format: Es wird ein VRTX-Backup („vrtx-backup") erwartet.',
    );
  }
  final version = decoded['version'];
  if (version is! num ||
      version.toInt() < backupMinVersion ||
      version.toInt() > backupVersion) {
    throw BackupFormatException(
      'Nicht unterstützte Backup-Version (${version ?? 'fehlt'}). '
      'Diese App versteht die Versionen $backupMinVersion bis $backupVersion.',
    );
  }
  final daten = decoded['daten'];
  if (daten is! Map<String, dynamic>) {
    throw const BackupFormatException(
      'Das Backup enthält keine Daten (Feld „daten" fehlt oder ist kein Objekt).',
    );
  }
  for (final eintrag in daten.entries) {
    if (eintrag.value is! List) {
      throw BackupFormatException(
        'Das Backup ist beschädigt: Die Gruppe „${eintrag.key}" ist keine Liste.',
      );
    }
  }
  final exportiertAmRoh = decoded['exportiertAm'];
  return BackupInhalt(
    format: format as String,
    version: (version as num).toInt(),
    exportiertAm: exportiertAmRoh is String
        ? DateTime.tryParse(exportiertAmRoh)
        : null,
    daten: daten,
  );
}

/// Gesamtzahl der Datensätze einer `daten`-Menge (Summe aller
/// Gruppenlisten, inklusive Kindzeilen-freier Gruppen und Tombstones).
/// Kindzeilen (z. B. `saetze` an Sessions) werden nicht doppelt gezählt.
int backupDatensatzAnzahl(Map<String, dynamic> daten) {
  var summe = 0;
  for (final wert in daten.values) {
    if (wert is List) summe += wert.length;
  }
  return summe;
}

/* ------------------------------------------------------------------ GPX */

/// Ein Punkt für den GPX-Export. Höhe und Zeit sind optional und werden
/// nur geschrieben, wenn sie vorliegen.
class GpxPunkt {
  final double lat;
  final double lng;
  final double? hoeheM;
  final DateTime? zeit;

  const GpxPunkt(this.lat, this.lng, {this.hoeheM, this.zeit});
}

/// XML-Escaping für Elementtext und Attributwerte.
String xmlEscapen(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');

String _zahl(double wert, int nachkomma) => wert.toStringAsFixed(nachkomma);

/// Erzeugt einen GPX-1.1-Text (ein Track, ein Segment) aus Punkten.
///
/// Koordinaten werden mit 6 Nachkommastellen geschrieben (≈ 0,1 m),
/// Höhen mit einer. [GpxPunkt.hoeheM] und [GpxPunkt.zeit] erscheinen als
/// `ele`/`time` am Punkt, wenn vorhanden; Zeiten werden in UTC
/// ausgegeben. Wirft ein [ArgumentError], wenn keine Punkte vorliegen.
String gpxAusPunkten({
  required String name,
  required List<GpxPunkt> punkte,
}) {
  if (punkte.isEmpty) {
    throw ArgumentError.value(
      punkte,
      'punkte',
      'Für einen GPX-Export wird mindestens ein Punkt benötigt.',
    );
  }
  final zeilen = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln(
      '<gpx version="1.1" creator="VRTX Tracker" '
      'xmlns="http://www.topografix.com/GPX/1/1">',
    )
    ..writeln('  <trk>')
    ..writeln('    <name>${xmlEscapen(name)}</name>')
    ..writeln('    <trkseg>');
  for (final punkt in punkte) {
    final lat = _zahl(punkt.lat, 6);
    final lon = _zahl(punkt.lng, 6);
    final hatKind = punkt.hoeheM != null || punkt.zeit != null;
    if (!hatKind) {
      zeilen.writeln('      <trkpt lat="$lat" lon="$lon"/>');
      continue;
    }
    zeilen.writeln('      <trkpt lat="$lat" lon="$lon">');
    if (punkt.hoeheM != null) {
      zeilen.writeln('        <ele>${_zahl(punkt.hoeheM!, 1)}</ele>');
    }
    if (punkt.zeit != null) {
      zeilen.writeln(
        '        <time>${punkt.zeit!.toUtc().toIso8601String()}</time>',
      );
    }
    zeilen.writeln('      </trkpt>');
  }
  zeilen
    ..writeln('    </trkseg>')
    ..writeln('  </trk>')
    ..write('</gpx>');
  return zeilen.toString();
}

/// Liest Punkte aus einem Cardio-Track (`trackJson` einer Aktivität bzw.
/// `track` einer Pull-Zeile). Akzeptiert den JSON-Text oder die bereits
/// dekodierte Liste. Einträge sind entweder Listen `[lat, lng]` bzw.
/// `[lat, lng, hoeheM]` (so schreibt es der Tracking-Screen; Höhe 0 gilt
/// als „unbekannt", weil der Screen 0 als Platzhalter speichert) oder
/// Objekte mit `lat`/`lon`. Unbrauchbare Einträge werden übersprungen.
List<GpxPunkt> punkteAusTrack(Object? roh) {
  final wert = _jsonWert(roh);
  if (wert is! List) return const [];
  final punkte = <GpxPunkt>[];
  for (final eintrag in wert) {
    final punkt = _punktAusEintrag(eintrag);
    if (punkt != null) punkte.add(punkt);
  }
  return punkte;
}

/// Liest Punkte aus dem Shape-Feld einer Cardio-Route. Das Shape liegt
/// lokal als JSON-Text bzw. Objekt mit `shape` (Liste von `{lat, lon}`)
/// und/oder `encodedShape` (Polyline6) vor; serverseitig kann es auch
/// direkt der Polyline6-Text sein. Reihenfolge: dekodierte Punktliste
/// zuerst, sonst Polyline dekodieren.
List<GpxPunkt> punkteAusShape(Object? roh) {
  final wert = _jsonWert(roh);
  if (wert is String) {
    // Direkt der Polyline6-Text (Server-Spalte `shape`).
    if (wert.trim().isEmpty) return const [];
    try {
      return [
        for (final p in decodeValhallaShape(wert)) GpxPunkt(p.latitude, p.longitude),
      ];
    } on FormatException {
      return const [];
    }
  }
  if (wert is Map) {
    final punkte = punkteAusTrack(wert['shape']);
    if (punkte.isNotEmpty) return punkte;
    final encoded = wert['encodedShape'];
    if (encoded is String && encoded.isNotEmpty) {
      try {
        return [
          for (final p in decodeValhallaShape(encoded))
            GpxPunkt(p.latitude, p.longitude),
        ];
      } on FormatException {
        return const [];
      }
    }
  }
  return const [];
}

/// JSON-Text defensiv dekodieren; bereits dekodierte Werte bleiben,
/// nicht dekodierbarer Text wird als Wert zurückgegeben.
Object? _jsonWert(Object? roh) {
  if (roh is String) {
    final text = roh.trim();
    if (text.isEmpty) return null;
    try {
      return jsonDecode(text);
    } on FormatException {
      return roh;
    }
  }
  return roh;
}

GpxPunkt? _punktAusEintrag(Object? eintrag) {
  if (eintrag is List) {
    if (eintrag.length < 2) return null;
    final lat = _alsDouble(eintrag[0]);
    final lng = _alsDouble(eintrag[1]);
    if (lat == null || lng == null) return null;
    final hoehe = eintrag.length >= 3 ? _alsDouble(eintrag[2]) : null;
    return GpxPunkt(lat, lng, hoeheM: hoehe == 0 ? null : hoehe);
  }
  if (eintrag is Map) {
    final lat = _alsDouble(eintrag['lat'] ?? eintrag['latitude']);
    final lng = _alsDouble(eintrag['lon'] ?? eintrag['longitude']);
    if (lat == null || lng == null) return null;
    return GpxPunkt(lat, lng);
  }
  return null;
}

double? _alsDouble(Object? wert) =>
    wert is num ? wert.toDouble() : null;
