import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/auth/anmeldung_screen.dart';

import 'test_harness.dart';

const Size mobil = Size(360, 800);

Map<String, dynamic> benutzerAntwort(
  int id,
  String email, {
  bool garmin = true,
}) => {
  'status': 'ok',
  'token': 'jwt-widget-test',
  'user': {
    'id': id,
    'email': email,
    'displayName': '',
    'onboardingCompleted': false,
    'onboardingVersion': 0,
    'garminVerbunden': garmin,
    'garminEmail': garmin ? email : '',
    'hatPasswort': false,
    'profile': <String, dynamic>{},
  },
};

void main() {
  testWidgets('Garmin-MFA verwendet Flow-ID und schließt die Anmeldung ab', (
    tester,
  ) async {
    final anfragen = <http.Request>[];
    final api = mockApi([
      {
        'status': 'mfa',
        'flowId': 'flow-widget',
        'mfaMethode': 'email',
        'hinweis':
            'Garmin sendet den Code per E-Mail an deine hinterlegte Adresse. Öffne dein Postfach und gib ihn hier ein.',
      },
      benutzerAntwort(5, 'garmin@example.invalid'),
      {
        'status': 'ok',
        'vorschlag': {
          'displayName': 'Tim Garmin',
          'gewichtKg': 82.5,
          'gewichtDatum': '2026-12-26',
        },
        'berichte': [
          {'quelle': 'profil', 'ok': true},
          {'quelle': 'gewicht', 'ok': true},
        ],
      },
    ], anfragen);
    await pumpMitEinstellungen(
      tester,
      const AnmeldungScreen(),
      einstellungen: const {'server_url': 'https://vrtx.example.de'},
      overrides: [apiClientProvider.overrideWithValue(api)],
      groesse: mobil,
    );

    expect(find.widgetWithText(TextField, 'Garmin-E-Mail'), findsOneWidget);
    expect(find.text('Ohne Garmin fortfahren'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Garmin-E-Mail'),
      'garmin@example.invalid',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Garmin-Passwort'),
      'nur-ein-testpasswort',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Mit Garmin anmelden'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, 'Bestätigungscode'), findsOneWidget);
    expect(
      find.text(
        'Garmin sendet den Code per E-Mail an deine hinterlegte Adresse. Öffne dein Postfach und gib ihn hier ein.',
      ),
      findsOneWidget,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Bestätigungscode'),
      '123456',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Code bestätigen'));
    await tester.pumpAndSettle();

    final e = containerVon(tester).read(einstellungenProvider);
    expect(e.authModus, AuthModus.garmin);
    expect(e.userId, 5);
    expect(e.garminVerbunden, isTrue);
    expect(e.displayName, 'Tim Garmin');
    expect(e.gewichtKg, 82.5);
    expect(e.garminProfilVorschlag?.displayName, 'Tim Garmin');
    expect(e.onboardingAbgeschlossen, isFalse);
    expect(anfragen, hasLength(3));
    final mfaBody = jsonDecode(anfragen[1].body) as Map<String, dynamic>;
    expect(mfaBody['flowId'], 'flow-widget');
    expect(mfaBody['code'], '123456');
    expect(anfragen[2].method, 'GET');
    expect(anfragen[2].url.path, '/api/garmin/profil-vorschau');
    expect(anfragen[2].headers['Authorization'], 'Bearer jwt-widget-test');
    api.dispose();
  });

  testWidgets('Garmin-MFA zeigt bei altem Backend keinen geratenen Kanal', (
    tester,
  ) async {
    final anfragen = <http.Request>[];
    final api = mockApi([
      {'status': 'mfa', 'flowId': 'flow-alt'},
    ], anfragen);
    addTearDown(api.dispose);
    await pumpMitEinstellungen(
      tester,
      const AnmeldungScreen(),
      einstellungen: const {'server_url': 'https://vrtx.example.de'},
      overrides: [apiClientProvider.overrideWithValue(api)],
      groesse: mobil,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Garmin-E-Mail'),
      'garmin@example.invalid',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Garmin-Passwort'),
      'nur-ein-testpasswort',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Mit Garmin anmelden'));
    await tester.pumpAndSettle();

    expect(find.text(garminMfaStandardHinweis), findsOneWidget);
    expect(find.textContaining('per E-Mail'), findsNothing);
    expect(find.textContaining('per SMS'), findsNothing);
  });

  testWidgets('Lokaler Weg benötigt weder Server noch Netzwerk', (
    tester,
  ) async {
    final anfragen = <http.Request>[];
    final api = mockApi([], anfragen);
    await pumpMitEinstellungen(
      tester,
      const AnmeldungScreen(),
      overrides: [apiClientProvider.overrideWithValue(api)],
      groesse: mobil,
    );
    await tester.ensureVisible(find.text('Ohne Garmin fortfahren'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ohne Garmin fortfahren'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Lokal fortfahren'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lokal fortfahren'));
    await tester.pumpAndSettle();

    final e = containerVon(tester).read(einstellungenProvider);
    expect(e.authModus, AuthModus.lokal);
    expect(e.token, isEmpty);
    expect(e.datenbankDatei, 'vrtx_local.sqlite');
    expect(anfragen, isEmpty);
    api.dispose();
  });

  testWidgets('VRTX-Registrierung speichert Server vor dem Request', (
    tester,
  ) async {
    final anfragen = <http.Request>[];
    final api = mockApi(
      [benutzerAntwort(8, 'vrtx@example.invalid', garmin: false)],
      anfragen,
      status: 201,
    );
    await pumpMitEinstellungen(
      tester,
      const AnmeldungScreen(),
      einstellungen: const {'server_url': 'https://vrtx.example.de'},
      overrides: [apiClientProvider.overrideWithValue(api)],
      groesse: mobil,
    );
    await tester.ensureVisible(find.text('Ohne Garmin fortfahren'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ohne Garmin fortfahren'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('VRTX-Konto verwenden'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('VRTX-Konto verwenden'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Registrieren'));
    await tester.pumpAndSettle();

    final serverFeld = tester.widget<TextField>(
      find.widgetWithText(TextField, 'VRTX-Server'),
    );
    expect(serverFeld.decoration?.helperMaxLines, 2);

    await tester.enterText(
      find.widgetWithText(TextField, 'VRTX-Server'),
      'https://vrtx.example.invalid',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'E-Mail'),
      'vrtx@example.invalid',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Passwort'),
      'sicheres-testpasswort',
    );
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Konto erstellen'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Konto erstellen'));
    await tester.pumpAndSettle();

    final e = containerVon(tester).read(einstellungenProvider);
    expect(e.authModus, AuthModus.passwort);
    expect(e.serverUrl, 'https://vrtx.example.invalid');
    expect(e.userId, 8);
    expect(anfragen, hasLength(1));
    expect(
      anfragen.single.url.toString(),
      'https://vrtx.example.invalid/api/auth/register',
    );
    api.dispose();
  });

  testWidgets('Fehlende Garmin-Profilvorschau laesst die Anmeldung bestehen', (
    tester,
  ) async {
    final anfragen = <http.Request>[];
    final api = ApiClient(
      client: MockClient((request) async {
        anfragen.add(request);
        if (request.url.path == '/api/auth/garmin') {
          return http.Response(
            jsonEncode(benutzerAntwort(6, 'neu@example.invalid')),
            201,
          );
        }
        return http.Response(
          jsonEncode({'fehler': 'Endpunkt nicht gefunden'}),
          404,
        );
      }),
    );
    await pumpMitEinstellungen(
      tester,
      const AnmeldungScreen(),
      einstellungen: const {'server_url': 'https://vrtx.example.de'},
      overrides: [apiClientProvider.overrideWithValue(api)],
      groesse: mobil,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Garmin-E-Mail'),
      'neu@example.invalid',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Garmin-Passwort'),
      'nur-ein-testpasswort',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Mit Garmin anmelden'));
    await tester.pumpAndSettle();

    final e = containerVon(tester).read(einstellungenProvider);
    expect(e.authModus, AuthModus.garmin);
    expect(e.userId, 6);
    expect(e.token, 'jwt-widget-test');
    expect(e.garminProfilVorschauFehler, isTrue);
    expect(e.onboardingAbgeschlossen, isFalse);
    expect(anfragen, hasLength(2));
    expect(anfragen[1].url.path, '/api/garmin/profil-vorschau');
    api.dispose();
  });
}
