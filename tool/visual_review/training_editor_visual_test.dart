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
import 'package:vrtx_tracker/ui/training/template_editor_screen.dart';
import 'package:vrtx_tracker/ui/training/training_screen.dart';
import 'package:vrtx_tracker/ui/training/verletzungs_karte.dart';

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
  bool dunkel,
) async {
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
  );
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

Future<void> _schliessen(WidgetTester tester) async {
  final abbrechen = find.descendant(
    of: find.byType(VrtxAlertDialog),
    matching: find.widgetWithText(TextButton, 'Abbrechen'),
  );
  await tester.tap(abbrechen);
  await tester.pumpAndSettle();
}

Future<void> _dialogEnde(WidgetTester tester, String name) async {
  final scroll = find.descendant(
    of: find.byType(VrtxAlertDialog),
    matching: find.byType(SingleChildScrollView),
  );
  expect(scroll, findsOneWidget);
  await tester.drag(scroll, const Offset(0, -5000));
  await tester.pumpAndSettle();
  await _bild(tester, find.byType(Dialog), name + '_ende');
}

Future<int> _planMitTag(AppDb db) async {
  final planId = await db
      .into(db.workoutPlans)
      .insert(WorkoutPlansCompanion.insert(name: 'Push/Pull/Beine'));
  await db
      .into(db.planDays)
      .insert(
        PlanDaysCompanion.insert(
          planId: planId,
          weekday: DateTime.monday,
          label: const Value('Push'),
        ),
      );
  return planId;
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

  for (final breite in _breiten) {
    for (final dunkel in [false, true]) {
      final theme = dunkel ? 'dunkel' : 'hell';
      final suffix = breite.toString() + '_' + theme;

      testWidgets('training_template_editor_' + suffix, (tester) async {
        final db = _db();
        addTearDown(db.close);
        final api = mockApi([], <http.Request>[]);
        await db
            .into(db.exercises)
            .insert(
              ExercisesCompanion.insert(
                name: 'Bankdrücken',
                muscleGroup: 'Brust',
                equipment: 'Langhantel',
              ),
            );
        await _pump(
          tester,
          const TemplateEditorScreen(),
          db,
          api,
          breite,
          dunkel,
        );
        await _bild(
          tester,
          find.byType(Scaffold).first,
          'training_template_editor_' + suffix,
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Übung'));
        await tester.pumpAndSettle();
        final name = 'training_dialog_template_uebung_' + suffix;
        await _bild(tester, find.byType(Dialog), name);
        await _dialogEnde(tester, name);
        await _ende(tester, api);
      });

      testWidgets('training_plan_editor_dialoge_' + suffix, (tester) async {
        final db = _db();
        addTearDown(db.close);
        final api = mockApi([], <http.Request>[]);
        final planId = await _planMitTag(db);
        await _pump(
          tester,
          PlanEditorScreen(planId: planId, planName: 'Push/Pull/Beine'),
          db,
          api,
          breite,
          dunkel,
        );
        await _bild(
          tester,
          find.byType(Scaffold).first,
          'training_plan_editor_' + suffix,
        );
        await tester.tap(find.byTooltip('Tag benennen'));
        await tester.pumpAndSettle();
        await _bild(
          tester,
          find.byType(Dialog),
          'training_dialog_tag_benennen_' + suffix,
        );
        await _schliessen(tester);
        final uebung = find.text('Übung hinzufügen');
        await tester.ensureVisible(uebung);
        await tester.tap(uebung);
        await tester.pumpAndSettle();
        await _bild(
          tester,
          find.byType(Dialog),
          'training_dialog_plan_uebung_' + suffix,
        );
        await _schliessen(tester);
        final tag = find.text('Wochentag hinzufügen');
        await tester.ensureVisible(tag);
        await tester.tap(tag);
        await tester.pumpAndSettle();
        await _bild(
          tester,
          find.byType(Dialog),
          'training_dialog_wochentag_' + suffix,
        );
        await _ende(tester, api);
      });

      testWidgets('training_verletzung_dialog_' + suffix, (tester) async {
        await withClock(Clock.fixed(DateTime.utc(2026, 12, 29, 9)), () async {
          final db = _db();
          addTearDown(db.close);
          final api = mockApi([], <http.Request>[]);
          await _pump(
            tester,
            const Scaffold(body: SafeArea(child: VerletzungsKarte())),
            db,
            api,
            breite,
            dunkel,
          );
          await tester.tap(find.text('Verletzung eintragen'));
          await tester.pumpAndSettle();
          await _bild(
            tester,
            find.byType(Dialog),
            'training_dialog_verletzung_' + suffix,
          );
          await _ende(tester, api);
        });
      });

      testWidgets('training_legacy_plan_dialoge_' + suffix, (tester) async {
        final db = _db();
        addTearDown(db.close);
        final api = mockApi([], <http.Request>[]);
        await _planMitTag(db);
        await _pump(tester, const TrainingScreen(), db, api, breite, dunkel);
        await tester.tap(find.byTooltip('Neuen Trainingsplan anlegen'));
        await tester.pumpAndSettle();
        await _bild(
          tester,
          find.byType(Dialog),
          'training_dialog_neuer_plan_' + suffix,
        );
        await _schliessen(tester);
        await tester.tap(find.byType(PopupMenuButton<String>).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Löschen'));
        await tester.pumpAndSettle();
        await _bild(
          tester,
          find.byType(Dialog),
          'training_dialog_plan_loeschen_' + suffix,
        );
        await _ende(tester, api);
      });
    }
  }
}
