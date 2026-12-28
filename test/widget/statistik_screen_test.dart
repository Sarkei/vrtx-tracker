import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/util.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/ui/statistik/statistik_screen.dart';

import 'test_harness.dart';

void main() {
  testWidgets('Statistiken zeigen Garmin-Kennzahlen und Verläufe', (tester) async {
    final db = AppDb(NativeDatabase.memory());
    // db wird am Testende im Hauptteil geschlossen,
    // weil ein Close im Teardown mit aktiven Drift-Streams haengt.
    final heute = DateTime.now();
    await db.into(db.healthDays).insert(HealthDaysCompanion.insert(
          tagYmd: ymd(heute),
          schritte: const Value(8200),
          kcalGesamt: const Value(2400),
          schlafDauerS: const Value(26100),
          aktualisiert: heute,
        ));
    await db.into(db.workoutSessions).insert(WorkoutSessionsCompanion.insert(
          clientId: 'stat-1',
          name: 'Push Tag',
          startedAt: heute.subtract(const Duration(days: 2)),
          endedAt: Value(heute.subtract(const Duration(days: 2)).add(
              const Duration(minutes: 50))),
        ));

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
    expect(find.text('Ø Schritte/Tag'), findsOneWidget);
    expect(find.text('Ø Schlaf/Tag'), findsOneWidget);
    expect(find.text('Ø kcal/Tag'), findsOneWidget);
    expect(find.text('Einheiten'), findsOneWidget);
    expect(find.text('Schritte pro Tag'), findsOneWidget);
    expect(find.text('Kalorienverbrauch pro Tag'), findsOneWidget);
    expect(find.text('Schlaf pro Tag'), findsOneWidget);
    expect(find.text('Ruhepuls'), findsOneWidget);
    expect(find.text('Keine Daten im gewählten Bereich.'), findsOneWidget);
    expect(find.text('Abgeschlossene Einheiten pro Woche'), findsOneWidget);
    expect(find.text('1 Trainingswoche im Bereich.'), findsOneWidget);
    await db.close();
  });

  testWidgets('Statistiken ohne Daten zeigen einen Leerzustand', (tester) async {
    final db = AppDb(NativeDatabase.memory());
    // db wird am Testende im Hauptteil geschlossen,
    // weil ein Close im Teardown mit aktiven Drift-Streams haengt.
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
    expect(find.text('Noch keine Statistikdaten'), findsOneWidget);
    expect(find.text('Keine Daten im gewählten Bereich.'), findsNWidgets(4));
    await db.close();
  });
}
