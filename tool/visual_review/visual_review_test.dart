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
  'gesundheit': (4, 'Gesundheit'),
  'einstellungen': (5, 'Mehr'),
};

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
  final planId = await db.into(db.workoutPlans).insert(
        WorkoutPlansCompanion.insert(name: 'Push/Pull/Beine'),
      );
  await db.into(db.planDays).insert(PlanDaysCompanion.insert(
        planId: planId,
        weekday: heute.weekday,
        label: const Value('Push Tag'),
      ));
  await db.into(db.diaryEntries).insert(DiaryEntriesCompanion.insert(
        clientId: 'visual-1',
        tagYmd: datum,
        mahlzeit: 'fruehstueck',
        name: 'Haferflocken mit Beeren',
        gramm: const Value(80),
        kcal: 296,
        eiweiss: const Value(10),
        kohlenhydrate: const Value(48),
        fett: const Value(6),
      ));
  await db.into(db.cardioActivities).insert(CardioActivitiesCompanion.insert(
        clientId: 'visual-cardio-1',
        typ: 'laufen',
        startedAt: heute.subtract(const Duration(days: 1)),
        dauerS: 1800,
        distanzM: 5000,
        kcal: const Value(320),
      ));
  await db.lebensmittelSpeichern(
    name: 'Haferflocken',
    kcal100: 370,
    portionG: 40,
  );
  await db.koerperSpeichern(KoerperLogsCompanion.insert(
    tagYmd: datum,
    gewichtKg: const Value(80),
    wasserMl: const Value(1500),
    updatedAt: heute,
  ));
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
          await withClock(
            Clock.fixed(DateTime.utc(2026, 12, 27, 9)),
            () async {
              final db = await _dbMitInhalten();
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
                      matching: find.text(ziel.$2),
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
            },
          );
        });
      }
    }
  }
}
