import 'dart:convert';

import 'package:drift/drift.dart' show DatabaseConnection, OrderingTerm, Value;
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
  bool mitServerReihe = false;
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
              'datum': '2026-12-27',
            },
            {
              'endpunkt': 'Schlaf',
              'ok': false,
              'fehler': 'Timeout',
              'datum': '2026-12-27',
            },
          ],
        }),
        200,
      );
    }
    if (request.method == 'GET' && pfad.startsWith('/api/garmin/tag/')) {
      return http.Response(jsonEncode({'tag': null, 'schlaf': null}), 200);
    }
    if (request.method == 'GET' && pfad == '/api/garmin/reihe') {
      if (!mitServerReihe) {
        return http.Response(jsonEncode({'tage': [], 'schlaf': []}), 200);
      }
      final heute = DateTime.now();
      final gestern = heute.subtract(const Duration(days: 1));
      return http.Response(
        jsonEncode({
          'tage': [
            {
              'datum': '${ymd(gestern)}T00:00:00.000Z',
              'schritte': 8000,
              'hf_ruhe': 52,
            },
            {
              'datum': '${ymd(heute)}T00:00:00.000Z',
              'schritte': 9000,
              'hf_ruhe': 51,
            },
          ],
          'schlaf': [
            {
              'datum': '${ymd(gestern)}T00:00:00.000Z',
              'dauer_s': 23400,
              'score': 81,
            },
          ],
        }),
        200,
      );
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
        200,
      );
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
              'kcal': 6500,
              'hf_avg': 145,
              'hf_max': 175,
              'details': {
                'summaryDTO': {'averageSpeed': 2.8, 'elevationGain': 120},
              },
            },
          ],
        }),
        200,
      );
    }
    if (request.method == 'GET' && pfad == '/api/garmin/writeback') {
      return http.Response(jsonEncode({'jobs': []}), 200);
    }
    return http.Response(
      jsonEncode({'fehler': 'Unerwarteter Testaufruf: $pfad'}),
      404,
    );
  }
}

Future<AppDb> _dbMitBestandswert({String? syncStatusJson}) async {
  final db = AppDb(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  await db
      .into(db.healthDays)
      .insert(
        HealthDaysCompanion.insert(
          tagYmd: ymd(DateTime.now()),
          schritte: const Value(4321),
          syncStatusJson: syncStatusJson == null
              ? const Value.absent()
              : Value(syncStatusJson),
          distanzM: const Value(3200),
          kcalAktiv: const Value(500),
          aktualisiert: DateTime.now(),
        ),
      );
  return db;
}

Future<void> _pumpen(
  WidgetTester tester,
  AppDb db,
  ApiClient api, {
  Map<String, Object> einstellungen = _einstellungen,
}) async {
  await pumpMitEinstellungen(
    tester,
    const GesundheitScreen(),
    einstellungen: einstellungen,
    overrides: [
      dbProvider.overrideWithValue(db),
      apiClientProvider.overrideWithValue(api),
    ],
    groesse: const Size(320, 800),
  );
  await tester.pumpAndSettle();
}

Future<void> _aktualisieren(WidgetTester tester) async {
  final button = find.widgetWithText(
    OutlinedButton,
    'Bei Garmin aktualisieren',
  );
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
      expect(find.text('10,00 km'), findsOneWidget);
      expect(find.text('4.321'), findsOneWidget);
      expect(find.text('6.500 kcal'), findsOneWidget);
      expect(find.textContaining('1 Endpunktstörung'), findsOneWidget);

      await tester.ensureVisible(find.text('4.321'));
      await tester.tap(find.text('4.321'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('garmin_detail_page')), findsOneWidget);
      expect(find.text('Historie'), findsOneWidget);
      expect(find.text('Zugehörige Werte'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      final karte = find.byKey(const Key('garmin_aktivitaet_987'));
      await tester.scrollUntilVisible(
        karte,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(karte);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('vrtx_detail_page')), findsOneWidget);
      expect(find.byType(VrtxAlertDialog), findsNothing);
      final detailSheet = find.byKey(const Key('vrtx_detail_page'));
      expect(
        find.descendant(of: detailSheet, matching: find.text('10,00 km')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: detailSheet, matching: find.text('6.500 kcal')),
        findsOneWidget,
      );
      expect(find.text('10.1 km/h'), findsOneWidget);
      expect(find.text('120 m'), findsOneWidget);
      expect(find.textContaining('summaryDTO'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await _aufraeumen(tester);
    },
  );

  testWidgets('Teilausfall zeigt Endpunkt und Bestand statt falschem Erfolg', (
    tester,
  ) async {
    final db = await _dbMitBestandswert();
    addTearDown(db.close);
    final backend = _Backend();
    addTearDown(backend.api.dispose);
    await _pumpen(tester, db, backend.api);
    await _aktualisieren(tester);

    expect(
      _statusArt(tester, 'Garmin-Teilsynchronisation'),
      VrtxStatusArt.info,
    );
    expect(find.textContaining('Schlaf'), findsWidgets);
    expect(
      find.textContaining('Vorhandene Werte bleiben erhalten'),
      findsOneWidget,
    );
    expect(find.text('Garmin-Daten wurden aktualisiert.'), findsNothing);
    expect(find.text('4.321'), findsOneWidget);
    expect(find.text('Morning Run'), findsOneWidget);

    final sync = backend.anfragen.singleWhere(
      (request) =>
          request.method == 'POST' && request.url.path == '/api/garmin/sync',
    );
    expect(sync.body, contains('"tage":14'));

    final panel = find.byKey(const Key('garmin_status_panel'));
    await tester.ensureVisible(panel);
    await tester.tap(panel);
    await tester.pumpAndSettle();
    final sheet = find.byKey(const Key('vrtx_detail_page'));
    expect(
      find.descendant(of: sheet, matching: find.text('Timeout')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });

  testWidgets('technischer Abbruch ist ein Fehler und löscht keine Anzeige', (
    tester,
  ) async {
    final db = await _dbMitBestandswert();
    addTearDown(db.close);
    final backend = _Backend()..syncModus = 'technik';
    addTearDown(backend.api.dispose);
    await _pumpen(tester, db, backend.api);
    await _aktualisieren(tester);

    expect(
      _statusArt(tester, 'Garmin derzeit nicht erreichbar'),
      VrtxStatusArt.fehler,
    );
    expect(find.text('Garmin derzeit nicht erreichbar'), findsOneWidget);
    expect(find.textContaining('Garmin-Teilsynchronisation'), findsNothing);
    expect(find.text('4.321'), findsOneWidget);
    expect(find.text('Morning Run'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });

  testWidgets('Serverfehler ohne Endpunktliste zeigt kein Erfolgsymbol', (
    tester,
  ) async {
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
    expect(find.textContaining('Garmin-Sitzung abgelaufen.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });

  testWidgets('Serververlauf lädt ISO-Tage ohne externen Garmin-Abruf', (
    tester,
  ) async {
    final db = await _dbMitBestandswert();
    addTearDown(db.close);
    final backend = _Backend()..mitServerReihe = true;
    addTearDown(backend.api.dispose);
    await _pumpen(tester, db, backend.api);
    backend.anfragen.clear();

    final button = find.text('Serververlauf laden');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    await tester.pumpAndSettle();

    expect(
      backend.anfragen.where(
        (request) =>
            request.method == 'GET' && request.url.path == '/api/garmin/reihe',
      ),
      hasLength(1),
    );
    expect(
      backend.anfragen.where(
        (request) =>
            request.method == 'POST' && request.url.path == '/api/garmin/sync',
      ),
      isEmpty,
    );
    expect(find.textContaining('2 Tage lokal übernommen'), findsOneWidget);
    expect(find.textContaining('kein externer Garmin-Abruf'), findsOneWidget);
    expect(_statusArt(tester, '2 Tage lokal übernommen'), VrtxStatusArt.erfolg);

    final tage = await (db.select(
      db.healthDays,
    )..orderBy([(t) => OrderingTerm.asc(t.tagYmd)])).get();
    expect(tage, hasLength(2));
    expect(tage.last.tagYmd, ymd(DateTime.now()));
    expect(tage.last.schritte, 9000);
    expect(tage.first.schlafDauerS, 23400);
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });

  testWidgets('Serververlauf bleibt bei getrennter Garmin-Verbindung nutzbar', (
    tester,
  ) async {
    final db = await _dbMitBestandswert();
    addTearDown(db.close);
    final backend = _Backend()..mitServerReihe = true;
    addTearDown(backend.api.dispose);
    await _pumpen(
      tester,
      db,
      backend.api,
      einstellungen: const {
        'auth_mode': 'passwort',
        'onboarding_completed': true,
        'display_name': 'Tim Test',
        'garmin_verbunden': false,
        'server_url': 'https://vrtx.test',
      },
    );
    backend.anfragen.clear();

    expect(find.byKey(const Key('garmin_status_panel')), findsNothing);
    expect(find.text('Bei Garmin aktualisieren'), findsNothing);
    final button = find.text('Serververlauf laden');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.textContaining('2 Tage lokal übernommen'), findsOneWidget);
    expect(
      backend.anfragen.where((request) => request.method == 'POST'),
      isEmpty,
    );
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });

  testWidgets('Health-Connect-Provenienz zeigt das Quellen-Label', (
    tester,
  ) async {
    final db = await _dbMitBestandswert(
      syncStatusJson: '{"quellen":{"schritte":"healthConnect"}}',
    );
    addTearDown(db.close);
    final backend = _Backend();
    addTearDown(backend.api.dispose);
    await _pumpen(tester, db, backend.api);

    expect(find.text('Quelle: Health Connect'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });

  testWidgets('Ohne Provenienz wird kein Quellen-Label gezeigt', (
    tester,
  ) async {
    final db = await _dbMitBestandswert();
    addTearDown(db.close);
    final backend = _Backend();
    addTearDown(backend.api.dispose);
    await _pumpen(tester, db, backend.api);

    expect(find.text('Quelle: Health Connect'), findsNothing);
    expect(find.text('Quelle: Garmin'), findsNothing);
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });
}
