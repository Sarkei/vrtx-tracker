import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/auth/anmeldung_screen.dart';

import '../../test/widget/test_harness.dart';

const _breiten = [375, 768, 1024, 1440];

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
      testWidgets('auth_flow_${breite}_$theme', (tester) async {
        final anfragen = <http.Request>[];
        final api = mockApi([], anfragen);
        addTearDown(api.dispose);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await pumpMitEinstellungen(
          tester,
          const AnmeldungScreen(),
          overrides: [apiClientProvider.overrideWithValue(api)],
          dunkel: dunkel,
          groesse: Size(
            breite.toDouble(),
            breite == 375
                ? 812
                : breite == 768
                    ? 1024
                    : 900,
          ),
        );

        final ohneGarmin =
            find.widgetWithText(OutlinedButton, 'Ohne Garmin fortfahren');
        await tester.ensureVisible(ohneGarmin);
        await tester.tap(ohneGarmin);
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(Scaffold).first,
          matchesGoldenFile('goldens/auth_ohne_garmin_${breite}_$theme.png'),
        );

        final vrtxKonto =
            find.widgetWithText(FilledButton, 'VRTX-Konto verwenden');
        await tester.ensureVisible(vrtxKonto);
        await tester.tap(vrtxKonto);
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(Scaffold).first,
          matchesGoldenFile('goldens/auth_vrtx_login_${breite}_$theme.png'),
        );

        final registrieren = find.text('Registrieren');
        await tester.ensureVisible(registrieren);
        await tester.tap(registrieren);
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(Scaffold).first,
          matchesGoldenFile(
              'goldens/auth_vrtx_registrierung_${breite}_$theme.png'),
        );

        expect(anfragen, isEmpty);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
      });
    }
  }
}
