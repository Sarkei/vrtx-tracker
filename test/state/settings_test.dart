import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vrtx_tracker/core/profil.dart';
import 'package:vrtx_tracker/data/api.dart';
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

  Future<ProviderContainer> laden([List<Override> overrides = const []]) async {
    final c = ProviderContainer(overrides: overrides);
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

  test('Settings-Version 2 loest keine erneute Legacy-Migration aus', () async {
    SharedPreferences.setMockInitialValues({
      'settings_version': 2,
      'onboarding_completed': false,
      'profil_eigene_angaben': false,
      'display_name': '',
      'garmin_profil_vorschlag': jsonEncode({
        'gewichtDatum': '2026-12-26',
      }),
    });
    final c = await laden();
    final e = c.read(einstellungenProvider);
    expect(e.authModus, AuthModus.unbestimmt);
    expect(e.onboardingAbgeschlossen, isFalse);
    expect(e.datenbankDatei, 'vrtx_local.sqlite');
    expect(e.garminProfilVorschlag, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('settings_version'), 2);
    expect(prefs.getString('datenbank_datei'), isNull);
  });

  test('Garmin-Vorschau bleibt nach dem Neustart additiver Bestandteil', () async {
    SharedPreferences.setMockInitialValues({
      'settings_version': 2,
      'auth_mode': 'garmin',
      'user_id': 11,
      'onboarding_completed': false,
      'profil_eigene_angaben': false,
      'display_name': 'Tim Garmin',
      'gewicht_kg': 82.5,
      'garmin_profil_vorschlag': jsonEncode({
        'displayName': 'Tim Garmin',
        'gewichtKg': 82.5,
        'gewichtDatum': '2026-12-26',
      }),
    });
    sichererSpeicher['vrtx_jwt'] = 'jwt-vorhanden';
    final c = await laden();
    final e = c.read(einstellungenProvider);
    expect(e.garminProfilVorschlag?.displayName, 'Tim Garmin');
    expect(e.garminProfilVorschlag?.gewichtKg, 82.5);
    await c.read(einstellungenProvider.notifier).speichern(
          e.kopie(dunkel: true),
        );
    container?.dispose();
    container = null;

    final neu = await laden();
    final geladen = neu.read(einstellungenProvider);
    expect(geladen.dunkel, isTrue);
    expect(geladen.garminProfilVorschlag?.displayName, 'Tim Garmin');
    expect(geladen.garminProfilVorschlag?.gewichtKg, 82.5);
    expect(geladen.garminProfilVorschlag?.gewichtDatum, '2026-12-26');
    expect(geladen.onboardingAbgeschlossen, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('settings_version'), 2);
  });

  test('Fehlende Garmin-Vorschau verwirft einen erfolgreichen Login nicht',
      () async {
    SharedPreferences.setMockInitialValues({
      'settings_version': 2,
      'server_url': 'https://vrtx.example.de',
    });
    final anfragen = <http.Request>[];
    final api = ApiClient(
      client: MockClient((request) async {
        anfragen.add(request);
        return http.Response(jsonEncode({'fehler': 'Nicht gefunden'}), 404);
      }),
    );
    final c = await laden([apiClientProvider.overrideWithValue(api)]);
    await c.read(einstellungenProvider.notifier).authAntwortUebernehmen({
      'token': 'jwt-neu',
      'user': {
        'id': 5,
        'email': 'neu@example.invalid',
        'displayName': '',
        'onboardingCompleted': false,
        'profile': <String, dynamic>{},
      },
    }, AuthModus.garmin);
    final e = c.read(einstellungenProvider);
    expect(e.authModus, AuthModus.garmin);
    expect(e.token, 'jwt-neu');
    expect(e.onboardingAbgeschlossen, isFalse);
    expect(e.garminProfilVorschauFehler, isTrue);
    expect(e.garminProfilVorschlag, isNull);
    expect(anfragen, hasLength(1));
    expect(anfragen.single.method, 'GET');
    expect(anfragen.single.url.path, '/api/garmin/profil-vorschau');
    api.dispose();
  });

  test('Bestandsprofil wird nicht ueberschrieben und beim Kontowechsel nicht vererbt',
      () async {
    SharedPreferences.setMockInitialValues({
      'settings_version': 2,
      'auth_mode': 'garmin',
      'user_id': 5,
      'onboarding_completed': true,
      'profil_eigene_angaben': true,
      'display_name': 'Altes Konto',
      'gewicht_kg': 95.0,
      'garmin_profil_vorschlag': jsonEncode({
        'displayName': 'Alter Vorschlag',
        'gewichtKg': 94.0,
      }),
    });
    sichererSpeicher['vrtx_jwt'] = 'jwt-alt';
    final anfragen = <http.Request>[];
    final api = ApiClient(
      client: MockClient((request) async {
        anfragen.add(request);
        return http.Response('{}', 500);
      }),
    );
    final c = await laden([apiClientProvider.overrideWithValue(api)]);
    await c.read(einstellungenProvider.notifier).authAntwortUebernehmen({
      'token': 'jwt-neu',
      'user': {
        'id': 6,
        'email': 'bestand@example.invalid',
        'displayName': 'Vorhanden',
        'onboardingCompleted': true,
        'profile': {
          'displayName': 'Vorhanden',
          'gewichtKg': 88.0,
          'groesseCm': 190.0,
          'alter': 40,
        },
      },
    }, AuthModus.garmin);
    final e = c.read(einstellungenProvider);
    expect(e.userId, 6);
    expect(e.displayName, 'Vorhanden');
    expect(e.gewichtKg, 88);
    expect(e.groesseCm, 190);
    expect(e.alter, 40);
    expect(e.profilHatEigeneAngaben, isTrue);
    expect(e.garminProfilVorschlag, isNull);
    expect(e.datenbankDatei, 'vrtx_user_6.sqlite');
    expect(anfragen, isEmpty);
    api.dispose();
  });

  test('Kontowechsel uebernimmt nur die Vorschau des neuen Kontos', () async {
    SharedPreferences.setMockInitialValues({
      'settings_version': 2,
      'server_url': 'https://vrtx.example.de',
      'auth_mode': 'garmin',
      'user_id': 5,
      'onboarding_completed': true,
      'profil_eigene_angaben': true,
      'display_name': 'Altes Konto',
      'gewicht_kg': 95.0,
      'garmin_profil_vorschlag': jsonEncode({
        'displayName': 'Alter Vorschlag',
        'gewichtKg': 94.0,
      }),
    });
    sichererSpeicher['vrtx_jwt'] = 'jwt-alt';
    final anfragen = <http.Request>[];
    final api = ApiClient(
      client: MockClient((request) async {
        anfragen.add(request);
        return http.Response(
          jsonEncode({
            'vorschlag': {
              'displayName': 'Neues Konto',
              'gewichtKg': 70.0,
              'gewichtDatum': '2026-12-25',
            },
            'berichte': [
              {'quelle': 'profil', 'ok': true},
              {'quelle': 'gewicht', 'ok': true},
            ],
          }),
          200,
        );
      }),
    );
    final c = await laden([apiClientProvider.overrideWithValue(api)]);
    await c.read(einstellungenProvider.notifier).authAntwortUebernehmen({
      'token': 'jwt-neu',
      'user': {
        'id': 6,
        'email': 'neu@example.invalid',
        'displayName': '',
        'onboardingCompleted': false,
        'profile': <String, dynamic>{},
      },
    }, AuthModus.garmin);
    final e = c.read(einstellungenProvider);
    expect(e.userId, 6);
    expect(e.displayName, 'Neues Konto');
    expect(e.gewichtKg, 70);
    expect(e.garminProfilVorschlag?.displayName, 'Neues Konto');
    expect(e.garminProfilVorschlag?.gewichtKg, 70);
    expect(e.profilHatEigeneAngaben, isFalse);
    expect(e.onboardingAbgeschlossen, isFalse);
    expect(e.datenbankDatei, 'vrtx_user_6.sqlite');
    expect(anfragen, hasLength(1));
    expect(anfragen.single.headers['Authorization'], 'Bearer jwt-neu');
    api.dispose();
  });


  test('Lokalprofil bleibt bei Garmin-Kontowechsel getrennt und erhalten', () async {
    SharedPreferences.setMockInitialValues({
      'settings_version': 2,
      'server_url': 'https://vrtx.example.de',
      'auth_mode': 'lokal',
      'datenbank_datei': 'vrtx.sqlite',
      'onboarding_completed': true,
      'onboarding_version': 1,
      'profil_eigene_angaben': true,
      'display_name': 'Lokal Tim',
      'gewicht_kg': 77.0,
      'groesse_cm': 175.0,
      'alter': 31,
    });
    final api = ApiClient(
      client: MockClient((request) async {
        return http.Response(
          jsonEncode({
            'vorschlag': {
              'displayName': 'Garmin Neu',
              'gewichtKg': 70.0,
              'gewichtDatum': '2026-12-26',
            },
            'berichte': [
              {'quelle': 'profil', 'ok': true},
              {'quelle': 'gewicht', 'ok': true},
            ],
          }),
          200,
        );
      }),
    );
    final c = await laden([apiClientProvider.overrideWithValue(api)]);
    await c.read(einstellungenProvider.notifier).authAntwortUebernehmen({
      'token': 'jwt-neu',
      'user': {
        'id': 12,
        'email': 'neu@example.invalid',
        'displayName': '',
        'onboardingCompleted': false,
        'profile': <String, dynamic>{},
      },
    }, AuthModus.garmin);
    var e = c.read(einstellungenProvider);
    expect(e.displayName, 'Garmin Neu');
    expect(e.gewichtKg, 70);
    expect(e.profilHatEigeneAngaben, isFalse);
    expect(e.datenbankDatei, 'vrtx_user_12.sqlite');

    container?.dispose();
    container = null;
    final neu = await laden([apiClientProvider.overrideWithValue(api)]);
    final notifier = neu.read(einstellungenProvider.notifier);
    await notifier.abmelden();
    await notifier.lokalStarten();
    e = neu.read(einstellungenProvider);
    expect(e.authModus, AuthModus.lokal);
    expect(e.displayName, 'Lokal Tim');
    expect(e.gewichtKg, 77);
    expect(e.groesseCm, 175);
    expect(e.alter, 31);
    expect(e.profilHatEigeneAngaben, isTrue);
    expect(e.onboardingAbgeschlossen, isTrue);
    expect(e.datenbankDatei, 'vrtx.sqlite');
    expect(e.garminProfilVorschlag, isNull);
    api.dispose();
  });

  test('Erste lokale Nutzung nach Kontoabmeldung erbt kein Kontoprofil', () async {
    SharedPreferences.setMockInitialValues({
      'settings_version': 2,
      'auth_mode': 'passwort',
      'user_id': 21,
      'datenbank_datei': 'vrtx_user_21.sqlite',
      'onboarding_completed': true,
      'onboarding_version': 1,
      'profil_eigene_angaben': true,
      'display_name': 'Konto Tim',
      'gewicht_kg': 90.0,
    });
    sichererSpeicher['vrtx_jwt'] = 'jwt-konto';
    final c = await laden();
    final notifier = c.read(einstellungenProvider.notifier);
    await notifier.abmelden();
    await notifier.lokalStarten();
    final e = c.read(einstellungenProvider);
    expect(e.authModus, AuthModus.lokal);
    expect(e.displayName, isEmpty);
    expect(e.gewichtKg, 80);
    expect(e.profilHatEigeneAngaben, isFalse);
    expect(e.onboardingAbgeschlossen, isFalse);
    expect(e.datenbankDatei, 'vrtx_local.sqlite');
  });

  test('Abmeldung bleibt bei Secure-Storage-Fehler abgemeldet', () async {
    SharedPreferences.setMockInitialValues({});
    const secureChannel =
        MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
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
          throw PlatformException(
            code: 'secure_storage_fehler',
            message: 'Secure Storage ist nicht verfuegbar',
          );
        case 'deleteAll':
          sichererSpeicher.clear();
          return null;
        default:
          return null;
      }
    });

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

    await expectLater(notifier.abmelden(), completes);

    final e = c.read(einstellungenProvider);
    expect(e.authModus, AuthModus.unbestimmt);
    expect(e.token, isEmpty);
  });
}
