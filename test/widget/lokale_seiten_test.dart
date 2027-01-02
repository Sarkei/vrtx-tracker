import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/core/util.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/gesundheit/gesundheit_screen.dart';
import 'package:vrtx_tracker/ui/shell.dart';
import 'package:vrtx_tracker/ui/start/start_screen.dart';

import 'test_harness.dart';

Future<AppDb> dbMitLokalenInhalten() async {
  final db = AppDb(NativeDatabase.memory());
  final heute = DateTime.now();
  final datum = ymd(heute);
  final planId = await db
      .into(db.workoutPlans)
      .insert(WorkoutPlansCompanion.insert(name: 'Push/Pull/Beine'));
  await db
      .into(db.planDays)
      .insert(
        PlanDaysCompanion.insert(
          planId: planId,
          weekday: heute.weekday,
          label: const Value('Push Tag'),
        ),
      );
  await db
      .into(db.diaryEntries)
      .insert(
        DiaryEntriesCompanion.insert(
          clientId: 'lokal-1',
          tagYmd: datum,
          mahlzeit: 'fruehstueck',
          name: 'Haferflocken',
          kcal: 500,
          eiweiss: const Value(20),
        ),
      );
  await db
      .into(db.cardioActivities)
      .insert(
        CardioActivitiesCompanion.insert(
          clientId: 'cardio-1',
          typ: 'laufen',
          startedAt: heute.subtract(const Duration(days: 1)),
          dauerS: 1800,
          distanzM: 5000,
        ),
      );
  await db.koerperSpeichern(
    KoerperLogsCompanion.insert(
      tagYmd: datum,
      gewichtKg: const Value(80),
      wasserMl: const Value(1500),
      updatedAt: heute,
    ),
  );
  return db;
}

const lokaleEinstellungen = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
  'gewicht_kg': 80.0,
  'groesse_cm': 180.0,
  'alter': 30,
};

void main() {
  test('Zahlenformat nutzt deutsche Trennzeichen', () {
    expect(ganzzahlText(6200), '6.200');
    expect(ganzzahlText(-12345), '-12.345');
    expect(dezimalText(4.3, 2), '4,30');
    expect(dezimalText(12345.6, 1), '12.345,6');
  });

  testWidgets('Start zeigt persönliche lokale Inhalte ohne Garmin', (
    tester,
  ) async {
    final db = await dbMitLokalenInhalten();
    addTearDown(db.close);
    final anfragen = <http.Request>[];
    final api = mockApi([], anfragen);
    await pumpMitEinstellungen(
      tester,
      const StartScreen(),
      einstellungen: lokaleEinstellungen,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
      ],
      groesse: const Size(360, 800),
    );

    expect(find.textContaining('Tim Test'), findsOneWidget);
    expect(find.text('Push/Pull/Beine'), findsOneWidget);
    expect(find.byKey(const Key('kalorien_ring_karte')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('kalorien_ring_karte')),
        matching: find.text('–'),
      ),
      findsOneWidget,
    );
    expect(
      find.text('500 von 2400 kcal erfasst  |  1900 kcal übrig'),
      findsNothing,
    );
    expect(find.textContaining('kcal übrig'), findsNothing);
    expect(find.text('Keine Angabe'), findsNothing);
    expect(find.text('Garmin-Wert fehlt'), findsNothing);
    expect(find.text('Körper und Wasser'), findsOneWidget);
    expect(find.text('1500 ml'), findsOneWidget);
    expect(find.text('Garmin Tagesdaten'), findsNothing);
    expect(find.text('Garmin nicht verbunden'), findsNothing);
    expect(anfragen, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    api.dispose();
  });

  testWidgets('Vital speichert lokale Werte in einklappbarer Erfassung', (
    tester,
  ) async {
    final db = await dbMitLokalenInhalten();
    addTearDown(db.close);
    final anfragen = <http.Request>[];
    final api = mockApi([], anfragen);
    await pumpMitEinstellungen(
      tester,
      const GesundheitScreen(),
      einstellungen: lokaleEinstellungen,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
      ],
      groesse: const Size(360, 800),
    );

    expect(find.text('Vital'), findsOneWidget);
    expect(find.text('Eigene Messungen'), findsOneWidget);
    expect(find.text('Körperdaten erfassen'), findsOneWidget);
    expect(find.text('1 Cardio-Aktivität gespeichert'), findsNothing);
    expect(find.text('Garmin'), findsNothing);
    expect(find.widgetWithText(TextField, 'Wasser'), findsNothing);

    final expansion = find.text('Körperdaten erfassen');
    await tester.ensureVisible(expansion);
    await tester.tap(expansion);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Wasser'), '0');
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Körperdaten speichern'),
    );
    await tester.tap(
      find.widgetWithText(FilledButton, 'Körperdaten speichern'),
    );
    await tester.pumpAndSettle();

    final eintrag = await (db.select(
      db.koerperLogs,
    )..where((t) => t.tagYmd.equals(ymd(DateTime.now())))).getSingle();
    expect(eintrag.wasserMl, 0);
    expect(eintrag.gewichtKg, 80);
    expect(
      find.text('Körperdaten lokal auf diesem Gerät gespeichert.'),
      findsOneWidget,
    );
    expect(anfragen, isEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    api.dispose();
  });

  for (final breite in [320, 375]) {
    testWidgets(
      'Schmale Navigation bei $breite px bleibt getrennt und navigiert',
      (tester) async {
        final db = await dbMitLokalenInhalten();
        addTearDown(db.close);
        final anfragen = <http.Request>[];
        final api = mockApi([], anfragen);
        addTearDown(api.dispose);
        await pumpMitEinstellungen(
          tester,
          const AppShell(),
          einstellungen: lokaleEinstellungen,
          overrides: [
            dbProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(api),
          ],
          groesse: Size(breite.toDouble(), 800),
        );

        final navigation = find.byType(NavigationBar);
        final statistiken = find.descendant(
          of: navigation,
          matching: find.text('Statistiken'),
        );
        final vital = find.descendant(
          of: navigation,
          matching: find.text('Vital'),
        );
        expect(statistiken, findsOneWidget);
        expect(vital, findsOneWidget);
        expect(
          find.descendant(of: navigation, matching: find.text('Werte')),
          findsNothing,
        );
        expect(
          find.descendant(of: navigation, matching: find.text('Gesundheit')),
          findsNothing,
        );
        expect(
          tester.getRect(vital).right <= tester.getRect(statistiken).left,
          isTrue,
        );

        await tester.tap(statistiken);
        await tester.pumpAndSettle();
        expect(find.text('Statistiken'), findsWidgets);
        await tester.tap(vital);
        await tester.pumpAndSettle();
        expect(find.text('Vital'), findsWidgets);
        expect(tester.takeException(), isNull);
        expect(anfragen, isEmpty);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
      },
    );
  }

  testWidgets('Navigation ab 420 px nutzt volle und getrennte Titel', (
    tester,
  ) async {
    final db = await dbMitLokalenInhalten();
    addTearDown(db.close);
    final anfragen = <http.Request>[];
    final api = mockApi([], anfragen);
    addTearDown(api.dispose);
    await pumpMitEinstellungen(
      tester,
      const AppShell(),
      einstellungen: lokaleEinstellungen,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
      ],
      groesse: const Size(420, 900),
    );

    final navigation = find.byType(NavigationBar);
    final statistiken = find.descendant(
      of: navigation,
      matching: find.text('Statistiken'),
    );
    final vital = find.descendant(of: navigation, matching: find.text('Vital'));
    expect(statistiken, findsOneWidget);
    expect(vital, findsOneWidget);
    expect(
      tester.getRect(vital).right <= tester.getRect(statistiken).left,
      isTrue,
    );
    expect(tester.takeException(), isNull);
    expect(anfragen, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
  });
}
