import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/services/widget_dienst.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('home_widget');
  late List<MethodCall> calls;

  setUp(() {
    calls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return true;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Object? data(String id) => calls
      .where(
        (call) => call.method == 'saveWidgetData' && call.arguments['id'] == id,
      )
      .last
      .arguments['data'];

  test('Widgetdaten enthalten Quelle und Zeitstempel und löschen fehlende Messwerte', () async {
    final stand = DateTime.utc(2026, 12, 31, 10);
    await withClock(Clock.fixed(stand), () async {
      await WidgetDienst.tagesformAktualisieren(
        schritte: 5000,
        schlafScore: 80,
        datenStand: stand.subtract(const Duration(hours: 1)),
        quelle: 'Garmin Connect',
      );
      expect(
        data('heute_daten_stand_ms'),
        stand.subtract(const Duration(hours: 1)).millisecondsSinceEpoch,
      );
      expect(data('heute_quelle'), 'Garmin Connect');
      expect(data('tagesform'), isNotNull);

      await WidgetDienst.tagesformAktualisieren(datenStand: null);
      expect(data('tagesform'), isNull);
      expect(data('schritte'), isNull);
      expect(data('heute_daten_stand_ms'), isNull);
      expect(data('heute_quelle'), isNull);

      await WidgetDienst.trainingAktualisieren(
        titel: 'Kniebeuge',
        details: '3 Sätze',
        datenStand: stand,
      );
      expect(data('training_daten_stand_ms'), stand.millisecondsSinceEpoch);
      expect(data('training_quelle'), 'Lokaler Trainingsplan');

      await WidgetDienst.kalorienAktualisieren(
        gegessen: 100,
        ziel: 2000,
        garminGesamt: 0,
        garminDatenStand: stand.subtract(const Duration(minutes: 30)),
      );
      expect(data('kalorien_berechnet_ms'), stand.millisecondsSinceEpoch);
      expect(
        data('garmin_daten_stand_ms'),
        stand.subtract(const Duration(minutes: 30)).millisecondsSinceEpoch,
      );
      expect(data('kcal_gesamt'), 0);

      await WidgetDienst.kalorienAktualisieren(
        gegessen: 100,
        ziel: 2000,
        garminGesamt: null,
        garminDatenStand: null,
      );
      expect(data('kcal_gesamt'), isNull);
      expect(data('garmin_daten_stand_ms'), isNull);
      expect(data('garmin_quelle'), isNull);
    });
  });

  test(
    'Native Widgets enthalten keine irreführenden Null- oder Ziel-Defaults',
    () {
      const root = 'platform-overlays/android/app/src/main';
      final today = File(
        '$root/kotlin/com/sarkei/vrtx_tracker/TodayWidgetProvider.kt',
      ).readAsStringSync();
      final workout = File(
        '$root/kotlin/com/sarkei/vrtx_tracker/WorkoutWidgetProvider.kt',
      ).readAsStringSync();
      final calories = File(
        '$root/kotlin/com/sarkei/vrtx_tracker/CaloriesWidgetProvider.kt',
      ).readAsStringSync();
      expect(today, contains('hatDatenstand'));
      expect(today, contains('Keine aktuellen Garmin-Daten'));
      expect(today, contains('heute_daten_stand_ms'));
      expect(workout, contains('hatPlanstand'));
      expect(workout, contains('Trainingsplan nicht verfügbar'));
      expect(calories, contains('hatBudget'));
      expect(calories, contains('hatGarmin'));
      expect(calories, contains('garmin_daten_stand_ms'));
      expect(calories, isNot(contains('getInt("kcal_ziel", 2400)')));

      for (final name in [
        'widget_today.xml',
        'widget_workout.xml',
        'widget_calories.xml',
      ]) {
        final xml = File('$root/res/layout/$name').readAsStringSync();
        expect(xml, contains('widget_daten_frische'), reason: name);
        expect(xml, isNot(contains('android:text="0"')), reason: name);
        expect(xml, isNot(contains('2400')), reason: name);
      }
    },
  );
}
