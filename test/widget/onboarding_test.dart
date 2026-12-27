import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/onboarding/onboarding_screen.dart';

import 'test_harness.dart';

void main() {
  testWidgets('Onboarding validiert und speichert ein personalisiertes Lokalprofil', (tester) async {
    await pumpMitEinstellungen(
      tester,
      const OnboardingScreen(),
      einstellungen: const {
        'auth_mode': 'lokal',
        'onboarding_completed': false,
        'gewicht_kg': 80.0,
        'groesse_cm': 180.0,
        'alter': 30,
      },
      groesse: const Size(360, 800),
    );

    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();
    expect(find.text('Bitte gib deinen Anzeigenamen ein.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Anzeigename'),
      'Tim Test',
    );
    await tester.tap(find.text('Gewicht reduzieren'));
    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();
    expect(find.text('Wie sieht dein Training aus?'), findsOneWidget);

    await tester.tap(find.text('Mit Erfahrung'));
    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();
    expect(find.text('Deine Ausgangsdaten'), findsOneWidget);

    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();
    expect(find.text('Dein VRTX ist bereit'), findsOneWidget);
    expect(find.text('Tim Test'), findsWidgets);

    await tester.tap(find.text('VRTX starten'));
    await tester.pumpAndSettle();
    final e = containerVon(tester).read(einstellungenProvider);
    expect(e.onboardingAbgeschlossen, isTrue);
    expect(e.displayName, 'Tim Test');
    expect(e.ziel, 'abnehmen');
    expect(e.trainingLevel, 'mittel');
    expect(e.authModus, AuthModus.lokal);
    expect(e.profilSyncAusstehend, isFalse);
  });
}
