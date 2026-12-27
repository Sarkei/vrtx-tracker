import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/einstellungen/einstellungen_screen.dart';

import 'test_harness.dart';

void main() {
  testWidgets(
      'Einstellungen migrieren das Altziel und erklären den Konto-Login',
      (tester) async {
    final anfragen = <http.Request>[];
    final api = mockApi([], anfragen);
    addTearDown(api.dispose);
    await pumpMitEinstellungen(
      tester,
      const EinstellungenScreen(),
      einstellungen: const {
        'auth_mode': 'lokal',
        'onboarding_completed': true,
        'display_name': 'Tim Test',
        'ziel': 'muskelaufbau',
      },
      overrides: [apiClientProvider.overrideWithValue(api)],
      groesse: const Size(400, 900),
    );

    expect(find.text('Muskeln aufbauen'), findsOneWidget);
    expect(find.text('muskelaufbau'), findsNothing);

    final kontoButton = find.widgetWithText(FilledButton, 'Konto hinzufügen');
    await tester.ensureVisible(kontoButton);
    await tester.tap(kontoButton);
    await tester.pumpAndSettle();
    expect(find.text('VRTX-Konto hinzufügen?'), findsOneWidget);
    expect(find.text('Anmeldung beenden?'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.textContaining('nicht automatisch'),
      ),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Zur Anmeldung'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Abbrechen'));
    await tester.pumpAndSettle();
    final garminKontoButton =
        find.widgetWithText(OutlinedButton, 'Zuerst VRTX-Konto einrichten');
    await tester.ensureVisible(garminKontoButton);
    await tester.tap(garminKontoButton);
    await tester.pumpAndSettle();
    expect(find.text('VRTX-Konto hinzufügen?'), findsOneWidget);
    expect(find.text('Anmeldung beenden?'), findsNothing);
    expect(anfragen, isEmpty);
  });
}
