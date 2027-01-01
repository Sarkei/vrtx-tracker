import 'dart:io';

import 'package:health/health.dart';

import '../core/health_connect.dart';

/// Abstraktion über der Health-Connect-Quelle (Paket 2.2, C9).
///
/// Die echte Implementierung nutzt das `health`-Plugin; Tests ersetzen die
/// Quelle über `healthConnectQuelleProvider` durch einen Fake, damit
/// Unit-/Widget-Tests ohne Platform-Channel laufen. Alle Methoden sind
/// fehlertolerant: Fehler des Plugins/der Plattform werden als
/// „nicht verfügbar / keine Berechtigung / keine Werte" gemeldet, nie als
/// Ausnahme — ohne Health Connect auf dem Gerät ist der Sync ein stiller
/// No-op.
/// Differenzierter SDK-Zustand, damit die App dem Nutzer zeigen kann,
/// WAS nicht geht (App fehlt / Update nötig) statt nur „nicht verfügbar".
enum HealthConnectSdkZustand {
  verfuegbar,
  appFehlt,
  updateNoetig,
  unbekannt,
}

abstract class HealthConnectQuelle {
  /// Health Connect ist auf diesem Gerät grundsätzlich nutzbar
  /// (Android + SDK verfügbar).
  Future<bool> verfuegbar();

  /// Genauer SDK-Zustand für die Status-Anzeige in den Einstellungen.
  Future<HealthConnectSdkZustand> sdkZustand();

  /// Die Lese-Berechtigungen für die VRTX-Datentypen sind erteilt.
  Future<bool> berechtigungVorhanden();

  /// Fragt die Berechtigungen beim Nutzer an; true, wenn erteilt.
  Future<bool> berechtigungAnfragen();

  /// Rohe Werte im Zeitraum [von]–[bis] (beide Grenzen inklusive gedacht;
  /// die Aggregation ordnet sie den Tagen zu).
  Future<List<HealthRohWert>> werteLesen(DateTime von, DateTime bis);
}

/// Die von VRTX gelesenen Health-Connect-Datentypen (nur Lesen).
const List<HealthDataType> healthConnectTypen = [
  HealthDataType.STEPS,
  HealthDataType.SLEEP_SESSION,
  HealthDataType.SLEEP_DEEP,
  HealthDataType.SLEEP_LIGHT,
  HealthDataType.SLEEP_REM,
  HealthDataType.SLEEP_AWAKE,
  HealthDataType.HEART_RATE,
  HealthDataType.RESTING_HEART_RATE,
  HealthDataType.WEIGHT,
];

/// Lese-Zugriff für jeden gelesenen Typ (gleiche Reihenfolge wie
/// [healthConnectTypen]).
List<HealthDataAccess> get _leseZugriffe => [
  for (var i = 0; i < healthConnectTypen.length; i++) HealthDataAccess.READ,
];

HealthWertArt? _artFuer(HealthDataType typ) => switch (typ) {
  HealthDataType.STEPS => HealthWertArt.schritte,
  HealthDataType.SLEEP_SESSION => HealthWertArt.schlafSitzung,
  HealthDataType.SLEEP_DEEP => HealthWertArt.schlafTief,
  HealthDataType.SLEEP_LIGHT => HealthWertArt.schlafLeicht,
  HealthDataType.SLEEP_REM => HealthWertArt.schlafRem,
  HealthDataType.SLEEP_AWAKE => HealthWertArt.schlafWach,
  HealthDataType.HEART_RATE => HealthWertArt.herzfrequenz,
  HealthDataType.RESTING_HEART_RATE => HealthWertArt.ruhepuls,
  HealthDataType.WEIGHT => HealthWertArt.gewicht,
  _ => null,
};

/// Echte Quelle über das `health`-Plugin (Health Connect auf Android).
class PluginHealthConnectQuelle implements HealthConnectQuelle {
  final Health _health = Health();
  bool _konfiguriert = false;

  Future<void> _vorbereiten() async {
    if (_konfiguriert) return;
    await _health.configure();
    _konfiguriert = true;
  }

  @override
  Future<bool> verfuegbar() async {
    if (!Platform.isAndroid) return false;
    try {
      await _vorbereiten();
      final status = await _health.getHealthConnectSdkStatus();
      return status == HealthConnectSdkStatus.sdkAvailable;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<HealthConnectSdkZustand> sdkZustand() async {
    if (!Platform.isAndroid) {
      return HealthConnectSdkZustand.appFehlt;
    }
    try {
      await _vorbereiten();
      final status = await _health.getHealthConnectSdkStatus();
      return switch (status) {
        HealthConnectSdkStatus.sdkAvailable =>
          HealthConnectSdkZustand.verfuegbar,
        HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired =>
          HealthConnectSdkZustand.updateNoetig,
        HealthConnectSdkStatus.sdkUnavailable =>
          HealthConnectSdkZustand.appFehlt,
        _ => HealthConnectSdkZustand.unbekannt,
      };
    } catch (_) {
      return HealthConnectSdkZustand.unbekannt;
    }
  }

  @override
  Future<bool> berechtigungVorhanden() async {
    try {
      if (!await verfuegbar()) return false;
      final erlaubt = await _health.hasPermissions(
        healthConnectTypen,
        permissions: _leseZugriffe,
      );
      return erlaubt ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> berechtigungAnfragen() async {
    try {
      if (!await verfuegbar()) return false;
      return await _health.requestAuthorization(
        healthConnectTypen,
        permissions: _leseZugriffe,
      );
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<HealthRohWert>> werteLesen(DateTime von, DateTime bis) async {
    try {
      if (!await berechtigungVorhanden()) return const [];
      final punkte = await _health.getHealthDataFromTypes(
        types: healthConnectTypen,
        startTime: von,
        endTime: bis,
      );
      final werte = <HealthRohWert>[];
      for (final punkt in punkte) {
        final art = _artFuer(punkt.type);
        if (art == null) continue;
        final wert = punkt.value;
        werte.add(
          HealthRohWert(
            art: art,
            wert: wert is NumericHealthValue
                ? wert.numericValue.toDouble()
                : 0,
            von: punkt.dateFrom,
            bis: punkt.dateTo,
          ),
        );
      }
      return werte;
    } catch (_) {
      return const [];
    }
  }
}
