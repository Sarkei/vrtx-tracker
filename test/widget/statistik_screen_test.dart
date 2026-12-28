import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/util.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/ui/statistik/statistik_screen.dart';

import 'test_harness.dart';

void main() {
  testWidgets(
    'Statistiken zeigt ausschliesslich Training und Vollbilddetails',
    (tester) async {
      await withClock(Clock.fixed(DateTime(2026, 12, 28, 9)), () async {
        final db = AppDb(
          DatabaseConnection(
            NativeDatabase.memory(),
            closeStreamsSynchronously: true,
          ),
        );
        addTearDown(db.close);
        final heute = clock.now();
        await db
            .into(db.healthDays)
            .insert(
              HealthDaysCompanion.insert(
                tagYmd: ymd(heute),
                schritte: const Value(8200),
                kcalGesamt: const Value(2400),
                aktualisiert: heute,
              ),
            );
        final sessionId = await db
            .into(db.workoutSessions)
            .insert(
              WorkoutSessionsCompanion.insert(
                clientId: 'stat-1',
                name: 'Push Tag',
                startedAt: heute.subtract(const Duration(days: 2)),
                endedAt: Value(
                  heute
                      .subtract(const Duration(days: 2))
                      .add(const Duration(minutes: 50)),
                ),
              ),
            );
        await db
            .into(db.sessionSets)
            .insert(
              SessionSetsCompanion.insert(
                sessionId: sessionId,
                clientId: const Value('stat-set-1'),
                exercise: 'Unbekannte Übung',
                setNr: 1,
                done: const Value(true),
              ),
            );

        await pumpMitEinstellungen(
          tester,
          const StatistikScreen(),
          einstellungen: const {
            'auth_mode': 'lokal',
            'onboarding_completed': true,
            'kalorien_ziel': 2400,
          },
          overrides: [dbProvider.overrideWithValue(db)],
          groesse: const Size(360, 800),
        );

        expect(find.text('Statistiken'), findsOneWidget);
        expect(find.text('Training'), findsOneWidget);
        expect(find.text('Trainingsdauer pro Tag'), findsOneWidget);
        expect(find.text('Gesundheit und Erholung'), findsNothing);
        expect(find.text('Schritte pro Tag'), findsNothing);
        expect(find.text('Kalorienverbrauch pro Tag'), findsNothing);
        expect(find.byType(LineChart), findsOneWidget);
        expect(find.byType(BarChart), findsOneWidget);
        expect(find.text('Einheiten'), findsOneWidget);
        expect(find.text('Woche ab'), findsOneWidget);
        expect(find.text('Sonstiges'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('1 Einheit im Zeitraum'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('vrtx_detail_page')), findsOneWidget);
        expect(find.text('Training im Zeitraum'), findsOneWidget);
        expect(find.text('Erfasste Trainingszeit'), findsOneWidget);
        expect(find.byType(BottomSheet), findsNothing);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();

        final karte = find
            .ancestor(
              of: find.text('Trainingsdauer pro Tag'),
              matching: find.byType(Card),
            )
            .first;
        final details = find.descendant(
          of: karte,
          matching: find.widgetWithText(TextButton, 'Details'),
        );
        await tester.scrollUntilVisible(
          details,
          160,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(details);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('vrtx_detail_page')), findsOneWidget);
        expect(find.text('Anzahl Messwerte'), findsOneWidget);
        expect(find.text('Niedrigster Wert'), findsOneWidget);
        expect(find.text('Höchster Wert'), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });
    },
  );

  testWidgets(
    'Statistiken ohne Training zeigt trainingsbezogenen Leerzustand',
    (tester) async {
      final db = AppDb(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);
      await pumpMitEinstellungen(
        tester,
        const StatistikScreen(),
        einstellungen: const {
          'auth_mode': 'lokal',
          'onboarding_completed': true,
        },
        overrides: [dbProvider.overrideWithValue(db)],
        groesse: const Size(360, 800),
      );
      expect(
        find.text('Noch keine Trainingseinheiten im gewählten Zeitraum'),
        findsOneWidget,
      );
      expect(find.text('Training öffnen'), findsOneWidget);
      expect(find.text('Statistiken'), findsOneWidget);
      expect(find.byType(LineChart), findsNothing);
      expect(find.byType(BarChart), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
