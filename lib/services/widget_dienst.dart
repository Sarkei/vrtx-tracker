import 'package:home_widget/home_widget.dart';

import '../core/calc.dart';

/// Aktualisiert die drei Android-Home-Screen-Widgets:
/// Tagesform, Training heute, Kalorien. Die Werte liegen in den
/// SharedPreferences der App und werden vom nativen Provider gelesen.
class WidgetDienst {
  static const _appId = 'com.sarkei.vrtx_tracker';

  static Future<void> initialisieren() async {
    try {
      await HomeWidget.setAppGroupId(_appId);
    } catch (_) {
      /* Plattform ohne Widget-Unterstützung (Windows). */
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
    await _speichern('tagesform', wert.round());
    await _aktualisieren('TodayWidgetProvider');
  }

  static Future<void> trainingAktualisieren({
    required String titel,
    required String details,
  }) async {
    await _speichern('training_titel', titel);
    await _speichern('training_details', details);
    await _aktualisieren('WorkoutWidgetProvider');
  }

  static Future<void> kalorienAktualisieren({
    required double gegessen,
    required double ziel,
    required double? garminGesamt,
  }) async {
    await _speichern('kcal_gegessen', gegessen.round());
    await _speichern('kcal_ziel', ziel.round());
    await _speichern('kcal_gesamt', garminGesamt?.round());
    await _aktualisieren('CaloriesWidgetProvider');
  }

  static Future<void> _speichern(String schluessel, Object? wert) async {
    try {
      await HomeWidget.saveWidgetData(schluessel, wert);
    } catch (_) {
      /* Plattform ohne Widgets. */
    }
  }

  static Future<void> _aktualisieren(String provider) async {
    try {
      await HomeWidget.updateWidget(androidName: provider);
    } catch (_) {
      /* Plattform ohne Widgets. */
    }
  }
}
