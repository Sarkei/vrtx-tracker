import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/ui/common.dart';
import 'package:vrtx_tracker/ui/gesundheit/gewichtsverlauf_karte.dart';
import 'package:vrtx_tracker/ui/statistik/statistik_screen.dart';

import 'test_harness.dart';

AppDb _db() => AppDb(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

Future<void> _cleanup(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 20));
}

void main() {
  testWidgets('Trainingslast zeigt Volumen und Ausschlussdetails', (
    tester,
  ) async {
    await withClock(Clock.fixed(DateTime(2026, 12, 27, 9)), () async {
      final db = _db();
      addTearDown(db.close);
      final sessionId = await db
          .into(db.workoutSessions)
          .insert(
            WorkoutSessionsCompanion.insert(
              clientId: 'last-session',
              name: 'Push Tag',
              startedAt: DateTime(2026, 12, 27, 8),
              endedAt: Value(DateTime(2026, 12, 27, 9)),
            ),
          );
      for (final satz in [
        (80.0, 10, true),
        (60.0, 12, true),
        (100.0, 10, false),
        (null, 10, true),
      ]) {
        await db
            .into(db.sessionSets)
            .insert(
              SessionSetsCompanion.insert(
                sessionId: sessionId,
                exercise: 'Bankdrücken',
                setNr: 1,
                done: Value(satz.$3),
                weightKg: Value(satz.$1),
                reps: Value(satz.$2),
              ),
            );
      }

      await pumpMitEinstellungen(
        tester,
        const StatistikScreen(),
        einstellungen: const {
          'auth_mode': 'lokal',
          'onboarding_completed': true,
        },
        overrides: [dbProvider.overrideWithValue(db)],
        groesse: const Size(375, 812),
      );
      await tester.pumpAndSettle();

      expect(find.text('Trainingslast (Volumen)'), findsOneWidget);
      expect(find.textContaining('Summe aus Gewicht'), findsOneWidget);
      // C6: Neben Trainingsdauer und Trainingslast zeigt die PR-Historie
      // für 'Bankdrücken' ein drittes Liniendiagramm.
      expect(find.text('PR-Historie pro Übung'), findsOneWidget);
      expect(find.byType(LineChart), findsNWidgets(3));
      final karte = find.byKey(const Key('trainingslast_karte'));
      await tester.ensureVisible(karte);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: karte,
          matching: find.widgetWithText(TextButton, 'Details'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Einbezogene Sätze'), findsOneWidget);
      expect(find.text('Ausgeschlossene Sätze'), findsOneWidget);
      expect(find.text('Formel'), findsOneWidget);
      expect(find.text('2'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await _cleanup(tester);
    });
  });

  testWidgets('Gewichtsverlauf nutzt eigene Messwerte und Bereichswahl', (
    tester,
  ) async {
    await withClock(Clock.fixed(DateTime(2026, 12, 27, 9)), () async {
      final db = _db();
      addTearDown(db.close);
      for (final eintrag in [
        ('2026-11-01', 82.0),
        ('2026-12-01', 81.0),
        ('2026-12-15', 80.5),
        ('2026-12-27', 79.5),
      ]) {
        await db.koerperSpeichern(
          KoerperLogsCompanion.insert(
            tagYmd: eintrag.$1,
            gewichtKg: Value(eintrag.$2),
            updatedAt: DateTime.parse(eintrag.$1),
          ),
        );
      }
      await db.koerperSpeichern(
        KoerperLogsCompanion.insert(
          tagYmd: '2026-12-20',
          wasserMl: const Value(1500),
          updatedAt: DateTime(2026, 12, 20),
        ),
      );

      await pumpMitEinstellungen(
        tester,
        const Scaffold(
          body: SafeArea(child: VrtxPage(children: [GewichtsverlaufKarte()])),
        ),
        einstellungen: const {
          'auth_mode': 'lokal',
          'onboarding_completed': true,
        },
        overrides: [dbProvider.overrideWithValue(db)],
        groesse: const Size(320, 800),
      );
      await tester.pumpAndSettle();

      expect(find.text('Gewichtsverlauf'), findsOneWidget);
      expect(find.byType(LineChart), findsOneWidget);
      expect(
        find.textContaining('Ausschließlich eigene Körperdaten'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('gewichtsverlauf_30')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const Key('gewichtsverlauf_30')))
            .selected,
        isTrue,
      );
      expect(tester.takeException(), isNull);
      await _cleanup(tester);
    });
  });

  testWidgets('Gewichtsverlauf erklärt fehlende Eigendaten', (tester) async {
    final db = _db();
    addTearDown(db.close);
    await pumpMitEinstellungen(
      tester,
      const Scaffold(
        body: SafeArea(child: VrtxPage(children: [GewichtsverlaufKarte()])),
      ),
      einstellungen: const {'auth_mode': 'lokal', 'onboarding_completed': true},
      overrides: [dbProvider.overrideWithValue(db)],
      groesse: const Size(320, 800),
    );
    await tester.pumpAndSettle();
    expect(find.text('Keine Daten im gewählten Bereich.'), findsOneWidget);
    expect(find.byType(LineChart), findsNothing);
    expect(tester.takeException(), isNull);
    await _cleanup(tester);
  });
}
