import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:local_notifier/local_notifier.dart';
import 'package:timezone/data/latest_all.dart' as tz_daten;
import 'package:timezone/timezone.dart' as tz;

import '../core/erinnerungsplan.dart';

class GeplanteErinnerung {
  final int id;
  final String titel;
  final String text;
  final DateTime termin;
  final bool taeglich;
  final String kanalId;
  final String kanalName;
  final String kanalBeschreibung;
  final bool wichtig;

  const GeplanteErinnerung({
    required this.id,
    required this.titel,
    required this.text,
    required this.termin,
    required this.taeglich,
    required this.kanalId,
    required this.kanalName,
    required this.kanalBeschreibung,
    required this.wichtig,
  });
}

abstract interface class ErinnerungsAdapter {
  Future<void> initialisieren();
  Future<void> abbrechen(int id);
  Future<void> planen(GeplanteErinnerung erinnerung);
  Future<void> zeigen(String titel, String text);
}

class AndroidErinnerungsAdapter implements ErinnerungsAdapter {
  final FlutterLocalNotificationsPlugin _fln;

  AndroidErinnerungsAdapter({FlutterLocalNotificationsPlugin? plugin})
    : _fln = plugin ?? FlutterLocalNotificationsPlugin();

  @override
  Future<void> initialisieren() async {
    tz_daten.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation(clock.now().timeZoneName));
    } catch (_) {
      // UTC bleibt als Fallback erhalten.
    }
    const einstellungen = InitializationSettings(
      android: AndroidInitializationSettings('@drawable/ic_stat_vrtx'),
    );
    await _fln.initialize(einstellungen);
    await _fln
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
  }

  @override
  Future<void> abbrechen(int id) => _fln.cancel(id);

  @override
  Future<void> planen(GeplanteErinnerung erinnerung) async {
    final wichtig = erinnerung.wichtig;
    await _fln.zonedSchedule(
      erinnerung.id,
      erinnerung.titel,
      erinnerung.text,
      tz.TZDateTime.from(erinnerung.termin, tz.local),
      NotificationDetails(
        android: AndroidNotificationDetails(
          erinnerung.kanalId,
          erinnerung.kanalName,
          channelDescription: erinnerung.kanalBeschreibung,
          importance: wichtig ? Importance.high : Importance.defaultImportance,
          priority: wichtig ? Priority.high : Priority.defaultPriority,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: erinnerung.taeglich
          ? DateTimeComponents.time
          : null,
    );
  }

  @override
  Future<void> zeigen(String titel, String text) => _fln.show(
    titel.hashCode & 0x7fffffff,
    titel,
    text,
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
}

class WindowsErinnerungsAdapter implements ErinnerungsAdapter {
  @override
  Future<void> initialisieren() => localNotifier.setup(
    appName: 'VRTX Tracker',
    shortcutPolicy: ShortcutPolicy.requireCreate,
  );

  @override
  Future<void> abbrechen(int id) async {
    // local_notifier bietet keine verlässliche ID-Verwaltung für geplante
    // Systembenachrichtigungen. Windows plant deshalb nur im laufenden Prozess.
  }

  @override
  Future<void> planen(GeplanteErinnerung erinnerung) {
    throw UnsupportedError('Windows plant Erinnerungen nur im App-Prozess.');
  }

  @override
  Future<void> zeigen(String titel, String text) async {
    await LocalNotification(title: titel, body: text).show();
  }
}

/// Android plant eigene IDs auch nach App-Ende und Neustart. Windows zeigt
/// Erinnerungen nur während der Laufzeit und prüft einmal je 30 Sekunden.
class BenachrichtigungsDienst {
  final ErinnerungsAdapter? _android;
  final ErinnerungsAdapter? _windows;
  final bool _windowsPlattform;
  final ErinnerungsZeitsteuerung _zeitsteuerung = ErinnerungsZeitsteuerung();
  Timer? _windowsTimer;
  String _trainingsZeit = '18:00';
  bool _trainingsErinnerung = false;
  bool _wasserErinnerung = false;
  String? _letzterFehler;

  BenachrichtigungsDienst({
    ErinnerungsAdapter? androidAdapter,
    ErinnerungsAdapter? windowsAdapter,
    bool? windowsFuerTest,
  }) : _android =
           androidAdapter ??
           (Platform.isAndroid ? AndroidErinnerungsAdapter() : null),
       _windows =
           windowsAdapter ??
           (Platform.isWindows ? WindowsErinnerungsAdapter() : null),
       _windowsPlattform = windowsFuerTest ?? Platform.isWindows;

  String? get letzterFehler => _letzterFehler;

  Future<void> initialisieren() async {
    try {
      await _android?.initialisieren();
      if (_windowsPlattform) {
        await _windows?.initialisieren();
        _windowsTimer?.cancel();
        _windowsTimer = Timer.periodic(
          const Duration(seconds: 30),
          (_) => pruefeWindowsErinnerungen(),
        );
      }
      _letzterFehler = null;
    } catch (_) {
      _letzterFehler = 'Benachrichtigungen konnten nicht gestartet werden. Prüfe die Systemfreigabe.';
    }
  }

  Future<void> konfiguriere({
    required bool trainingsErinnerung,
    required String trainingsZeit,
    required bool wasserErinnerung,
  }) async {
    _trainingsErinnerung = trainingsErinnerung;
    _trainingsZeit = trainingsZeit;
    _wasserErinnerung = wasserErinnerung;
    _zeitsteuerung.wasserKonfigurieren(wasserErinnerung, clock.now());
    if (_android == null) return;
    try {
      await _planeAndroid();
      _letzterFehler = null;
    } catch (_) {
      _letzterFehler = 'Die Erinnerungen konnten nicht gespeichert werden. Prüfe die Systemfreigabe.';
    }
  }

  Future<void> _planeAndroid() async {
    final android = _android;
    if (android == null) return;
    await android.abbrechen(trainingsErinnerungId);
    for (var index = 0; index < wasserErinnerungAnzahl; index += 1) {
      await android.abbrechen(wasserErinnerungIdStart + index);
    }
    final jetzt = clock.now();
    if (_trainingsErinnerung) {
      await android.planen(
        GeplanteErinnerung(
          id: trainingsErinnerungId,
          titel: 'Zeit fürs Training',
          text: 'Die heutige Einheit wartet. Los geht es.',
          termin: naechsteTrainingsErinnerung(jetzt, _trainingsZeit),
          taeglich: true,
          kanalId: 'vrtx_training',
          kanalName: 'Trainingserinnerung',
          kanalBeschreibung: 'Erinnert an das geplante Training des Tages.',
          wichtig: true,
        ),
      );
    }
    if (!_wasserErinnerung) return;
    final ersterTermin = jetzt.add(const Duration(hours: 2));
    for (var index = 0; index < wasserErinnerungAnzahl; index += 1) {
      await android.planen(
        GeplanteErinnerung(
          id: wasserErinnerungIdStart + index,
          titel: 'Wasser trinken',
          text: 'Ein Glas Wasser tut jetzt gut.',
          termin: ersterTermin.add(Duration(hours: 2 * index)),
          taeglich: true,
          kanalId: 'vrtx_wasser',
          kanalName: 'Wassererinnerung',
          kanalBeschreibung: 'Erinnert alle zwei Stunden ans Trinken.',
          wichtig: false,
        ),
      );
    }
  }

  void pruefeWindowsErinnerungen() {
    if (!_windowsPlattform) return;
    final jetzt = clock.now();
    if (_trainingsErinnerung &&
        _zeitsteuerung.trainingFaellig(jetzt, _trainingsZeit)) {
      unawaited(
        sofort(
          'Zeit fürs Training',
          'Die heutige Einheit wartet. Los geht es.',
        ),
      );
    }
    if (_wasserErinnerung && _zeitsteuerung.wasserFaellig(jetzt)) {
      unawaited(sofort('Wasser trinken', 'Ein Glas Wasser tut jetzt gut.'));
    }
  }

  Future<void> sofort(String titel, String koerper) async {
    try {
      final adapter = _windowsPlattform ? _windows : _android;
      await adapter?.zeigen(titel, koerper);
      _letzterFehler = null;
    } catch (_) {
      _letzterFehler = 'Die Benachrichtigung konnte nicht angezeigt werden.';
    }
  }

  void beenden() {
    _windowsTimer?.cancel();
  }
}
