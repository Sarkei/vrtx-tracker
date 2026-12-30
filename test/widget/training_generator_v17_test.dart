import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show DatabaseConnection, OrderingTerm;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/training/training_hub_screen.dart';
import 'package:vrtx_tracker/ui/common.dart';
import 'package:vrtx_tracker/ui/training/training_screen.dart'
    show PlanEditorScreen;

import 'test_harness.dart';

void main() {
  testWidgets(
    'Plangenerator nutzt zwei Vollbildschritte und öffnet den Editor',
    (tester) async {
      await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 9)), () async {
        final db = AppDb(
          DatabaseConnection(
            NativeDatabase.memory(),
            closeStreamsSynchronously: true,
          ),
        );
        addTearDown(db.close);
        final anfragen = <http.Request>[];
        final api = mockApi([], anfragen);
        addTearDown(api.dispose);
        await pumpMitEinstellungen(
          tester,
          const TrainingHubScreen(),
          einstellungen: const {
            'auth_mode': 'lokal',
            'onboarding_completed': true,
          },
          overrides: [
            dbProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(api),
          ],
          groesse: const Size(375, 812),
        );

        final generatorButton = find.text('Plan erzeugen');
        await tester.ensureVisible(generatorButton);
        await tester.tap(generatorButton);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byKey(const Key('plan_generator_page')), findsOneWidget);
        expect(find.byType(VrtxAlertDialog), findsNothing);
        expect(find.byType(BottomSheet), findsNothing);
        expect(find.text('Deine Woche konfigurieren'), findsOneWidget);
        expect(
          find.text('Training: Mo, Mi, Fr. Alle anderen Tage sind Ruhetage.'),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('Vorschau erzeugen'));
        await tester.tap(find.text('Vorschau erzeugen'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Vorschau prüfen'), findsOneWidget);
        expect(find.byKey(const Key('generator_tag_0')), findsOneWidget);
        expect(find.byKey(const Key('generator_tag_1')), findsOneWidget);
        expect(find.byKey(const Key('generator_tag_2')), findsOneWidget);
        expect(find.byKey(const Key('generator_tag_3')), findsNothing);

        final aendern = find.text('Konfiguration ändern');
        await tester.ensureVisible(aendern);
        await tester.tap(aendern);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Deine Woche konfigurieren'), findsOneWidget);
        await tester.ensureVisible(find.text('Vorschau erzeugen'));
        await tester.tap(find.text('Vorschau erzeugen'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));

        final speichern = find.text('Plan speichern und öffnen');
        await tester.ensureVisible(speichern);
        await tester.tap(speichern);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(PlanEditorScreen), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(PlanEditorScreen),
            matching: find.text('Adaptiver Plan 2026-12-28'),
          ),
          findsOneWidget,
        );
        final wochentagHinzufuegen = find.text('Wochentag hinzufügen');
        await tester.scrollUntilVisible(
          wochentagHinzufuegen,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(wochentagHinzufuegen, findsOneWidget);

        final plaene = await db.select(db.workoutPlans).get();
        expect(plaene, hasLength(1));
        expect(plaene.single.adaptive, isTrue);
        final tage = await (db.select(
          db.planDays,
        )..orderBy([(tag) => OrderingTerm.asc(tag.sortIndex)])).get();
        expect(tage.map((tag) => tag.weekday).toList(), [1, 3, 5]);
        expect(await db.select(db.workoutTemplates).get(), hasLength(3));
        expect((await db.select(db.planExercises).get()).isNotEmpty, isTrue);
        expect(anfragen, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });
    },
  );
}
