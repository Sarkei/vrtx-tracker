import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/services/widget_dienst.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/shell.dart';

import 'test_harness.dart';

class _Aufruf {
  final String methode;
  final Map<Object?, Object?> argumente;
  const _Aufruf(this.methode, this.argumente);
}

void main() {
  const channel = MethodChannel('home_widget');
  late List<_Aufruf> aufrufe;

  setUp(() {
    aufrufe = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          aufrufe.add(
            _Aufruf(
              call.method,
              (call.arguments as Map<Object?, Object?>?) ?? {},
            ),
          );
          return true;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Map<Object?, Object?> daten(String id) {
    return aufrufe
        .where(
          (aufruf) =>
              aufruf.methode == 'saveWidgetData' &&
              aufruf.argumente['id'] == id,
        )
        .last
        .argumente;
  }

  test(
    'Widgetdienst unterscheidet fehlenden Garmin-Wert von echtem Nullwert',
    () async {
      await WidgetDienst.kalorienAktualisieren(
        gegessen: 2500,
        ziel: 2400,
        garminGesamt: null,
      );
      expect(daten('kcal_gegessen')['data'], 2500);
      expect(daten('kcal_ziel')['data'], 2400);
      expect(daten('kcal_gesamt')['data'], isNull);

      await WidgetDienst.kalorienAktualisieren(
        gegessen: 100,
        ziel: 2400,
        garminGesamt: 0,
      );
      expect(daten('kcal_gesamt')['data'], 0);

      await WidgetDienst.kalorienAktualisieren(
        gegessen: 100,
        ziel: 2400,
        garminGesamt: 2300.6,
      );
      expect(daten('kcal_gesamt')['data'], 2301);
      expect(
        aufrufe.any(
          (aufruf) =>
              aufruf.methode == 'updateWidget' &&
              aufruf.argumente['android'] == 'CaloriesWidgetProvider',
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'AppShell aktualisiert Training, Kalorien und Einstellungen zentral',
    (tester) async {
      await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 9)), () async {
        final db = AppDb(NativeDatabase.memory());
        addTearDown(db.close);
        final anfragen = <http.Request>[];
        final api = mockApi([], anfragen);
        addTearDown(api.dispose);
        await db
            .into(db.healthDays)
            .insert(
              HealthDaysCompanion.insert(
                tagYmd: '2026-12-28',
                kcalGesamt: const Value(2300),
                aktualisiert: clock.now(),
              ),
            );

        await pumpMitEinstellungen(
          tester,
          const AppShell(),
          einstellungen: const {
            'auth_mode': 'lokal',
            'onboarding_completed': true,
            'kalorien_ziel': 2400,
          },
          overrides: [
            dbProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(api),
          ],
          groesse: const Size(375, 812),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(daten('training_titel')['data'], 'Kein Training geplant');
        expect(daten('kcal_gesamt')['data'], 2300);

        final planId = await db
            .into(db.workoutPlans)
            .insert(WorkoutPlansCompanion.insert(name: 'Push/Pull/Beine'));
        await db
            .into(db.planDays)
            .insert(
              PlanDaysCompanion.insert(
                planId: planId,
                weekday: 1,
                label: const Value('Push Tag'),
              ),
            );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();
        expect(daten('training_titel')['data'], 'Push/Pull/Beine');
        expect(daten('training_details')['data'], contains('Push Tag'));

        aufrufe.clear();
        final container = containerVon(tester);
        final aktuell = container.read(einstellungenProvider);
        container.read(einstellungenProvider.notifier).state = aktuell.kopie(
          dunkel: !aktuell.dunkel,
        );
        await tester.pumpAndSettle();
        expect(daten('kcal_ziel')['data'], 2400);
        expect(daten('training_titel')['data'], 'Push/Pull/Beine');
        for (final provider in [
          'TodayWidgetProvider',
          'WorkoutWidgetProvider',
          'CaloriesWidgetProvider',
        ]) {
          expect(
            aufrufe.any(
              (aufruf) =>
                  aufruf.methode == 'updateWidget' &&
                  aufruf.argumente['android'] == provider,
            ),
            isTrue,
            reason: provider,
          );
        }
        expect(anfragen, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
      });
    },
  );
}
