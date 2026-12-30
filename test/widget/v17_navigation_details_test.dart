import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/einstellungen/einstellungen_screen.dart';
import 'package:vrtx_tracker/ui/gesundheit/gesundheit_screen.dart';
import 'package:vrtx_tracker/ui/shell.dart';

import 'test_harness.dart';

const _einstellungen = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
  'garmin_verbunden': false,
};

Future<AppDb> _db() async {
  final db = AppDb(NativeDatabase.memory());
  final heute = clock.now();
  await db
      .into(db.healthDays)
      .insert(
        HealthDaysCompanion.insert(
          tagYmd: '2026-12-28',
          schritte: const Value(6200),
          distanzM: const Value(4300),
          kcalGesamt: const Value(2450),
          kcalAktiv: const Value(500),
          kcalRuhe: const Value(1950),
          schlafScore: const Value(82),
          schlafDauerS: const Value(25200),
          schlafQualitaet: const Value('Gut'),
          tiefS: const Value(5400),
          leichtS: const Value(14400),
          wachS: const Value(1800),
          schlafHf: const Value(52),
          bbMax: const Value(78),
          hfRuhe: const Value(52),
          hrv: const Value(61),
          aktualisiert: heute,
          datenBis: const Value('2026-12-28T08:00:00Z'),
        ),
      );
  await db
      .into(db.healthDays)
      .insert(
        HealthDaysCompanion.insert(
          tagYmd: '2026-12-27',
          schritte: const Value(5100),
          distanzM: const Value(3600),
          kcalGesamt: const Value(2300),
          kcalAktiv: const Value(450),
          kcalRuhe: const Value(1850),
          aktualisiert: heute.subtract(const Duration(days: 1)),
        ),
      );
  await db
      .into(db.diaryEntries)
      .insert(
        DiaryEntriesCompanion.insert(
          clientId: 'v17-diary',
          tagYmd: '2026-12-28',
          mahlzeit: 'fruehstueck',
          name: 'Haferflocken',
          kcal: 500,
        ),
      );
  return db;
}

Future<void> _pumpen(
  WidgetTester tester,
  Widget home,
  AppDb db,
  ApiClient api,
) async {
  await pumpMitEinstellungen(
    tester,
    home,
    einstellungen: _einstellungen,
    overrides: [
      dbProvider.overrideWithValue(db),
      apiClientProvider.overrideWithValue(api),
    ],
    groesse: const Size(375, 812),
  );
}

Future<void> _aufraeumen(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 20));
}

void main() {
  testWidgets('Dashboard und Ernährung teilen Garmin-Verbrauch und Budget', (
    tester,
  ) async {
    await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 9)), () async {
      final db = await _db();
      addTearDown(db.close);
      final anfragen = <http.Request>[];
      final api = mockApi([], anfragen);
      addTearDown(api.dispose);
      await _pumpen(tester, const AppShell(), db, api);

      expect(
        tester.widgetList<NavigationDestination>(
          find.byType(NavigationDestination),
        ),
        hasLength(5),
      );
      expect(find.text('Garmin Tagesdaten'), findsOneWidget);
      expect(find.text('Garmin-Gesamtverbrauch'), findsNothing);
      expect(find.text('2.450 kcal'), findsNWidgets(2));
      expect(
        find.descendant(
          of: find.byKey(const Key('dashboard_garmin_gesamt_oben')),
          matching: find.text('2.450 kcal'),
        ),
        findsOneWidget,
      );
      expect(find.text('Garmin gesamt'), findsOneWidget);
      expect(
        find.text('500 von 2400 kcal erfasst  |  1900 kcal übrig'),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(const Key('dashboard_garmin_kalorien')),
      );
      await tester.tap(find.byKey(const Key('dashboard_garmin_kalorien')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('garmin_detail_page')), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Aktivanteil'), findsOneWidget);
      expect(find.text('Ruheanteil'), findsOneWidget);
      expect(find.text('Verlauf'), findsOneWidget);
      expect(find.text('Historie'), findsOneWidget);
      expect(find.text('28.12.2026'), findsOneWidget);
      expect(find.text('27.12.2026'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Essen'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Garmin-Gesamtverbrauch'), findsOneWidget);
      expect(find.text('2.450 kcal'), findsOneWidget);
      expect(find.text('500 / 2400 kcal'), findsOneWidget);
      expect(find.text('Essensbudget: 1900 kcal übrig'), findsOneWidget);
      final supplemente = find.text('Supplemente');
      await tester.scrollUntilVisible(
        supplemente,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(supplemente, findsOneWidget);
      expect(find.text('Noch keine Supplemente'), findsOneWidget);
      expect(anfragen, isEmpty);
      await _aufraeumen(tester);
    });
  });

  testWidgets(
    'Dashboard unterscheidet echten Garmin-Nullwert von fehlenden Daten',
    (tester) async {
      await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 9)), () async {
        final db = await _db();
        addTearDown(db.close);
        await (db.update(
          db.healthDays,
        )..where((t) => t.tagYmd.equals('2026-12-28'))).write(
          const HealthDaysCompanion(
            kcalGesamt: Value(0),
            kcalAktiv: Value(0),
            kcalRuhe: Value(0),
          ),
        );
        final anfragen = <http.Request>[];
        final api = mockApi([], anfragen);
        addTearDown(api.dispose);
        await _pumpen(tester, const AppShell(), db, api);

        final oben = find.byKey(const Key('dashboard_garmin_gesamt_oben'));
        expect(
          find.descendant(of: oben, matching: find.text('0 kcal')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: oben, matching: find.text('Garmin gesamt')),
          findsOneWidget,
        );
        expect(find.text('Keine Angabe'), findsNothing);
        expect(find.text('Garmin-Wert fehlt'), findsNothing);
        expect(tester.takeException(), isNull);
        await _aufraeumen(tester);
      });
    },
  );

  testWidgets(
    'Vital führt zugehörige Werte ohne Duplikate in Vollbilddetails',
    (tester) async {
      await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 9)), () async {
        final db = await _db();
        addTearDown(db.close);
        final anfragen = <http.Request>[];
        final api = mockApi([], anfragen);
        addTearDown(api.dispose);
        await _pumpen(tester, const GesundheitScreen(), db, api);

        await tester.ensureVisible(find.text('6.200'));
        await tester.tap(find.text('6.200'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('garmin_detail_page')), findsOneWidget);
        expect(find.text('Zugehörige Werte'), findsOneWidget);
        expect(find.text('Distanz'), findsOneWidget);
        expect(find.text('Aktivkalorien'), findsOneWidget);
        expect(find.text('4,30 km'), findsOneWidget);
        expect(find.text('500 kcal'), findsOneWidget);
        expect(find.byType(BottomSheet), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        await _aufraeumen(tester);
      });
    },
  );

  testWidgets('Schlafdetails zeigen Phasen und fehlende Werte ohne Duplikate', (
    tester,
  ) async {
    await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 9)), () async {
      final db = await _db();
      addTearDown(db.close);
      final anfragen = <http.Request>[];
      final api = mockApi([], anfragen);
      addTearDown(api.dispose);
      await _pumpen(tester, const GesundheitScreen(), db, api);

      final schlaf = find.text('Schlaf');
      await tester.ensureVisible(schlaf);
      await tester.tap(schlaf);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('garmin_detail_page')), findsOneWidget);
      expect(find.byKey(const Key('schlaf_dauer_hauptwert')), findsOneWidget);
      expect(find.text('7 h 00 min'), findsOneWidget);
      expect(find.text('82 / 100'), findsOneWidget);
      expect(find.text('Qualität: Gut'), findsOneWidget);
      expect(find.text('Tiefschlaf: 90 min'), findsOneWidget);
      expect(find.text('Leichtschlaf: 240 min'), findsOneWidget);
      expect(find.text('REM-Schlaf: Nicht gespeichert'), findsOneWidget);
      expect(find.text('Wachzeit: 30 min'), findsOneWidget);
      expect(find.text('Herzfrequenz: 52,0 bpm'), findsOneWidget);
      expect(find.text('Zugehörige Werte'), findsNothing);
      expect(find.text('Verlauf'), findsOneWidget);
      expect(find.text('Historie'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(anfragen, isEmpty);
      await _aufraeumen(tester);
    });
  });

  testWidgets('Cardio behält den zentralen Einstellungen-Zugang', (
    tester,
  ) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final anfragen = <http.Request>[];
    final api = mockApi([], anfragen);
    addTearDown(api.dispose);
    await _pumpen(tester, const AppShell(), db, api);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Training'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cardio'));
    await tester.pumpAndSettle();

    expect(find.text('Neue Einheit'), findsOneWidget);
    expect(find.byKey(const Key('einstellungen_action')), findsOneWidget);
    await tester.tap(find.byKey(const Key('einstellungen_action')));
    await tester.pumpAndSettle();
    expect(find.byType(EinstellungenScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });

  testWidgets('Einstellungen öffnen als Vollbildroute über fünf Hauptreiter', (
    tester,
  ) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final anfragen = <http.Request>[];
    final api = mockApi([], anfragen);
    addTearDown(api.dispose);
    await _pumpen(tester, const AppShell(), db, api);

    expect(find.byKey(const Key('einstellungen_action')), findsOneWidget);
    await tester.tap(find.byKey(const Key('einstellungen_action')));
    await tester.pumpAndSettle();
    expect(find.byType(EinstellungenScreen), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(AppShell), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });
}
