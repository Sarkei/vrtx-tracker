import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vrtx_tracker/core/profil.dart';
import 'package:vrtx_tracker/state/settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late Map<String, String> sichererSpeicher;
  ProviderContainer? container;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('vrtx-settings-test-');
    sichererSpeicher = {};
    const secureChannel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, (call) async {
      final argumente = call.arguments as Map<Object?, Object?>;
      final schluessel = argumente['key'] as String?;
      switch (call.method) {
        case 'read':
          return schluessel == null ? null : sichererSpeicher[schluessel];
        case 'write':
          sichererSpeicher[schluessel!] = argumente['value'] as String;
          return null;
        case 'delete':
          if (schluessel != null) sichererSpeicher.remove(schluessel);
          return null;
        case 'deleteAll':
          sichererSpeicher.clear();
          return null;
        default:
          return null;
      }
    });
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory') return temp.path;
      return null;
    });
  });

  tearDown(() {
    container?.dispose();
    container = null;
    const secureChannel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  Future<ProviderContainer> laden() async {
    final c = ProviderContainer();
    container = c;
    await c.read(einstellungenProvider.notifier).laden();
    return c;
  }

  test('Frischinstallation startet ohne Konto mit lokaler Datenbank', () async {
    SharedPreferences.setMockInitialValues({});
    final c = await laden();
    final e = c.read(einstellungenProvider);
    expect(e.initialisiert, isTrue);
    expect(e.authModus, AuthModus.unbestimmt);
    expect(e.datenbankDatei, 'vrtx_local.sqlite');
    expect(e.onboardingAbgeschlossen, isFalse);
  });

  test('Vorhandene vrtx.sqlite wird als lokaler Bestand erkannt', () async {
    SharedPreferences.setMockInitialValues({});
    File('${temp.path}/vrtx.sqlite').writeAsStringSync('bestandsdatenbank');
    final c = await laden();
    final e = c.read(einstellungenProvider);
    expect(e.authModus, AuthModus.lokal);
    expect(e.onboardingAbgeschlossen, isTrue);
    expect(e.datenbankDatei, 'vrtx.sqlite');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('settings_version'), 2);
    expect(prefs.getString('datenbank_datei'), 'vrtx.sqlite');
  });

  test('Legacy-JWT wandert in den sicheren Speicher und behält die Identität', () async {
    final payload = base64Url.encode(utf8.encode(jsonEncode({'sub': 42})));
    final token = 'header.$payload.signature';
    SharedPreferences.setMockInitialValues({
      'token': token,
      'email': 'bestand@example.invalid',
      'server_url': 'https://bestand.example.invalid',
      'garmin_verbunden': true,
      'display_name': 'Bestand',
    });
    final c = await laden();
    final e = c.read(einstellungenProvider);
    expect(e.authModus, AuthModus.garmin);
    expect(e.userId, 42);
    expect(e.displayName, 'Bestand');
    expect(e.datenbankDatei, 'vrtx.sqlite');
    expect(e.garminVerbunden, isTrue);
    expect(sichererSpeicher['vrtx_jwt'], token);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('token'), isNull);
  });

  test('Konto und lokale Nutzung verwenden getrennte Dateinamen', () async {
    SharedPreferences.setMockInitialValues({});
    final c = await laden();
    final notifier = c.read(einstellungenProvider.notifier);
    await notifier.authAntwortUebernehmen({
      'token': 'jwt-neu',
      'user': {
        'id': 7,
        'email': 'konto@example.invalid',
        'displayName': 'Konto',
        'onboardingCompleted': false,
        'profile': <String, dynamic>{},
      },
    }, AuthModus.passwort);
    expect(c.read(einstellungenProvider).datenbankDatei, 'vrtx_user_7.sqlite');

    await notifier.abmelden();
    await notifier.lokalStarten();
    expect(c.read(einstellungenProvider).datenbankDatei, 'vrtx_local.sqlite');
    expect(c.read(einstellungenProvider).authModus, AuthModus.lokal);

    await notifier.authAntwortUebernehmen({
      'token': 'jwt-wieder',
      'user': {
        'id': 7,
        'email': 'konto@example.invalid',
        'onboardingCompleted': true,
        'profile': <String, dynamic>{},
      },
    }, AuthModus.passwort);
    expect(c.read(einstellungenProvider).datenbankDatei, 'vrtx_user_7.sqlite');
  });

  test('Profilabschluss bleibt bei Konten zunächst als Sync ausstehend markiert', () async {
    SharedPreferences.setMockInitialValues({
      'settings_version': 2,
      'auth_mode': 'passwort',
      'user_id': 9,
      'datenbank_datei': 'vrtx_user_9.sqlite',
      'onboarding_completed': false,
    });
    sichererSpeicher['vrtx_jwt'] = 'jwt-vorhanden';
    final c = await laden();
    final notifier = c.read(einstellungenProvider.notifier);
    await notifier.profilLokalAbschliessen(const ProfilDaten(displayName: 'Tim'));
    expect(c.read(einstellungenProvider).onboardingAbgeschlossen, isTrue);
    expect(c.read(einstellungenProvider).profilSyncAusstehend, isTrue);
    await notifier.profilSyncErledigt();
    expect(c.read(einstellungenProvider).profilSyncAusstehend, isFalse);
  });
}
