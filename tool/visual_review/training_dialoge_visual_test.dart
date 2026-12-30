import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/common.dart';
import 'package:vrtx_tracker/ui/training/session_screen.dart';
import 'package:vrtx_tracker/ui/training/training_hub_screen.dart';

import '../../test/widget/test_harness.dart';

const _breiten = [320, 375, 768, 1024, 1440];

double _hoehe(int breite) {
  return breite == 320
      ? 800
      : breite == 375
      ? 812
      : breite == 768
      ? 1024
      : 900;
}

const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'onboarding_version': 1,
  'display_name': 'Tim Test',
};

AppDb _db() => AppDb(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

Future<void> _pump(
  WidgetTester tester,
  Widget home,
  AppDb db,
  ApiClient api,
  int breite,
  bool dunkel, {
  bool settle = true,
}) async {
  await pumpMitEinstellungen(
    tester,
    home,
    einstellungen: _lokal,
    overrides: [
      dbProvider.overrideWithValue(db),
      apiClientProvider.overrideWithValue(api),
    ],
    dunkel: dunkel,
    groesse: Size(breite.toDouble(), _hoehe(breite)),
    settle: settle,
  );
}

Future<void> _warteAuf(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 40; i++) {
    if (finder.evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 250));
      return;
    }
    await tester.pump(const Duration(milliseconds: 25));
  }
  expect(finder, findsOneWidget);
}

Future<void> _bild(WidgetTester tester, Finder finder, String name) async {
  expect(tester.takeException(), isNull);
  await expectLater(finder, matchesGoldenFile('goldens/' + name + '.png'));
}

Future<void> _ende(WidgetTester tester, ApiClient api) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 30));
  api.dispose();
}

Future<int> _aktiveSession(AppDb db) async {
  final start = clock.now().subtract(const Duration(minutes: 12));
  final id = await db
      .into(db.workoutSessions)
      .insert(
        WorkoutSessionsCompanion.insert(
          clientId: 'visual-active-session',
          name: 'Push Tag',
          startedAt: start,
        ),
      );
  final saetze = [
    ('Bankdrücken', 1, true, 10, 60.0),
    ('Bankdrücken', 2, false, 8, 62.5),
    ('Kniebeugen', 1, false, 10, 80.0),
  ];
  for (var i = 0; i < saetze.length; i++) {
    final s = saetze[i];
    await db
        .into(db.sessionSets)
        .insert(
          SessionSetsCompanion.insert(
            sessionId: id,
            clientId: Value('visual-active-set-$i'),
            exercise: s.$1,
            setNr: s.$2,
            done: Value(s.$3),
            reps: Value(s.$4),
            weightKg: Value(s.$5),
            rpe: const Value(8),
            restSec: const Value(90),
          ),
        );
  }
  return id;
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

  for (final variante in ['manuell', 'vorlage_loeschen']) {
    for (final breite in _breiten) {
      for (final dunkel in [false, true]) {
        final theme = dunkel ? 'dunkel' : 'hell';
        testWidgets(
          'training_hub_dialog_' +
              variante +
              '_' +
              breite.toString() +
              '_' +
              theme,
          (tester) async {
            await withClock(
              Clock.fixed(DateTime.utc(2026, 12, 27, 9)),
              () async {
                final db = _db();
                addTearDown(db.close);
                final api = mockApi([], <http.Request>[]);
                if (variante == 'vorlage_loeschen') {
                  await db
                      .into(db.workoutTemplates)
                      .insert(
                        WorkoutTemplatesCompanion.insert(
                          clientId: 'visual-template',
                          name: 'Push Tag mit sehr langer Vorlagenbezeichnung',
                        ),
                      );
                }
                await _pump(
                  tester,
                  const TrainingHubScreen(),
                  db,
                  api,
                  breite,
                  dunkel,
                );
                final ausloeser = variante == 'manuell'
                    ? find.text('Ersten manuellen Plan anlegen')
                    : find.byTooltip('Löschen').first;
                await tester.ensureVisible(ausloeser);
                await tester.tap(ausloeser);
                await tester.pumpAndSettle();
                expect(find.byType(VrtxAlertDialog), findsOneWidget);
                await _bild(
                  tester,
                  find.byType(Dialog),
                  'training_hub_dialog_' +
                      variante +
                      '_' +
                      breite.toString() +
                      '_' +
                      theme,
                );
                await _ende(tester, api);
              },
            );
          },
        );
      }
    }
  }

  for (final variante in [
    'details',
    'uebung',
    'feedback',
    'verwerfen',
    'zeitsparmodus',
  ]) {
    for (final breite in _breiten) {
      for (final dunkel in [false, true]) {
        final theme = dunkel ? 'dunkel' : 'hell';
        testWidgets(
          'training_session_dialog_' +
              variante +
              '_' +
              breite.toString() +
              '_' +
              theme,
          (tester) async {
            await withClock(
              Clock.fixed(DateTime.utc(2026, 12, 27, 9)),
              () async {
                final db = _db();
                addTearDown(db.close);
                final api = mockApi([], <http.Request>[]);
                final sessionId = await _aktiveSession(db);
                await _pump(
                  tester,
                  SessionScreen(sessionId: sessionId),
                  db,
                  api,
                  breite,
                  dunkel,
                  settle: false,
                );
                await _warteAuf(
                  tester,
                  find.widgetWithText(FilledButton, 'Einheit abschließen'),
                );
                final basis =
                    'training_session_dialog_' +
                    variante +
                    '_' +
                    breite.toString() +
                    '_' +
                    theme;
                if (variante == 'details') {
                  await _bild(
                    tester,
                    find.byType(Scaffold).first,
                    'training_session_' + breite.toString() + '_' + theme,
                  );
                  final details = find.text('Details').first;
                  await tester.ensureVisible(details);
                  await tester.tap(details);
                } else if (variante == 'uebung') {
                  final add = find.text('Übung hinzufügen');
                  await tester.ensureVisible(add);
                  await tester.tap(add);
                } else if (variante == 'feedback') {
                  await tester.tap(
                    find.widgetWithText(FilledButton, 'Einheit abschließen'),
                  );
                } else if (variante == 'verwerfen') {
                  await tester.tap(find.byTooltip('Einheit verwerfen'));
                } else {
                  await tester.tap(
                    find.byTooltip(
                      'Zeitsparmodus: auf einen Satz je Übung verkürzen',
                    ),
                  );
                }
                await _warteAuf(tester, find.byType(VrtxAlertDialog));
                await _bild(tester, find.byType(Dialog), basis);
                if (variante == 'feedback') {
                  await tester.enterText(
                    find.widgetWithText(TextField, 'Schlaf in Stunden'),
                    '4',
                  );
                  await tester.tap(
                    find.widgetWithText(FilledButton, 'Auswerten'),
                  );
                  await _warteAuf(tester, find.text('Verstanden'));
                  await _bild(
                    tester,
                    find.byType(Dialog),
                    'training_session_dialog_empfehlung_' +
                        breite.toString() +
                        '_' +
                        theme,
                  );
                }
                await _ende(tester, api);
              },
            );
          },
        );
      }
    }
  }
}
