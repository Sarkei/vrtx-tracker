import 'package:clock/clock.dart';
import 'package:home_widget/home_widget.dart';

import '../core/calc.dart';

/// Aktualisiert die drei Android-Home-Screen-Widgets. Messwerte werden nur
/// zusammen mit Quelle und Datenstand abgelegt. Null entfernt den alten Wert.
class WidgetDienst {
  static const _appId = 'com.sarkei.vrtx_tracker';

  static Future<void> initialisieren() async {
    try {
      await HomeWidget.setAppGroupId(_appId);
    } catch (_) {
      // Plattform ohne Widget-Unterstützung, zum Beispiel Windows.
    }
  }

  static Future<void> tagesformAktualisieren({
    int? schritte,
    int? kcalGesamt,
    int? kcalAktiv,
    int? schlafScore,
    int? bodyBattery,
    int? stressAvg,
    double? form,
    DateTime? datenStand,
    String? quelle,
  }) async {
    final wert =
        form ??
        tagesform(
          schlafScore: schlafScore,
          bodyBattery: bodyBattery,
          stressAvg: stressAvg,
          schritte: schritte,
        );
    await _speichern('schritte', schritte);
    await _speichern('kcal_gesamt', kcalGesamt);
    await _speichern('kcal_aktiv', kcalAktiv);
    await _speichern('schlaf_score', schlafScore);
    await _speichern('body_battery', bodyBattery);
    await _speichern('tagesform', wert?.round());
    await _speichern(
      'heute_daten_stand_ms',
      datenStand?.millisecondsSinceEpoch,
    );
    await _speichern('heute_quelle', datenStand == null ? null : quelle);
    await _aktualisieren('TodayWidgetProvider');
  }

  static Future<void> trainingAktualisieren({
    required String titel,
    required String details,
    DateTime? datenStand,
    String quelle = 'Lokaler Trainingsplan',
  }) async {
    await _speichern('training_titel', titel);
    await _speichern('training_details', details);
    await _speichern(
      'training_daten_stand_ms',
      datenStand?.millisecondsSinceEpoch,
    );
    await _speichern('training_quelle', datenStand == null ? null : quelle);
    await _aktualisieren('WorkoutWidgetProvider');
  }

  static Future<void> kalorienAktualisieren({
    required double gegessen,
    required double ziel,
    required double? garminGesamt,
    DateTime? garminDatenStand,
    DateTime? berechnetAm,
    String quelle = 'Lokale Einträge und Profil',
  }) async {
    await _speichern('kcal_gegessen', gegessen.round());
    await _speichern('kcal_ziel', ziel.round());
    await _speichern('kcal_gesamt', garminGesamt?.round());
    await _speichern(
      'kalorien_berechnet_ms',
      (berechnetAm ?? clock.now()).millisecondsSinceEpoch,
    );
    await _speichern('kalorien_quelle', quelle);
    await _speichern(
      'garmin_daten_stand_ms',
      garminDatenStand?.millisecondsSinceEpoch,
    );
    await _speichern(
      'garmin_quelle',
      garminDatenStand == null ? null : 'Garmin Connect',
    );
    await _aktualisieren('CaloriesWidgetProvider');
  }

  static Future<void> _speichern(String schluessel, Object? wert) async {
    try {
      await HomeWidget.saveWidgetData(schluessel, wert);
    } catch (_) {
      // Plattform ohne Widgets.
    }
  }

  static Future<void> _aktualisieren(String provider) async {
    try {
      await HomeWidget.updateWidget(androidName: provider);
    } catch (_) {
      // Plattform ohne Widgets.
    }
  }
}
