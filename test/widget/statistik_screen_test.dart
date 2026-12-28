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
  testWidgets('Auswertung zeigt beschriftete Diagramme und Detail-Sheets', (
    tester,
  ) async {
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
              schlafDauerS: const Value(26100),
              hfRuhe: const Value(52),
              aktualisiert: heute,
            ),
          );
      await db
          .into(db.healthDays)
          .insert(
            HealthDaysCompanion.insert(
              tagYmd: ymd(heute.subtract(const Duration(days: 1))),
              schritte: const Value(6400),
              kcalGesamt: const Value(2200),
              schlafDauerS: const Value(24300),
              hfRuhe: const Value(54),
              aktualisiert: heute.subtract(const Duration(days: 1)),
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

      expect(find.text('Auswertung'), findsOneWidget);
      expect(find.text('Training'), findsOneWidget);
      expect(find.text('Gesundheit und Erholung'), findsOneWidget);
      expect(find.text('Ø Schritte/Tag'), findsOneWidget);
      expect(find.text('Ø Schlaf/Tag'), findsOneWidget);
      expect(find.text('Ø kcal/Tag'), findsOneWidget);
      expect(find.text('Ø Ruhepuls'), findsOneWidget);
      expect(find.text('Schritte pro Tag'), findsOneWidget);
      expect(find.text('Kalorienverbrauch pro Tag'), findsOneWidget);
      expect(find.text('Schlaf pro Tag'), findsOneWidget);
      expect(find.text('Ruhepuls pro Tag'), findsOneWidget);
      expect(find.text('Datum'), findsNWidgets(4));
      expect(find.text('Stunden'), findsOneWidget);
      expect(find.text('bpm'), findsOneWidget);
      expect(find.text('Einheiten'), findsOneWidget);
      expect(find.text('Woche ab'), findsOneWidget);
      expect(find.byType(LineChart), findsNWidgets(4));
      expect(find.byType(BarChart), findsOneWidget);
      expect(find.text('Sonstiges'), findsOneWidget);
      expect(
        find.text(
          '1 Trainingswoche im Bereich. Die Wochen beginnen am Montag.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Ø Schritte/Tag'));
      await tester.tap(find.text('Ø Schritte/Tag'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vrtx_detail_sheet')), findsOneWidget);
      expect(find.text('Schritte im Zeitraum'), findsOneWidget);
      expect(find.text('Anzahl Messwerte'), findsOneWidget);
      expect(find.text('Durchschnitt'), findsOneWidget);
      expect(find.textContaining('7.300 Schritte'), findsOneWidget);
      await tester.ensureVisible(find.text('Schließen'));
      await tester.tap(find.text('Schließen'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vrtx_detail_sheet')), findsNothing);

      final schrittKarte = find
          .ancestor(
            of: find.text('Schritte pro Tag'),
            matching: find.byType(Card),
          )
          .first;
      final details = find.descendant(
        of: schrittKarte,
        matching: find.widgetWithText(TextButton, 'Details'),
      );
      await tester.scrollUntilVisible(
        details,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(details);
      await tester.pumpAndSettle();
      final sheet = find.byKey(const Key('vrtx_detail_sheet'));
      expect(
        find.descendant(of: sheet, matching: find.text('Schritte pro Tag')),
        findsOneWidget,
      );
      expect(find.text('Niedrigster Wert'), findsOneWidget);
      expect(find.text('Höchster Wert'), findsOneWidget);
      await tester.ensureVisible(find.text('Schließen'));
      await tester.tap(find.text('Schließen'));
      await tester.pumpAndSettle();

      final muskel = find.byKey(const Key('muskelgruppe_Sonstiges'));
      await tester.scrollUntilVisible(
        muskel,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(muskel);
      await tester.pumpAndSettle();
      expect(find.text('Anteil aller erfassten Sätze'), findsOneWidget);
      expect(find.text('Erledigte Sätze'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Schließen'));
      await tester.tap(find.text('Schließen'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });

  testWidgets('Auswertung ohne Daten zeigt einen klaren Leerzustand', (
    tester,
  ) async {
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
      einstellungen: const {'auth_mode': 'lokal', 'onboarding_completed': true},
      overrides: [dbProvider.overrideWithValue(db)],
      groesse: const Size(360, 800),
    );
    expect(find.text('Noch keine Daten im gewählten Zeitraum'), findsOneWidget);
    expect(find.text('Gesundheitsdaten laden'), findsOneWidget);
    expect(find.byType(LineChart), findsNothing);
    expect(find.byType(BarChart), findsNothing);
    expect(find.text('Statistiken'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
