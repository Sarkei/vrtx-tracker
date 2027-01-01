import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/health_connect.dart';
import '../data/db.dart';
import '../data/health_connect.dart';
import 'app_state.dart';

/// Quelle für Health-Connect-Daten. Tests überschreiben diesen Provider
/// mit einem Fake; die App nutzt die Plugin-Implementierung.
final healthConnectQuelleProvider = Provider<HealthConnectQuelle>(
  (ref) => PluginHealthConnectQuelle(),
);

/// Anzeige-Status für die Einstellungen.
enum HealthConnectStatus {
  nichtVerfuegbar,
  updateNoetig,
  berechtigungFehlt,
  aktiv,
}

final healthConnectStatusProvider = FutureProvider<HealthConnectStatus>((
  ref,
) async {
  final quelle = ref.watch(healthConnectQuelleProvider);
  if (!await quelle.verfuegbar()) {
    final zustand = await quelle.sdkZustand();
    return zustand == HealthConnectSdkZustand.updateNoetig
        ? HealthConnectStatus.updateNoetig
        : HealthConnectStatus.nichtVerfuegbar;
  }
  if (!await quelle.berechtigungVorhanden()) {
    return HealthConnectStatus.berechtigungFehlt;
  }
  return HealthConnectStatus.aktiv;
});

/// Ergebnis eines Health-Connect-Sync-Laufs.
class HealthConnectSyncErgebnis {
  /// Tage, bei denen mindestens ein Feld gefüllt wurde.
  final int tageAktualisiert;

  /// Tage mit neu übernommenem Gewicht (KoerperLogs).
  final int gewichtTage;

  /// Grund, wenn nichts gelesen wurde (z. B. keine Berechtigung).
  final String? grund;

  const HealthConnectSyncErgebnis({
    this.tageAktualisiert = 0,
    this.gewichtTage = 0,
    this.grund,
  });

  bool get aktiv => grund == null;
}

/// Liest Health Connect für die letzten [tage] Tage und füllt Lücken in
/// den lokalen Gesundheitsdaten. Garmin bleibt führend: Es werden nur
/// Felder geschrieben, die für den Tag noch NULL sind (Merge-Regel in
/// `lib/core/health_connect.dart`). Die Provenienz wird je Tag in
/// `HealthDays.syncStatusJson` unter dem Schlüssel `healthConnect`
/// vermerkt (gefüllte Felder + Zeitstempel). Gewicht geht — wie bei der
/// manuellen Erfassung — in die KoerperLogs, ebenfalls nur, wenn für den
/// Tag noch kein Gewicht vorliegt.
///
/// Ohne verfügbare Health Connect oder ohne Berechtigung ist der Lauf
/// ein stiller No-op (Ergebnis mit [grund]), nie ein Fehler.
Future<HealthConnectSyncErgebnis> healthConnectSynchronisieren(
  WidgetRef ref, {
  int tage = 14,
}) async {
  final quelle = ref.read(healthConnectQuelleProvider);
  if (!await quelle.verfuegbar()) {
    return const HealthConnectSyncErgebnis(grund: 'nicht-verfuegbar');
  }
  if (!await quelle.berechtigungVorhanden()) {
    return const HealthConnectSyncErgebnis(grund: 'keine-berechtigung');
  }
  final db = ref.read(dbProvider);
  final jetzt = clock.now();
  final von = DateTime(jetzt.year, jetzt.month, jetzt.day)
      .subtract(Duration(days: tage - 1));
  final roh = await quelle.werteLesen(
    von,
    jetzt.add(const Duration(minutes: 1)),
  );
  final tagWerte = healthTageAggregieren(roh);
  var tageAktualisiert = 0;
  var gewichtTage = 0;
  for (final werte in tagWerte) {
    final gefuellt = await _tagFuellen(db, werte, jetzt);
    if (gefuellt) tageAktualisiert += 1;
    if (werte.gewichtKg != null &&
        await _gewichtFuellen(db, werte, jetzt)) {
      gewichtTage += 1;
    }
  }
  if (tageAktualisiert > 0 || gewichtTage > 0) {
    ref.invalidate(gesundheitReiheProvider);
    ref.invalidate(gesundheitHeuteProvider);
    ref.invalidate(koerperProvider);
  }
  return HealthConnectSyncErgebnis(
    tageAktualisiert: tageAktualisiert,
    gewichtTage: gewichtTage,
  );
}

Map<String, Object?> _werteMap(HealthTagWerte w) => {
  'schritte': w.schritte,
  'schlafDauerS': w.schlafDauerS,
  'tiefS': w.tiefS,
  'leichtS': w.leichtS,
  'remS': w.remS,
  'wachS': w.wachS,
  'hfRuhe': w.hfRuhe,
  'hfMin': w.hfMin,
  'hfMax': w.hfMax,
};

Future<bool> _tagFuellen(AppDb db, HealthTagWerte werte, DateTime jetzt) async {
  final bestand =
      await (db.select(db.healthDays)
            ..where((t) => t.tagYmd.equals(werte.tagYmd)))
          .getSingleOrNull();
  final bestandsMap = <String, Object?>{
    'schritte': bestand?.schritte,
    'schlafDauerS': bestand?.schlafDauerS,
    'tiefS': bestand?.tiefS,
    'leichtS': bestand?.leichtS,
    'remS': bestand?.remS,
    'wachS': bestand?.wachS,
    'hfRuhe': bestand?.hfRuhe,
    'hfMin': bestand?.hfMin,
    'hfMax': bestand?.hfMax,
  };
  final werteMap = _werteMap(werte);
  final felder = healthFuellFelder(
    bestand: bestandsMap,
    healthWerte: werteMap,
  );
  if (felder.isEmpty) return false;

  // Provenienz im syncStatusJson fortschreiben (bestehende Einträge,
  // z. B. von anderen Quellen, bleiben erhalten).
  var status = <String, dynamic>{};
  final altStatus = bestand?.syncStatusJson;
  if (altStatus != null && altStatus.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(altStatus);
      if (decoded is Map<String, dynamic>) status = decoded;
    } catch (_) {
      status = <String, dynamic>{};
    }
  }
  status['healthConnect'] = {
    'stand': jetzt.toUtc().toIso8601String(),
    'felder': felder,
  };

  Value<int?> fuell(String feld) =>
      Value(felder.contains(feld) ? werteMap[feld] as int? : null);
  await db.gesundheitTagSpeichern(
    HealthDaysCompanion.insert(
      tagYmd: werte.tagYmd,
      schritte: fuell('schritte'),
      schlafDauerS: fuell('schlafDauerS'),
      tiefS: fuell('tiefS'),
      leichtS: fuell('leichtS'),
      remS: fuell('remS'),
      wachS: fuell('wachS'),
      hfRuhe: fuell('hfRuhe'),
      hfMin: fuell('hfMin'),
      hfMax: fuell('hfMax'),
      syncStatusJson: Value(jsonEncode(status)),
      aktualisiert: jetzt,
    ),
  );
  return true;
}

/// Gewicht in die KoerperLogs übernehmen — nur, wenn der Tag noch kein
/// Gewicht hat (Garmin/manuell bleiben führend). Vorhandenes Wasser
/// bleibt erhalten.
Future<bool> _gewichtFuellen(
  AppDb db,
  HealthTagWerte werte,
  DateTime jetzt,
) async {
  final bestand =
      await (db.select(db.koerperLogs)
            ..where((t) => t.tagYmd.equals(werte.tagYmd)))
          .getSingleOrNull();
  if (bestand != null && bestand.gewichtKg != null) return false;
  await db.koerperSpeichern(
    KoerperLogsCompanion.insert(
      tagYmd: werte.tagYmd,
      gewichtKg: Value(werte.gewichtKg),
      wasserMl: Value(bestand?.wasserMl),
      updatedAt: jetzt,
    ),
  );
  return true;
}
