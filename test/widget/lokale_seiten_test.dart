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
import 'package:vrtx_tracker/ui/start/start_screen.dart';

import 'test_harness.dart';

Future<AppDb> dbMitLokalenInhalten() async {
  final db = AppDb(NativeDatabase.memory());
  final heute = DateTime.now();
  final datum = ymd(heute);
  final planId = await db.into(db.workoutPlans).insert(
        WorkoutPlansCompanion.insert(name: 'Push/Pull/Beine'),
      );
  await db.into(db.planDays).insert(PlanDaysCompanion.insert(
        planId: planId,
        weekday: heute.weekday,
        label: const Value('Push Tag'),
      ));
  await db.into(db.diaryEntries).insert(DiaryEntriesCompanion.insert(
        clientId: 'lokal-1',
        tagYmd: datum,
        mahlzeit: 'fruehstueck',
        name: 'Haferflocken',
        kcal: 500,
        eiweiss: const Value(20),
      ));
  await db.into(db.cardioActivities).insert(CardioActivitiesCompanion.insert(
        clientId: 'cardio-1',
        typ: 'laufen',
        startedAt: heute.subtract(const Duration(days: 1)),
        dauerS: 1800,
        distanzM: 5000,
      ));
  await db.koerperSpeichern(KoerperLogsCompanion.insert(
    tagYmd: datum,
    gewichtKg: const Value(80),
    wasserMl: const Value(1500),
    updatedAt: heute,
  ));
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
  testWidgets('Start zeigt persönliche lokale Inhalte ohne Garmin',
      (tester) async {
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
    expect(find.text('Ernährung heute'), findsOneWidget);
    expect(find.text('1900 kcal'), findsOneWidget);
    expect(find.text('übrig'), findsOneWidget);
    expect(find.text('500 von 2400 kcal erfasst'), findsOneWidget);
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

  testWidgets(
      'Gesundheit speichert lokale Werte und blendet Garmin vollständig aus',
      (tester) async {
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

    expect(find.text('Gesundheit und Körper'), findsOneWidget);
    expect(find.text('Heute erfassen'), findsOneWidget);
    expect(find.text('Deine Aktivitäten'), findsOneWidget);
    expect(find.text('1 Cardio-Aktivität gespeichert'), findsOneWidget);
    expect(find.text('Garmin Gesundheit'), findsNothing);

    await tester.enterText(find.widgetWithText(TextField, 'Wasser'), '0');
    await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Körperdaten speichern'));
    await tester
        .tap(find.widgetWithText(FilledButton, 'Körperdaten speichern'));
    await tester.pumpAndSettle();

    final eintrag = await (db.select(db.koerperLogs)
          ..where((t) => t.tagYmd.equals(ymd(DateTime.now()))))
        .getSingle();
    expect(eintrag.wasserMl, 0);
    expect(eintrag.gewichtKg, 80);
    expect(find.text('Körperdaten lokal auf diesem Gerät gespeichert.'),
        findsOneWidget);
    expect(anfragen, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    api.dispose();
  });
}
