import 'dart:convert';

import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vrtx_tracker/core/util.dart';
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/common.dart';
import 'package:vrtx_tracker/ui/gesundheit/gesundheit_screen.dart';

import 'test_harness.dart';

const _einstellungen = {
  'auth_mode': 'passwort',
  'onboarding_completed': true,
  'display_name': 'Tim Test',
  'garmin_verbunden': true,
  'server_url': 'https://vrtx.test',
};

class _Backend {
  final anfragen = <http.Request>[];
  String syncModus = 'teil';
  bool statusNurFehler = false;
  late final ApiClient api;

  _Backend() {
    api = ApiClient(client: MockClient(_antwort));
    api.konfiguriere(url: 'https://vrtx.test', token: 'test-token');
  }

  Future<http.Response> _antwort(http.Request request) async {
    anfragen.add(request);
    final pfad = request.url.path;
    if (request.method == 'POST' && pfad == '/api/garmin/sync') {
      if (syncModus == 'technik') {
        return http.Response(
          jsonEncode({'fehler': 'Garmin derzeit nicht erreichbar'}),
          503,
        );
      }
      return http.Response(
          jsonEncode({
            'ok': false,
            'tage': 1,
            'uebersprungen': 1,
            'aktivitaeten': 1,
            'fehler': 1,
            'berichte': [
              {
                'endpunkt': 'Tageszusammenfassung',
                'ok': true,
                'datum': '2026-12-27'
              },
              {
                'endpunkt': 'Schlaf',
                'ok': false,
                'fehler': 'Timeout',
                'datum': '2026-12-27',
              },
            ],
          }),
          200);
    }
    if (request.method == 'GET' && pfad.startsWith('/api/garmin/tag/')) {
      return http.Response(jsonEncode({'tag': null, 'schlaf': null}), 200);
    }
    if (request.method == 'GET' && pfad == '/api/garmin/status') {
      return http.Response(
          jsonEncode({
            'verbunden': true,
            'datenBis': '2026-12-27',
            'letzterSync': '2026-12-27T10:15:00Z',
            'letzterErfolg': null,
            'syncFehler': statusNurFehler
                ? 'Garmin-Sitzung abgelaufen.'
                : 'Ein Garmin-Endpunkt war nicht erreichbar.',
            'bericht': statusNurFehler
                ? []
                : [
                    {
                      'endpunkt': 'Schlaf',
                      'ok': false,
                      'fehler': 'Timeout',
                      'datum': '2026-12-26',
                    },
                  ],
          }),
          200);
    }
    if (request.method == 'GET' && pfad == '/api/garmin/aktivitaeten') {
      return http.Response(
          jsonEncode({
            'fensterTage': 30,
            'aktivitaeten': [
              {
                'garmin_id': '987',
                'name': 'Morning Run',
                'typ': 'running',
                'start_ts': '2026-12-27T06:30:00Z',
                'dauer_s': 3600,
                'distanz_m': 10000,
                'kcal': 650,
                'hf_avg': 145,
                'hf_max': 175,
                'details': {
                  'summaryDTO': {'averageSpeed': 2.8, 'elevationGain': 120},
                },
              },
            ],
          }),
          200);
    }
    return http.Response(
        jsonEncode({'fehler': 'Unerwarteter Testaufruf: $pfad'}), 404);
  }
}

Future<AppDb> _dbMitBestandswert() async {
  final db = AppDb(DatabaseConnection(
    NativeDatabase.memory(),
    closeStreamsSynchronously: true,
  ));
  await db.into(db.healthDays).insert(HealthDaysCompanion.insert(
        tagYmd: ymd(DateTime.now()),
        schritte: const Value(4321),
        aktualisiert: DateTime.now(),
      ));
  return db;
}

Future<void> _pumpen(WidgetTester tester, AppDb db, ApiClient api) async {
  await pumpMitEinstellungen(
    tester,
    const GesundheitScreen(),
    einstellungen: _einstellungen,
    overrides: [
      dbProvider.overrideWithValue(db),
      apiClientProvider.overrideWithValue(api),
    ],
    groesse: const Size(320, 800),
  );
  await tester.pumpAndSettle();
}

Future<void> _aktualisieren(WidgetTester tester) async {
  final button = find.widgetWithText(TextButton, 'Aktualisieren');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pump();
  await tester.pumpAndSettle();
}

VrtxStatusArt _statusArt(WidgetTester tester, String text) {
  final band = find.ancestor(
    of: find.textContaining(text),
    matching: find.byType(VrtxStatusBand),
  );
  expect(band, findsOneWidget);
  return tester.widget<VrtxStatusBand>(band).art;
}

Future<void> _aufraeumen(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 20));
}

void main() {
  testWidgets(
      'Aktivitäten und Details bleiben bei 320 Pixeln ohne Rohdump nutzbar',
      (tester) async {
    final db = await _dbMitBestandswert();
    addTearDown(db.close);
    final backend = _Backend();
    addTearDown(backend.api.dispose);
    await _pumpen(tester, db, backend.api);

    expect(tester.takeException(), isNull);
    expect(find.text('Morning Run'), findsOneWidget);
    expect(find.text('145 bpm'), findsOneWidget);
    expect(find.text('10.00 km'), findsOneWidget);
    expect(find.text('4321'), findsOneWidget);
    expect(find.text('1 Endpunktstörung anzeigen'), findsOneWidget);

    final karte = find.byKey(const Key('garmin_aktivitaet_987'));
    await tester.scrollUntilVisible(
      karte,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(karte);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('10.1 km/h'), findsOneWidget);
    expect(find.text('120 m'), findsOneWidget);
    expect(find.textContaining('summaryDTO'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.widgetWithText(FilledButton, 'Schließen'));
    await tester.pumpAndSettle();
    await _aufraeumen(tester);
  });

  testWidgets('Teilausfall zeigt Endpunkt und Bestand statt falschem Erfolg',
      (tester) async {
    final db = await _dbMitBestandswert();
    addTearDown(db.close);
    final backend = _Backend();
    addTearDown(backend.api.dispose);
    await _pumpen(tester, db, backend.api);
    await _aktualisieren(tester);

    expect(
        _statusArt(tester, 'Garmin-Teilsynchronisation'), VrtxStatusArt.info);
    expect(find.textContaining('Schlaf'), findsWidgets);
    expect(find.textContaining('Vorhandene Werte bleiben erhalten'),
        findsOneWidget);
    expect(find.text('Garmin-Daten wurden aktualisiert.'), findsNothing);
    expect(find.text('4321'), findsOneWidget);
    expect(find.text('Morning Run'), findsOneWidget);

    final sync = backend.anfragen.singleWhere(
      (request) =>
          request.method == 'POST' && request.url.path == '/api/garmin/sync',
    );
    expect(sync.body, contains('"tage":14'));

    final stoerung = find.text('1 Endpunktstörung anzeigen');
    await tester.ensureVisible(stoerung);
    await tester.tap(stoerung);
    await tester.pumpAndSettle();
    expect(find.text('Timeout'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });

  testWidgets('technischer Abbruch ist ein Fehler und löscht keine Anzeige',
      (tester) async {
    final db = await _dbMitBestandswert();
    addTearDown(db.close);
    final backend = _Backend()..syncModus = 'technik';
    addTearDown(backend.api.dispose);
    await _pumpen(tester, db, backend.api);
    await _aktualisieren(tester);

    expect(_statusArt(tester, 'Garmin derzeit nicht erreichbar'),
        VrtxStatusArt.fehler);
    expect(find.text('Garmin derzeit nicht erreichbar'), findsOneWidget);
    expect(find.textContaining('Garmin-Teilsynchronisation'), findsNothing);
    expect(find.text('4321'), findsOneWidget);
    expect(find.text('Morning Run'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });

  testWidgets('Serverfehler ohne Endpunktliste zeigt kein Erfolgsymbol',
      (tester) async {
    final db = await _dbMitBestandswert();
    addTearDown(db.close);
    final backend = _Backend()..statusNurFehler = true;
    addTearDown(backend.api.dispose);
    await _pumpen(tester, db, backend.api);

    final panel = find.byKey(const Key('garmin_status_panel'));
    expect(
      find.descendant(
        of: panel,
        matching: find.byIcon(Icons.warning_amber_outlined),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: panel,
        matching: find.byIcon(Icons.check_circle_outline),
      ),
      findsNothing,
    );
    expect(find.text('Garmin-Sitzung abgelaufen.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });
}
