import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/cardio/cardio_plan_editor.dart';
import 'package:vrtx_tracker/ui/cardio/cardio_screen.dart';
import 'package:vrtx_tracker/ui/einstellungen/einstellungen_screen.dart';
import 'package:vrtx_tracker/ui/gesundheit/gesundheit_screen.dart';
import 'package:vrtx_tracker/ui/gesundheit/readiness_screen.dart';

import 'test_harness.dart';

const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
};

AppDb _testDb(WidgetTester tester) {
  final db = AppDb(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 30));
    await db.close();
  });
  return db;
}

void main() {
  testWidgets('Tagesform speichert Erklärung und ausdrückliche Entscheidung', (
    tester,
  ) async {
    final db = _testDb(tester);
    final api = mockApi([], <http.Request>[]);
    addTearDown(api.dispose);
    await pumpMitEinstellungen(
      tester,
      const ReadinessScreen(),
      einstellungen: _lokal,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
      ],
      groesse: const Size(390, 844),
    );

    await tester.enterText(find.byKey(const Key('readiness_schlaf')), '4,5');
    final speichern = find.byKey(const Key('readiness_speichern'));
    await tester.ensureVisible(speichern);
    await tester.tap(speichern);
    await tester.pumpAndSettle();

    final check = await db.select(db.readinessChecks).getSingle();
    expect(check.score, 65);
    expect(check.empfehlung, 'reduzieren');
    expect(check.erklaerung, contains('unter fünf Stunden'));
    expect(check.nutzerEntscheidung, isNull);

    final bestaetigen = find.byKey(
      const Key('readiness_empfehlung_bestaetigen'),
    );
    await tester.ensureVisible(bestaetigen);
    await tester.tap(bestaetigen);
    await tester.pumpAndSettle();
    final entschieden = await db.select(db.readinessChecks).getSingle();
    expect(entschieden.nutzerEntscheidung, 'empfehlung_bestaetigt');
  });

  testWidgets(
    'Cardio-Readiness-Vorschlag wird erst nach Bestätigung übernommen',
    (tester) async {
      final db = _testDb(tester);
      final jetzt = clock.now();
      await db
          .into(db.readinessChecks)
          .insert(
            ReadinessChecksCompanion.insert(
              clientId: 'readiness-cardio-test',
              tagYmd:
                  '${jetzt.year}-${jetzt.month.toString().padLeft(2, '0')}-${jetzt.day.toString().padLeft(2, '0')}',
              schlafDauerS: const Value(4 * 3600),
              symptomeJson: const Value('[]'),
              score: const Value(65),
              empfehlung: const Value('reduzieren'),
              erklaerung: const Value(
                'Die Schlafdauer liegt unter fünf Stunden.',
              ),
              updatedAt: Value(jetzt),
            ),
          );
      final api = mockApi([], <http.Request>[]);
      addTearDown(api.dispose);
      await pumpMitEinstellungen(
        tester,
        const CardioPlanEditorScreen(),
        einstellungen: _lokal,
        overrides: [
          dbProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(api),
        ],
        groesse: const Size(390, 844),
      );

      await tester.enterText(
        find.byKey(const Key('cardio_plan_name')),
        'Lockerer Dauerlauf',
      );
      await tester.enterText(
        find.byKey(const Key('cardio_plan_distanz')),
        '10',
      );
      await tester.enterText(find.byKey(const Key('cardio_plan_dauer')), '60');
      final vorschlag = find.byKey(const Key('cardio_readiness_vorschlag'));
      await tester.ensureVisible(vorschlag);
      await tester.tap(vorschlag);
      await tester.pumpAndSettle();
      expect(find.textContaining('7.50 km'), findsOneWidget);
      expect(find.textContaining('45 Minuten'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('cardio_readiness_vorschlag_annehmen')),
      );
      await tester.pumpAndSettle();
      final speichern = find.byKey(const Key('cardio_plan_speichern'));
      await tester.ensureVisible(speichern);
      await tester.tap(speichern);
      await tester.pumpAndSettle();

      final plan = await db.select(db.cardioPlans).getSingle();
      expect(plan.name, 'Lockerer Dauerlauf');
      expect(plan.zieldistanzM, 7500);
      expect(plan.zieldauerS, 2700);
      expect(plan.quelle, 'readiness');
      expect(plan.readinessHinweis, contains('reduzieren'));
    },
  );

  testWidgets('Kalorien-Offset verändert das Ziel genau einmal', (
    tester,
  ) async {
    final db = _testDb(tester);
    final api = mockApi([], <http.Request>[]);
    addTearDown(api.dispose);
    await pumpMitEinstellungen(
      tester,
      const EinstellungenScreen(),
      einstellungen: _lokal,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
      ],
      groesse: const Size(1024, 900),
    );

    final oeffnen = find.byKey(const Key('settings_offset_oeffnen'));
    await tester.ensureVisible(oeffnen);
    await tester.tap(oeffnen);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('settings_kalorien_offset')),
      '-200',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
    await tester.pumpAndSettle();

    final container = containerVon(tester);
    final e = container.read(einstellungenProvider);
    expect(e.kalorienOffset, -200);
    expect(e.kalorienZiel, 2200);
  });

  testWidgets('Cardio hält die direkte Einheit vor der Tagesform', (
    tester,
  ) async {
    final db = _testDb(tester);
    final api = mockApi([], <http.Request>[]);
    addTearDown(api.dispose);
    await pumpMitEinstellungen(
      tester,
      const CardioScreen(),
      einstellungen: _lokal,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
      ],
      groesse: const Size(390, 844),
    );

    final einheit = find.text('Neue Einheit');
    final tagesform = find.text('Tagesform');
    expect(einheit, findsOneWidget);
    expect(tagesform, findsOneWidget);
    expect(
      tester.getTopLeft(einheit).dy,
      lessThan(tester.getTopLeft(tagesform).dy),
    );
  });

  testWidgets('Vital hält den Heute-Block vor der Tagesform', (tester) async {
    final db = _testDb(tester);
    final api = mockApi([], <http.Request>[]);
    addTearDown(api.dispose);
    await pumpMitEinstellungen(
      tester,
      const GesundheitScreen(),
      einstellungen: _lokal,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
      ],
      groesse: const Size(390, 844),
    );

    final heute = find.text('Heute');
    final tagesform = find.text('Tagesform');
    expect(heute, findsOneWidget);
    expect(tagesform, findsOneWidget);
    expect(
      tester.getTopLeft(heute).dy,
      lessThan(tester.getTopLeft(tagesform).dy),
    );
  });
}
