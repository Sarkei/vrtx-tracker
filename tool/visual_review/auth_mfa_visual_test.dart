import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/auth/anmeldung_screen.dart';

import '../../test/widget/test_harness.dart';

const _breiten = [320, 375, 768, 1024, 1440];
const _emailHinweis =
    'Garmin sendet den Code per E-Mail an deine hinterlegte Adresse. Öffne dein Postfach und gib ihn hier ein.';

void main() {
  setUpAll(() async {
    final loader = FontLoader('IBMPlexSans');
    for (final datei in [
      'IBMPlexSans-Regular.ttf',
      'IBMPlexSans-Medium.ttf',
      'IBMPlexSans-SemiBold.ttf',
      'IBMPlexSans-Bold.ttf',
    ]) {
      loader.addFont(rootBundle.load('assets/fonts/$datei'));
    }
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  for (final breite in _breiten) {
    for (final dunkel in [false, true]) {
      final theme = dunkel ? 'dunkel' : 'hell';
      testWidgets('auth_mfa_email_${breite}_$theme', (tester) async {
        final anfragen = <http.Request>[];
        final api = mockApi([
          {
            'status': 'mfa',
            'flowId': 'flow-visual-mfa',
            'mfaMethode': 'email',
            'hinweis': _emailHinweis,
          },
        ], anfragen);
        addTearDown(api.dispose);
        final groesse = Size(
          breite.toDouble(),
          breite == 320
              ? 800
              : breite == 375
              ? 812
              : breite == 768
              ? 1024
              : 900,
        );
        await pumpMitEinstellungen(
          tester,
          const AnmeldungScreen(),
          overrides: [apiClientProvider.overrideWithValue(api)],
          dunkel: dunkel,
          groesse: groesse,
        );

        final email = find.widgetWithText(TextField, 'Garmin-E-Mail');
        final passwort = find.widgetWithText(TextField, 'Garmin-Passwort');
        await tester.ensureVisible(email);
        await tester.enterText(email, 'garmin@example.invalid');
        await tester.ensureVisible(passwort);
        await tester.enterText(passwort, 'nur-ein-testpasswort');
        final anmelden = find.widgetWithText(
          FilledButton,
          'Mit Garmin anmelden',
        );
        await tester.ensureVisible(anmelden);
        await tester.tap(anmelden);
        await tester.pumpAndSettle();

        final code = find.widgetWithText(TextField, 'Bestätigungscode');
        final hinweis = find.text(_emailHinweis);
        final bestaetigen = find.widgetWithText(
          FilledButton,
          'Code bestätigen',
        );
        expect(code, findsOneWidget);
        expect(hinweis, findsOneWidget);
        await tester.ensureVisible(hinweis);
        await tester.ensureVisible(bestaetigen);
        await tester.pumpAndSettle();

        final hinweisRect = tester.getRect(hinweis);
        final buttonRect = tester.getRect(bestaetigen);
        expect(hinweisRect.left, greaterThanOrEqualTo(0));
        expect(hinweisRect.right, lessThanOrEqualTo(groesse.width));
        expect(hinweisRect.bottom, lessThanOrEqualTo(buttonRect.top));
        expect(buttonRect.bottom, lessThanOrEqualTo(groesse.height));
        expect(anfragen, hasLength(1));

        await expectLater(
          find.byType(Scaffold).first,
          matchesGoldenFile('goldens/auth_mfa_email_${breite}_$theme.png'),
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
      });
    }
  }
}
