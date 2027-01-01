import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Teilt einen Textinhalt als Datei über das System-Teilen-Menü
/// (Paket 2.3, share_plus). Der Inhalt wird dazu in eine temporäre Datei
/// geschrieben und als [XFile] übergeben, damit der Empfänger ihn direkt
/// als Datei speichern kann (Backup-JSON, Konto-Export, GPX).
///
/// Rückgabe true, wenn das Teilen-Menü erfolgreich geöffnet wurde
/// (Ergebnis „success" oder „dismissed" — in beiden Fällen hat der
/// Nutzer die Datei gesehen). Bei Fehlern oder nicht verfügbarer
/// Teilen-Funktion (z. B. Desktop ohne Implementierung, Tests) false —
/// die Aufrufer fallen dann auf die Zwischenablage zurück.
Future<bool> dateiTeilen({
  required String inhalt,
  required String dateiname,
  required String mimeTyp,
  String? betreff,
}) async {
  try {
    final verzeichnis = await getTemporaryDirectory();
    final datei = File(p.join(verzeichnis.path, dateiname));
    await datei.writeAsString(inhalt, encoding: utf8);
    final ergebnis = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(datei.path, name: dateiname, mimeType: mimeTyp)],
        subject: betreff,
      ),
    );
    return ergebnis.status != ShareResultStatus.unavailable;
  } catch (_) {
    return false;
  }
}

/// Dateiname für ein lokales Backup, z. B. `vrtx-backup-2027-01-01.json`.
String backupDateiname(DateTime zeit) {
  String zwei(int wert) => wert.toString().padLeft(2, '0');
  return 'vrtx-backup-${zeit.year}-${zwei(zeit.month)}-${zwei(zeit.day)}.json';
}

/// Dateiname für einen GPX-Export aus einem Anzeigenamen: Zeichen, die in
/// Dateinamen problematisch sind, werden durch Unterstriche ersetzt.
String gpxDateiname(String name) {
  final bereinigt = name
      .replaceAll(RegExp(r'[^A-Za-z0-9ÄÖÜäöüß._-]+'), '_')
      .replaceAll(RegExp(r'_+'), '_')
      .trim();
  final basis = bereinigt.isEmpty ? 'route' : bereinigt;
  return basis.toLowerCase().endsWith('.gpx') ? basis : '$basis.gpx';
}
