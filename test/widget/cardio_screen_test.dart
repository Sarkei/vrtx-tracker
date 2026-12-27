import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/cardio/cardio_screen.dart';

import 'test_harness.dart';

const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
};

void main() {
  testWidgets('Cardio nutzt neutrale Symbole für unbekannte Arten', (
    tester,
  ) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db
        .into(db.cardioActivities)
        .insert(
          CardioActivitiesCompanion.insert(
            clientId: 'cardio-unbekannt',
            typ: 'segeleln',
            startedAt: DateTime(2026, 12, 27, 10),
            dauerS: 600,
            distanzM: 1000,
          ),
        );
    final anfragen = <http.Request>[];
    final api = mockApi([], anfragen);
    await pumpMitEinstellungen(
      tester,
      const CardioScreen(),
      einstellungen: _lokal,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
      ],
      groesse: const Size(360, 800),
    );

    expect(find.byIcon(Icons.directions_run), findsOneWidget);
    expect(find.byIcon(Icons.directions_bike), findsOneWidget);
    expect(find.byIcon(Icons.hiking), findsOneWidget);
    expect(find.byIcon(Icons.more_horiz), findsNWidgets(2));
    expect(find.byIcon(Icons.sports_handball), findsNothing);
    expect(find.text('Sonstiges'), findsOneWidget);
    expect(find.textContaining('segeleln'), findsOneWidget);
    expect(anfragen, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    api.dispose();
  });
}
