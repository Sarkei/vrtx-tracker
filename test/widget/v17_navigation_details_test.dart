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
      expect(find.text('Garmin-Gesamtverbrauch'), findsOneWidget);
      expect(find.text('2.450 kcal'), findsNWidgets(2));
      expect(find.text('1900 kcal'), findsOneWidget);
      expect(find.text('500 von 2400 kcal erfasst'), findsOneWidget);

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
