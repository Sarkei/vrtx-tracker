import 'dart:convert';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/einstellungen/einstellungen_screen.dart';

import 'test_harness.dart';

AppDb _testDb(WidgetTester tester) {
  final db = AppDb(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await db.close();
  });
  return db;
}

/// Mock-API mit Pfad-Verteilung: /api/strava/status liefert die
/// übergebene Antwort, alles andere eine leere Erfolgsantwort.
ApiClient _stravaApi(
  Map<String, dynamic> statusAntwort,
  List<http.Request> anfragen,
) {
  final api = ApiClient(
    client: MockClient((request) async {
      anfragen.add(request);
      if (request.url.path == '/api/strava/status') {
        return http.Response(jsonEncode(statusAntwort), 200);
      }
      if (request.url.path == '/api/strava/auth-url') {
        return http.Response(
          jsonEncode({
            'url':
                'https://www.strava.com/oauth/authorize?client_id=12345&state=test',
          }),
          200,
        );
      }
      return http.Response('{}', 200);
    }),
  );
  api.konfiguriere(url: 'https://vrtx.test', token: 'test-token');
  return api;
}

Future<void> _kontoOeffnen(
  WidgetTester tester,
  Map<String, dynamic> statusAntwort,
) async {
  final anfragen = <http.Request>[];
  final api = _stravaApi(statusAntwort, anfragen);
  addTearDown(api.dispose);
  final db = _testDb(tester);
  await pumpMitEinstellungen(
    tester,
    const EinstellungenScreen(),
    einstellungen: const {
      'auth_mode': 'passwort',
      'onboarding_completed': true,
      'display_name': 'Tim Test',
      'server_url': 'https://vrtx.test',
    },
    overrides: [
      apiClientProvider.overrideWithValue(api),
      dbProvider.overrideWithValue(db),
    ],
    groesse: const Size(400, 900),
  );
  final kachel = find.byKey(const Key('einstellungen_gruppe_konto'));
  await tester.ensureVisible(kachel);
  await tester.tap(kachel);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Strava-Karte bleibt unsichtbar, wenn der Server Strava nicht konfiguriert hat',
    (tester) async {
      await _kontoOeffnen(tester, {
        'konfiguriert': false,
        'verbunden': false,
      });
      expect(
        find.byKey(const Key('settings_strava_verbinden')),
        findsNothing,
      );
      expect(find.byKey(const Key('settings_strava_trennen')), findsNothing);
      expect(find.text('Strava'), findsNothing);
    },
  );

  testWidgets(
    'Strava-Karte zeigt den Verbinden-Button bei konfiguriert und unverbunden',
    (tester) async {
      await _kontoOeffnen(tester, {
        'konfiguriert': true,
        'verbunden': false,
      });
      final verbinden = find.byKey(const Key('settings_strava_verbinden'));
      await tester.ensureVisible(verbinden);
      expect(verbinden, findsOneWidget);
      expect(find.text('Nicht verbunden'), findsOneWidget);
      expect(find.byKey(const Key('settings_strava_trennen')), findsNothing);
    },
  );

  testWidgets(
    'Strava-Karte zeigt Trennen und Athlete-ID bei verbundener Strava-Anbindung',
    (tester) async {
      await _kontoOeffnen(tester, {
        'konfiguriert': true,
        'verbunden': true,
        'athleteId': '4242',
      });
      final trennen = find.byKey(const Key('settings_strava_trennen'));
      await tester.ensureVisible(trennen);
      expect(trennen, findsOneWidget);
      expect(find.textContaining('Athlete-ID: 4242'), findsOneWidget);
      expect(
        find.byKey(const Key('settings_strava_verbinden')),
        findsNothing,
      );
    },
  );
}
