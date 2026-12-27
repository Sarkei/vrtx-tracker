import 'dart:async';
import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:local_notifier/local_notifier.dart';
import 'package:timezone/data/latest_all.dart' as tz_daten;
import 'package:timezone/timezone.dart' as tz;
import 'package:clock/clock.dart';

/// Benachrichtigungen: Android über flutter_local_notifications mit
/// geplanten Tages-Erinnerungen (überleben App-Ende und Neustart des Geräts
/// über den Boot-Empfänger), Windows über local_notifier. Auf Windows können
/// Erinnerungen nur erscheinen, während die App läuft (dokumentierte Grenze
/// des Systems); der Windows-Timer prüft einmal je Minute.
class BenachrichtigungsDienst {
  final FlutterLocalNotificationsPlugin? _fln;
  Timer? _windowsTimer;
  String _trainingsZeit = '18:00';
  bool _trainingsErinnerung = false;
  bool _wasserErinnerung = false;
  DateTime? _letzteTrainingsErinnerung;
  DateTime? _letzteWasserErinnerung;

  BenachrichtigungsDienst()
      : _fln = Platform.isAndroid ? FlutterLocalNotificationsPlugin() : null;

  Future<void> initialisieren() async {
    if (Platform.isAndroid && _fln != null) {
      tz_daten.initializeTimeZones();
      try {
        tz.setLocalLocation(tz.getLocation(clock.now().timeZoneName));
      } catch (_) {
        /* Fallback UTC. */
      }
      const einstellungen = InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_stat_vrtx'),
      );
      await _fln.initialize(einstellungen);
      await _fln
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    }
    if (Platform.isWindows) {
      await localNotifier.setup(
        appName: 'VRTX Tracker',
        shortcutPolicy: ShortcutPolicy.requireCreate,
      );
      tz_daten.initializeTimeZones();
      _windowsTimer =
          Timer.periodic(const Duration(seconds: 30), (_) => _windowsTick());
    }
  }

  void konfiguriere({
    required bool trainingsErinnerung,
    required String trainingsZeit,
    required bool wasserErinnerung,
  }) {
    _trainingsErinnerung = trainingsErinnerung;
    _trainingsZeit = trainingsZeit;
    _wasserErinnerung = wasserErinnerung;
    if (Platform.isAndroid && _fln != null) {
      unawaited(_planeAndroid());
    }
  }

  Future<void> _planeAndroid() async {
    final fln = _fln;
    if (fln == null) return;
    await fln.cancelAll();
    if (_trainingsErinnerung) {
      final teile = _trainingsZeit.split(':');
      final stunde = int.tryParse(teile.isEmpty ? '' : teile[0]) ?? 18;
      final minute = int.tryParse(teile.length > 1 ? teile[1] : '0') ?? 0;
      final jetzt = tz.TZDateTime.now(tz.local);
      var termin = tz.TZDateTime(
          tz.local, jetzt.year, jetzt.month, jetzt.day, stunde, minute);
      if (!termin.isAfter(jetzt)) {
        termin = termin.add(const Duration(days: 1));
      }
      await fln.zonedSchedule(
        1,
        'Zeit fürs Training',
        'Die heutige Einheit wartet. Los geht es.',
        termin,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'vrtx_training',
            'Trainingserinnerung',
            channelDescription: 'Erinnert an das geplante Training des Tages.',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
    if (_wasserErinnerung) {
      final jetzt = tz.TZDateTime.now(tz.local);
      await fln.zonedSchedule(
        2,
        'Wasser trinken',
        'Ein Glas Wasser tut jetzt gut.',
        jetzt.add(const Duration(hours: 2)),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'vrtx_wasser',
            'Wassererinnerung',
            channelDescription: 'Regelmäßige Erinnerung ans Trinken.',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  void _windowsTick() {
    final jetzt = clock.now();
    if (_trainingsErinnerung) {
      final teile = _trainingsZeit.split(':');
      final stunde = int.tryParse(teile.isEmpty ? '' : teile[0]) ?? 18;
      final minute = int.tryParse(teile.length > 1 ? teile[1] : '0') ?? 0;
      final heute =
          DateTime(jetzt.year, jetzt.month, jetzt.day, stunde, minute);
      final gleich = _letzteTrainingsErinnerung == null ||
          _letzteTrainingsErinnerung!
              .isBefore(DateTime(jetzt.year, jetzt.month, jetzt.day));
      if (jetzt.isAfter(heute) && gleich) {
        _letzteTrainingsErinnerung = jetzt;
        sofort(
            'Zeit fürs Training', 'Die heutige Einheit wartet. Los geht es.');
      }
    }
    if (_wasserErinnerung) {
      final zweiStunden = _letzteWasserErinnerung == null ||
          jetzt.difference(_letzteWasserErinnerung!).inHours >= 2;
      if (zweiStunden) {
        _letzteWasserErinnerung = jetzt;
        sofort('Wasser trinken', 'Ein Glas Wasser tut jetzt gut.');
      }
    }
  }

  Future<void> sofort(String titel, String koerper) async {
    if (Platform.isAndroid && _fln != null) {
      await _fln.show(
        titel.hashCode & 0x7fffffff,
        titel,
        koerper,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'vrtx_sonst',
            'Hinweise',
            channelDescription: 'Sofort-Hinweise der App.',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
      return;
    }
    if (Platform.isWindows) {
      final n = LocalNotification(title: titel, body: koerper);
      await n.show();
    }
  }

  void beenden() {
    _windowsTimer?.cancel();
  }
}
