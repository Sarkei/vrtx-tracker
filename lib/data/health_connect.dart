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

/// Ergebnis eines Lesevorgangs: Werte plus optionaler, anzeigbarer
/// Fehlertext. Damit unterscheidet der Sync „keine Daten" ([fehler]
/// null, leere Liste) von „Lesefehler" ([fehler] gesetzt).
class HealthConnectLeseergebnis<T> {
  final List<T> werte;
  final String? fehler;
  const HealthConnectLeseergebnis({this.werte = const [], this.fehler});
  bool get hatFehler => fehler != null;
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
  Future<HealthConnectLeseergebnis<HealthRohWert>> werteLesen(
    DateTime von,
    DateTime bis,
  );

  /// Aktivitäten im Zeitraum [von]–[bis].
  Future<HealthConnectLeseergebnis<HealthAktivitaet>> aktivitaetenLesen(
    DateTime von,
    DateTime bis,
  );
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
  HealthDataType.DISTANCE_WALKING_RUNNING,
  HealthDataType.DISTANCE_CYCLING,
  HealthDataType.TOTAL_CALORIES_BURNED,
  HealthDataType.ACTIVE_ENERGY_BURNED,
  HealthDataType.BASAL_ENERGY_BURNED,
  HealthDataType.FLIGHTS_CLIMBED,
  HealthDataType.BLOOD_OXYGEN,
  HealthDataType.RESPIRATORY_RATE,
  HealthDataType.HEART_RATE_VARIABILITY_RMSSD,
  HealthDataType.VO2_MAX,
  HealthDataType.BODY_FAT_PERCENTAGE,
];

const List<HealthDataType> healthConnectAktivitaetsTypen = [
  HealthDataType.WORKOUT,
];

/// Kernmenge: entscheidet, ob die Berechtigung als vorhanden gilt —
/// ein geräteseitig fehlender exotischer Typ darf den Sync nicht
/// blockieren. Angefragt/gelesen wird die volle Liste.
const List<HealthDataType> healthConnectKernTypen = [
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

List<HealthDataType> get healthConnectAlleTypen => [
  ...healthConnectTypen,
  ...healthConnectAktivitaetsTypen,
];

/// Lese-Zugriff für jeden gelesenen Typ.
List<HealthDataAccess> _leseZugriffe(int anzahl) => [
  for (var i = 0; i < anzahl; i++) HealthDataAccess.READ,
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
  HealthDataType.DISTANCE_WALKING_RUNNING => HealthWertArt.distanz,
  HealthDataType.DISTANCE_CYCLING => HealthWertArt.distanz,
  HealthDataType.TOTAL_CALORIES_BURNED => HealthWertArt.kcalGesamt,
  HealthDataType.ACTIVE_ENERGY_BURNED => HealthWertArt.kcalAktiv,
  HealthDataType.BASAL_ENERGY_BURNED => HealthWertArt.kcalRuhe,
  HealthDataType.FLIGHTS_CLIMBED => HealthWertArt.etagen,
  HealthDataType.BLOOD_OXYGEN => HealthWertArt.spo2,
  HealthDataType.RESPIRATORY_RATE => HealthWertArt.atem,
  HealthDataType.HEART_RATE_VARIABILITY_RMSSD => HealthWertArt.hrv,
  HealthDataType.VO2_MAX => HealthWertArt.vo2max,
  HealthDataType.BODY_FAT_PERCENTAGE => HealthWertArt.koerperFett,
  // WORKOUT läuft über aktivitaetenLesen.
  HealthDataType.WORKOUT => null,
  _ => null,
};

/// Liest die Typen einzeln und überspringt Typen, deren Lesen wirft
/// (z. B. im Berechtigungs-Dialog abgewählt oder geräteseitig nicht
/// vorhanden). Erst wenn gar keine Werte gelesen werden konnten und
/// mindestens ein Typ fehlschlug, gilt der Lauf als Fehler — ein
/// einzelner fehlender Typ darf den Sync nicht mehr killen.
Future<HealthConnectLeseergebnis<HealthRohWert>> healthWerteSammeln(
  List<HealthDataType> typen,
  Future<List<HealthRohWert>> Function(HealthDataType typ) lesen,
) async {
  final werte = <HealthRohWert>[];
  var fehlschlaege = 0;
  for (final typ in typen) {
    try {
      werte.addAll(await lesen(typ));
    } catch (_) {
      fehlschlaege++;
    }
  }
  if (werte.isEmpty && fehlschlaege > 0) {
    return const HealthConnectLeseergebnis<HealthRohWert>(
      fehler: 'Health-Connect-Daten konnten nicht gelesen werden.',
    );
  }
  return HealthConnectLeseergebnis<HealthRohWert>(werte: werte);
}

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
        healthConnectKernTypen,
        permissions: _leseZugriffe(healthConnectKernTypen.length),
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
        healthConnectAlleTypen,
        permissions: _leseZugriffe(healthConnectAlleTypen.length),
      );
    } catch (_) {
      return false;
    }
  }

  @override
  Future<HealthConnectLeseergebnis<HealthRohWert>> werteLesen(
    DateTime von,
    DateTime bis,
  ) async {
    if (!await berechtigungVorhanden()) {
      return const HealthConnectLeseergebnis<HealthRohWert>(
        fehler: 'keine-berechtigung',
      );
    }
    return healthWerteSammeln(healthConnectTypen, (typ) async {
      final punkte = await _health.getHealthDataFromTypes(
        types: [typ],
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
            wert: wert is NumericHealthValue ? wert.numericValue.toDouble() : 0,
            von: punkt.dateFrom,
            bis: punkt.dateTo,
            quelle: punkt.sourceName.isNotEmpty
                ? punkt.sourceName
                : (punkt.sourceId.isNotEmpty
                      ? punkt.sourceId
                      : 'unbekannt'),
          ),
        );
      }
      return werte;
    });
  }

  @override
  Future<HealthConnectLeseergebnis<HealthAktivitaet>> aktivitaetenLesen(
    DateTime von,
    DateTime bis,
  ) async {
    try {
      if (!await berechtigungVorhanden()) {
        return const HealthConnectLeseergebnis<HealthAktivitaet>(
          fehler: 'keine-berechtigung',
        );
      }
      final punkte = await _health.getHealthDataFromTypes(
        types: healthConnectAktivitaetsTypen,
        startTime: von,
        endTime: bis,
      );
      final aktivitaeten = <HealthAktivitaet>[];
      for (final punkt in punkte) {
        final wert = punkt.value;
        if (wert is! WorkoutHealthValue) continue;
        aktivitaeten.add(
          HealthAktivitaet(
            start: punkt.dateFrom,
            ende: punkt.dateTo,
            typ: healthAktivitaetsTyp(wert.workoutActivityType.name),
            distanzM: wert.totalDistance?.toDouble(),
            kcal: wert.totalEnergyBurned?.round(),
            // Herzfrequenz liefert der Workout-Datensatz nicht.
            hfAvg: null,
            hfMax: null,
          ),
        );
      }
      return HealthConnectLeseergebnis(werte: aktivitaeten);
    } catch (_) {
      return const HealthConnectLeseergebnis<HealthAktivitaet>(
        fehler: 'Health-Connect-Aktivitäten konnten nicht gelesen werden.',
      );
    }
  }
}
