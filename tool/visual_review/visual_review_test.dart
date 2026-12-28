import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/core/util.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/auth/anmeldung_screen.dart';
import 'package:vrtx_tracker/ui/onboarding/onboarding_screen.dart';
import 'package:vrtx_tracker/ui/shell.dart';

import '../../test/widget/test_harness.dart';

const _breiten = [375, 768, 1024, 1440];
const _seiten = [
  'anmeldung',
  'onboarding',
  'start',
  'auswertung',
  'gesundheit',
  'training',
  'cardio',
  'ernaehrung',
  'einstellungen',
];

const _navigation = {
  'start': (0, 'Dashboard'),
  'training': (1, 'Training'),
  'cardio': (1, 'Training'),
  'ernaehrung': (2, 'Ernährung'),
  'auswertung': (3, 'Auswertung'),
  'gesundheit': (4, 'Gesundheit'),
  'einstellungen': (5, 'Mehr'),
};

String _navigationsLabel(String titel, int breite) {
  if (breite >= 420) return titel;
  return switch (titel) {
    'Dashboard' => 'Start',
    'Ernährung' => 'Essen',
    'Auswertung' => 'Werte',
    'Gesundheit' => 'Vital',
    _ => titel,
  };
}

const _lokalAbgeschlossen = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'onboarding_version': 1,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
  'gewicht_kg': 80.0,
  'groesse_cm': 180.0,
  'alter': 30,
  'training_days': 3,
  'training_level': 'erfahren',
  'ziel': 'muskelaufbau',
};

Widget _screen(String name) => switch (name) {
  'anmeldung' => const AnmeldungScreen(),
  'onboarding' => const OnboardingScreen(),
  _ => const AppShell(),
};

Map<String, Object> _einstellungen(String name) {
  if (name == 'anmeldung') return {};
  if (name == 'onboarding') {
    return {
      'auth_mode': 'lokal',
      'onboarding_completed': false,
      'display_name': '',
    };
  }
  return _lokalAbgeschlossen;
}

Future<AppDb> _dbMitInhalten() async {
  final db = AppDb(NativeDatabase.memory());
  final heute = clock.now();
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
          clientId: 'visual-1',
          tagYmd: datum,
          mahlzeit: 'fruehstueck',
          name: 'Haferflocken mit Beeren',
          gramm: const Value(80),
          kcal: 296,
          eiweiss: const Value(10),
          kohlenhydrate: const Value(48),
          fett: const Value(6),
        ),
      );
  await db
      .into(db.cardioActivities)
      .insert(
        CardioActivitiesCompanion.insert(
          clientId: 'visual-cardio-1',
          typ: 'laufen',
          startedAt: heute.subtract(const Duration(days: 1)),
          dauerS: 1800,
          distanzM: 5000,
          kcal: const Value(320),
        ),
      );
  await db.lebensmittelSpeichern(
    name: 'Haferflocken',
    kcal100: 370,
    portionG: 40,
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

Future<AppDb> _dbMitAuswertungInhalten() async {
  final db = await _dbMitInhalten();
  final heute = clock.now();
  for (var i = 9; i >= 0; i--) {
    final tag = heute.subtract(Duration(days: i));
    await db
        .into(db.healthDays)
        .insert(
          HealthDaysCompanion.insert(
            tagYmd: ymd(tag),
            schritte: Value(6200 + i * 370),
            distanzM: Value(4300 + i * 220),
            kcalGesamt: Value(2180 + i * 35),
            kcalAktiv: Value(420 + i * 18),
            hfRuhe: Value(50 + i % 5),
            hrv: Value(62 + i % 4),
            stressAvg: Value(24 + i % 6),
            bbMax: Value(78 + i % 9),
            spo2: const Value(96.5),
            atem: const Value(14.5),
            vo2max: const Value(47.5),
            schlafDauerS: Value(25200 + i * 270),
            schlafScore: Value(78 + i % 7),
            tiefS: Value(5400 + i * 60),
            leichtS: Value(13200 + i * 120),
            remS: Value(5400 + i * 90),
            wachS: const Value(1200),
            aktualisiert: tag,
          ),
        );
  }
  await db
      .into(db.exercises)
      .insert(
        ExercisesCompanion.insert(
          name: 'Bankdrücken',
          muscleGroup: 'Brust',
          equipment: 'Langhantel',
        ),
      );
  final sessionId = await db
      .into(db.workoutSessions)
      .insert(
        WorkoutSessionsCompanion.insert(
          clientId: 'visual-session-1',
          name: 'Push Tag',
          startedAt: heute.subtract(const Duration(days: 2, hours: 2)),
          endedAt: Value(heute.subtract(const Duration(days: 2, hours: 1))),
        ),
      );
  await db
      .into(db.sessionSets)
      .insert(
        SessionSetsCompanion.insert(
          sessionId: sessionId,
          clientId: const Value('visual-set-1'),
          exercise: 'Bankdrücken',
          setNr: 1,
          reps: const Value(10),
          done: const Value(true),
        ),
      );
  return db;
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('IBMPlexSans');
    for (final datei in [
      'IBMPlexSans-Regular.ttf',
      'IBMPlexSans-Medium.ttf',
      'IBMPlexSans-SemiBold.ttf',
      'IBMPlexSans-Bold.ttf',
    ]) {
      loader.addFont(rootBundle.load('assets/fonts/$datei'));
    }
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  for (final name in _seiten) {
    for (final breite in _breiten) {
      for (final dunkel in [false, true]) {
        final theme = dunkel ? 'dunkel' : 'hell';
        testWidgets('${name}_${breite}_$theme', (tester) async {
          await withClock(Clock.fixed(DateTime.utc(2026, 12, 27, 9)), () async {
            final db = name == 'auswertung' || name == 'gesundheit'
                ? await _dbMitAuswertungInhalten()
                : await _dbMitInhalten();
            addTearDown(db.close);
            final anfragen = <http.Request>[];
            final api = mockApi([], anfragen);
            addTearDown(api.dispose);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.reset);

            await pumpMitEinstellungen(
              tester,
              _screen(name),
              einstellungen: _einstellungen(name),
              overrides: [
                dbProvider.overrideWithValue(db),
                apiClientProvider.overrideWithValue(api),
              ],
              dunkel: dunkel,
              groesse: Size(
                breite.toDouble(),
                breite == 375
                    ? 812
                    : breite == 768
                    ? 1024
                    : 900,
              ),
            );
            await tester.pump(const Duration(milliseconds: 350));
            await tester.pumpAndSettle();

            final ziel = _navigation[name];
            if (ziel != null) {
              final appShell = find.byType(AppShell);
              expect(tester.getSize(appShell).width, breite.toDouble());
              if (breite >= 900) {
                final icons = find.descendant(
                  of: find.byType(NavigationRail),
                  matching: find.byType(Icon),
                );
                expect(icons, findsNWidgets(6));
                await tester.tap(icons.at(ziel.$1));
              } else {
                await tester.tap(
                  find.descendant(
                    of: find.byType(NavigationBar),
                    matching: find.text(_navigationsLabel(ziel.$2, breite)),
                  ),
                );
              }
              await tester.pump(const Duration(milliseconds: 250));
              await tester.pumpAndSettle();
              if (name == 'cardio') {
                await tester.tap(find.text('Cardio'));
                await tester.pumpAndSettle();
              }
            }

            await expectLater(
              find.byType(Scaffold).first,
              matchesGoldenFile('goldens/${name}_${breite}_$theme.png'),
            );
            expect(anfragen, isEmpty);

            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 20));
          });
        });
      }
    }
  }
  for (final name in ['gesundheit', 'auswertung']) {
    for (final dunkel in [false, true]) {
      final theme = dunkel ? 'dunkel' : 'hell';
      testWidgets('${name}_details_320_$theme', (tester) async {
        await withClock(Clock.fixed(DateTime.utc(2026, 12, 27, 9)), () async {
          final db = await _dbMitAuswertungInhalten();
          addTearDown(db.close);
          final anfragen = <http.Request>[];
          final api = mockApi([], anfragen);
          addTearDown(api.dispose);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          await pumpMitEinstellungen(
            tester,
            const AppShell(),
            einstellungen: _lokalAbgeschlossen,
            overrides: [
              dbProvider.overrideWithValue(db),
              apiClientProvider.overrideWithValue(api),
            ],
            dunkel: dunkel,
            groesse: const Size(320, 800),
          );
          final ziel = _navigation[name]!;
          final navigationsLabel = _navigationsLabel(ziel.$2, 320);
          await tester.tap(
            find.descendant(
              of: find.byType(NavigationBar),
              matching: find.text(navigationsLabel),
            ),
          );
          await tester.pumpAndSettle();
          final zielText = name == 'gesundheit'
              ? 'Alle Gesundheitswerte'
              : 'Ø Schritte/Tag';
          await tester.ensureVisible(find.text(zielText));
          await tester.tap(find.text(zielText));
          await tester.pumpAndSettle();
          final sheet = find.byKey(const Key('vrtx_detail_sheet'));
          expect(sheet, findsOneWidget);
          expect(tester.takeException(), isNull);
          await expectLater(
            sheet,
            matchesGoldenFile('goldens/${name}_details_320_$theme.png'),
          );
          expect(anfragen, isEmpty);
          await tester.ensureVisible(find.text('Schließen'));
          await tester.tap(find.text('Schließen'));
          await tester.pumpAndSettle();
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 20));
        });
      });
    }
  }
}
