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
import 'package:vrtx_tracker/ui/common.dart';
import 'package:vrtx_tracker/ui/ernaehrung/hinzufuegen_screen.dart';
import 'package:vrtx_tracker/ui/training/training_hub_screen.dart';
import 'package:vrtx_tracker/ui/einstellungen/einstellungen_screen.dart';
import 'package:vrtx_tracker/ui/onboarding/onboarding_screen.dart';
import 'package:vrtx_tracker/ui/shell.dart';

import '../../test/widget/test_harness.dart';

const _breiten = [320, 375, 768, 1024, 1440];
const _seiten = [
  'anmeldung',
  'onboarding',
  'start',
  'training',
  'cardio',
  'ernaehrung',
  'vital',
  'statistiken',
  'einstellungen',
];

const _navigation = {
  'start': (0, 'Start'),
  'training': (1, 'Training'),
  'cardio': (1, 'Training'),
  'ernaehrung': (2, 'Ernährung'),
  'vital': (3, 'Vital'),
  'statistiken': (4, 'Statistiken'),
};

String _navigationsLabel(String titel, int breite) {
  if (breite >= 420) return titel;
  return switch (titel) {
    'Ernährung' => 'Essen',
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
  for (var i = 89; i >= 0; i--) {
    final tag = heute.subtract(Duration(days: i));
    await db.koerperSpeichern(
      KoerperLogsCompanion.insert(
        tagYmd: ymd(tag),
        gewichtKg: Value(80 + i * 0.025 + (i % 4) * 0.12),
        wasserMl: Value(i == 0 ? 1500 : 1200 + (i % 5) * 150),
        updatedAt: tag,
      ),
    );
  }
  return db;
}

Future<AppDb> _dbMitTrainingsInhalten() async {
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
  for (var i = 11; i >= 0; i--) {
    final tag = heute.subtract(Duration(days: i * 3 + 1));
    final start = DateTime(tag.year, tag.month, tag.day, 17);
    final sessionId = await db
        .into(db.workoutSessions)
        .insert(
          WorkoutSessionsCompanion.insert(
            clientId: 'visual-session-$i',
            name: i.isEven ? 'Push Tag' : 'Pull Tag',
            startedAt: start,
            endedAt: Value(start.add(Duration(minutes: 42 + i * 2))),
          ),
        );
    const uebungen = ['Bankdrücken', 'Kniebeugen', 'Rudern'];
    for (var u = 0; u < uebungen.length; u++) {
      for (var satz = 1; satz <= 2; satz++) {
        await db
            .into(db.sessionSets)
            .insert(
              SessionSetsCompanion.insert(
                sessionId: sessionId,
                clientId: Value('visual-set-$i-$u-$satz'),
                exercise: uebungen[u],
                setNr: satz,
                reps: Value(8 + (i + satz) % 4),
                weightKg: Value(42.5 + i * 1.5 + u * 10 + satz * 2.5),
                rpe: const Value(8),
                restSec: const Value(90),
                done: const Value(true),
              ),
            );
      }
    }
    if (i == 0) {
      for (final (index, gewicht, erledigt) in [
        (0, 100.0, false),
        (1, 0.0, true),
        (2, -5.0, true),
      ]) {
        await db
            .into(db.sessionSets)
            .insert(
              SessionSetsCompanion.insert(
                sessionId: sessionId,
                clientId: Value('visual-invalid-$index'),
                exercise: 'Bankdrücken',
                setNr: 10 + index,
                reps: const Value(10),
                weightKg: Value(gewicht),
                done: Value(erledigt),
              ),
            );
      }
    }
  }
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
            final db =
                name == 'statistiken' ||
                    name == 'vital' ||
                    name == 'start' ||
                    name == 'ernaehrung'
                ? await _dbMitTrainingsInhalten()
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
            final appShell = find.byType(AppShell);
            if (name == 'anmeldung' || name == 'onboarding') {
              expect(appShell, findsNothing);
            } else {
              expect(tester.getSize(appShell).width, breite.toDouble());
            }
            if (name == 'einstellungen') {
              await tester.tap(
                find.byKey(
                  Key(
                    breite >= 900
                        ? 'rail_einstellungen_action'
                        : 'einstellungen_action',
                  ),
                ),
              );
              await tester.pumpAndSettle();
            } else if (ziel != null) {
              if (breite >= 900) {
                final rail = find.byType(NavigationRail);
                final icons = find.descendant(
                  of: rail,
                  matching: find.byType(Icon),
                );
                expect(icons, findsNWidgets(6));
                await tester.tap(
                  find.descendant(of: rail, matching: find.text(ziel.$2)),
                );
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
  for (final detail in [
    for (final name in ['vital', 'statistiken'])
      for (final breite in _breiten) (name, breite),
  ]) {
    final name = detail.$1;
    final breite = detail.$2;
    for (final dunkel in [false, true]) {
      final theme = dunkel ? 'dunkel' : 'hell';
      testWidgets('${name}_details_${breite}_$theme', (tester) async {
        await withClock(Clock.fixed(DateTime.utc(2026, 12, 27, 9)), () async {
          final db = await _dbMitTrainingsInhalten();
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
            groesse: Size(
              breite.toDouble(),
              breite == 320
                  ? 800
                  : breite == 375
                  ? 812
                  : breite == 768
                  ? 1024
                  : 900,
            ),
          );
          final ziel = _navigation[name]!;
          final navigationsLabel = _navigationsLabel(ziel.$2, breite);
          if (breite >= 900) {
            await tester.tap(
              find.descendant(
                of: find.byType(NavigationRail),
                matching: find.text(ziel.$2),
              ),
            );
          } else {
            await tester.tap(
              find.descendant(
                of: find.byType(NavigationBar),
                matching: find.text(navigationsLabel),
              ),
            );
          }
          await tester.pumpAndSettle();
          final zielText = name == 'vital'
              ? 'Schritte'
              : 'Einheiten im Zeitraum';
          final zielFinder = name == 'vital'
              ? find.text(zielText).first
              : find.textContaining(zielText).first;
          await tester.ensureVisible(zielFinder);
          await tester.tap(zielFinder);
          await tester.pumpAndSettle();
          final detailKey = name == 'vital'
              ? const Key('garmin_detail_page')
              : const Key('vrtx_detail_page');
          final detail = find.byKey(detailKey);
          expect(detail, findsOneWidget);
          expect(find.byType(BottomSheet), findsNothing);
          expect(tester.takeException(), isNull);
          await expectLater(
            detail,
            matchesGoldenFile('goldens/${name}_details_${breite}_$theme.png'),
          );
          expect(anfragen, isEmpty);
          await tester.tap(find.byType(BackButton));
          await tester.pumpAndSettle();
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 20));
        });
      });
    }
  }

  for (final breite in _breiten) {
    for (final dunkel in [false, true]) {
      final theme = dunkel ? 'dunkel' : 'hell';
      testWidgets('training_plan_${breite}_$theme', (tester) async {
        final db = await _dbMitInhalten();
        addTearDown(db.close);
        final anfragen = <http.Request>[];
        final api = mockApi([], anfragen);
        addTearDown(api.dispose);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await pumpMitEinstellungen(
          tester,
          const TrainingHubScreen(),
          einstellungen: _lokalAbgeschlossen,
          overrides: [
            dbProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(api),
          ],
          dunkel: dunkel,
          groesse: Size(
            breite.toDouble(),
            breite == 320
                ? 800
                : breite == 375
                ? 812
                : breite == 768
                ? 1024
                : 900,
          ),
        );
        final generatorButton = find.text('Plan erzeugen');
        await tester.ensureVisible(generatorButton);
        await tester.tap(generatorButton);
        await tester.pumpAndSettle();
        final page = find.byKey(const Key('plan_generator_page'));
        expect(page, findsOneWidget);
        expect(find.byType(VrtxAlertDialog), findsNothing);
        expect(find.byType(BottomSheet), findsNothing);
        expect(tester.takeException(), isNull);
        await expectLater(
          page,
          matchesGoldenFile('goldens/training_plan_${breite}_$theme.png'),
        );

        {
          final vorschau = find.text('Vorschau erzeugen');
          await tester.ensureVisible(vorschau);
          await tester.tap(vorschau);
          await tester.pumpAndSettle();
          expect(find.text('Vorschau prüfen'), findsOneWidget);
          expect(find.byKey(const Key('generator_tag_0')), findsOneWidget);
          expect(tester.takeException(), isNull);
          await expectLater(
            page,
            matchesGoldenFile(
              'goldens/training_plan_vorschau_${breite}_$theme.png',
            ),
          );
        }
        expect(anfragen, isEmpty);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
      });
    }
  }

  for (final suche in [
    for (final breite in _breiten)
      for (final dunkel in [false, true]) (breite, dunkel),
  ]) {
    final breite = suche.$1;
    final dunkel = suche.$2;
    final theme = dunkel ? 'dunkel' : 'hell';
    testWidgets('ernaehrung_suche_${breite}_$theme', (tester) async {
      final db = await _dbMitInhalten();
      addTearDown(db.close);
      final anfragen = <http.Request>[];
      final api = mockApi([], anfragen);
      addTearDown(api.dispose);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await pumpMitEinstellungen(
        tester,
        const HinzufuegenScreen(weg: 'suche', mahlzeit: 'fruehstueck'),
        einstellungen: _lokalAbgeschlossen,
        overrides: [
          dbProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(api),
        ],
        dunkel: dunkel,
        groesse: Size(
          breite.toDouble(),
          breite == 320
              ? 800
              : breite == 375
              ? 812
              : breite == 768
              ? 1024
              : 900,
        ),
      );
      await tester.enterText(find.byType(TextField), 'Hafer');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Haferflocken'), findsOneWidget);
      expect(find.textContaining('auf diesem Gerät'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(Scaffold).first,
        matchesGoldenFile('goldens/ernaehrung_suche_${breite}_$theme.png'),
      );
      expect(anfragen, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
    });
  }

  for (final dunkel in [false, true]) {
    final theme = dunkel ? 'dunkel' : 'hell';
    testWidgets('einstellungen_akzent_375_$theme', (tester) async {
      final db = await _dbMitInhalten();
      addTearDown(db.close);
      final anfragen = <http.Request>[];
      final api = mockApi([], anfragen);
      addTearDown(api.dispose);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await pumpMitEinstellungen(
        tester,
        const EinstellungenScreen(),
        einstellungen: _lokalAbgeschlossen,
        overrides: [
          dbProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(api),
        ],
        dunkel: dunkel,
        groesse: const Size(375, 812),
      );
      await tester.tap(
        find.byKey(const Key('einstellungen_gruppe_darstellung')),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Akzentfarbe'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byKey(const Key('akzent_karte')),
        matchesGoldenFile('goldens/einstellungen_akzent_375_$theme.png'),
      );
      expect(anfragen, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
    });
  }
}
