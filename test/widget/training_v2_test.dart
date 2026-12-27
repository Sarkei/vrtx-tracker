import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/core/util.dart';
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/training/aktive_trainingsleiste.dart';
import 'package:vrtx_tracker/ui/training/session_screen.dart';
import 'package:vrtx_tracker/ui/training/training_hub_screen.dart';

import 'test_harness.dart';

const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
};

AppDb _neueDb() => AppDb(DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ));

Widget _sessionStarter(SessionScreen session) {
  return Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: FilledButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => session),
          ),
          child: const Text('Session öffnen'),
        ),
      ),
    ),
  );
}

Future<void> _warteAuf(
  WidgetTester tester,
  Finder finder, {
  int schritte = 30,
}) async {
  for (var i = 0; i < schritte; i += 1) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(finder, findsOneWidget);
}

Future<void> _sessionOeffnen(WidgetTester tester) async {
  await tester.tap(find.text('Session öffnen'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await _warteAuf(
    tester,
    find.widgetWithText(FilledButton, 'Einheit abschließen'),
  );
}

Future<void> _aufraeumen(WidgetTester tester, ApiClient api) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 20));
  api.dispose();
}

void main() {
  testWidgets('Manueller Plan wird nicht adaptiv angelegt', (tester) async {
    final db = _neueDb();
    addTearDown(db.close);
    final api = mockApi([], <http.Request>[]);
    await pumpMitEinstellungen(
      tester,
      const TrainingHubScreen(),
      einstellungen: _lokal,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
      ],
      groesse: const Size(390, 844),
    );

    final anlegen = find.text('Ersten manuellen Plan anlegen');
    await tester.scrollUntilVisible(
      anlegen,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(anlegen);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Push/Pull/Beine');
    await tester.tap(find.widgetWithText(FilledButton, 'Anlegen'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 350));

    final plan = await db.select(db.workoutPlans).getSingle();
    expect(plan.name, 'Push/Pull/Beine');
    expect(plan.adaptive, isFalse);
    expect(find.text('Push/Pull/Beine'), findsOneWidget);
    expect(find.text('Wochentag hinzufügen'), findsOneWidget);
    await _aufraeumen(tester, api);
  });

  testWidgets(
      'Adaptiver Planstart reduziert Sätze, Last und Pausen nach Schlafmangel',
      (tester) async {
    final db = _neueDb();
    addTearDown(db.close);
    final planId = await db.into(db.workoutPlans).insert(
          WorkoutPlansCompanion.insert(name: 'Adaptivplan'),
        );
    final tagId = await db.into(db.planDays).insert(PlanDaysCompanion.insert(
          planId: planId,
          weekday: DateTime.now().weekday,
          label: const Value('Kraft'),
        ));
    await db.into(db.planExercises).insert(PlanExercisesCompanion.insert(
          dayId: tagId,
          name: 'Bankdrücken',
          sortIndex: 0,
          sets: const Value(4),
          reps: const Value(8),
          weightKg: const Value(50),
          restSec: const Value(90),
        ));
    await db.into(db.healthDays).insert(HealthDaysCompanion.insert(
          tagYmd: ymd(DateTime.now()),
          schlafDauerS: const Value(4 * 3600),
          aktualisiert: DateTime.now(),
        ));
    final tag = await (db.select(db.planDays)..where((t) => t.id.equals(tagId)))
        .getSingle();
    final api = mockApi([], <http.Request>[]);
    await pumpMitEinstellungen(
      tester,
      _sessionStarter(SessionScreen(planId: planId, tag: tag)),
      einstellungen: _lokal,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
      ],
      groesse: const Size(390, 844),
    );
    await _sessionOeffnen(tester);

    final saetze = await db.select(db.sessionSets).get();
    expect(saetze, hasLength(2));
    expect(saetze.every((s) => s.restSec == 180), isTrue);
    expect(saetze.every((s) => s.weightKg == 45), isTrue);
    expect(find.textContaining('Deutlich reduzieren'), findsOneWidget);
    await _aufraeumen(tester, api);
  });

  testWidgets(
      'Sofortiges Abschließen flusht offene Satzänderungen vor dem Feedback',
      (tester) async {
    final db = _neueDb();
    addTearDown(db.close);
    final templateId = await db.into(db.workoutTemplates).insert(
          WorkoutTemplatesCompanion.insert(
              clientId: 'template-1', name: 'Drücken'),
        );
    await db
        .into(db.templateExercises)
        .insert(TemplateExercisesCompanion.insert(
          templateId: templateId,
          name: 'Bankdrücken',
          sortIndex: 0,
          targetSets: const Value(1),
          restSec: const Value(0),
        ));
    final api = mockApi([], <http.Request>[]);
    await pumpMitEinstellungen(
      tester,
      _sessionStarter(SessionScreen(templateId: templateId)),
      einstellungen: _lokal,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
      ],
      groesse: const Size(390, 844),
    );
    await _sessionOeffnen(tester);

    await tester.enterText(find.widgetWithText(TextField, 'kg'), '82.5');
    await tester.tap(find.byType(Checkbox).first);
    await tester.tap(find.widgetWithText(FilledButton, 'Einheit abschließen'));
    await _warteAuf(tester, find.text('Wie war die Einheit?'), schritte: 20);

    final satz = await db.select(db.sessionSets).getSingle();
    expect(satz.done, isTrue);
    expect(satz.weightKg, 82.5);
    await tester.tap(find.widgetWithText(FilledButton, 'Auswerten'));
    await _warteAuf(tester, find.text('Verstanden'), schritte: 20);
    expect(
        (await db.select(db.workoutSessions).getSingle()).endedAt, isNotNull);
    await tester.tap(find.text('Verstanden'));
    await tester.pump(const Duration(milliseconds: 300));
    await _aufraeumen(tester, api);
  });

  testWidgets(
      'Globale Trainingsleiste setzt bestehende Session ohne Duplikat fort',
      (tester) async {
    final db = _neueDb();
    addTearDown(db.close);
    final sessionId = await db
        .into(db.workoutSessions)
        .insert(WorkoutSessionsCompanion.insert(
          clientId: 'session-1',
          name: 'Bestehende Einheit',
          startedAt: DateTime.now().subtract(const Duration(minutes: 5)),
        ));
    await db.into(db.sessionSets).insert(SessionSetsCompanion.insert(
          sessionId: sessionId,
          clientId: const Value('set-1'),
          exercise: 'Bankdrücken',
          setNr: 1,
          reps: const Value(10),
        ));
    final api = mockApi([], <http.Request>[]);
    await pumpMitEinstellungen(
      tester,
      const Scaffold(
        body: Column(
          children: [
            Expanded(child: TrainingHubScreen()),
            AktiveTrainingsleiste(),
          ],
        ),
      ),
      einstellungen: _lokal,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
      ],
      groesse: const Size(390, 844),
    );

    expect(find.text('Training fortsetzen'), findsOneWidget);
    expect(find.text('Fortsetzen'), findsOneWidget);
    await tester.tap(find.text('Fortsetzen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await _warteAuf(
      tester,
      find.widgetWithText(FilledButton, 'Einheit abschließen'),
    );

    expect(await db.select(db.workoutSessions).get(), hasLength(1));
    expect(await db.select(db.sessionSets).get(), hasLength(1));
    expect(
      find.descendant(
        of: find.byType(SessionScreen),
        matching: find.text('Bestehende Einheit'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byType(BackButton));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Fortsetzen'), findsOneWidget);
    expect(await db.select(db.workoutSessions).get(), hasLength(1));
    await _aufraeumen(tester, api);
  });
}
