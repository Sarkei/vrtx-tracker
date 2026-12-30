import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/einstellungen/einstellungen_screen.dart';

import '../../test/widget/test_harness.dart';

const _breiten = [320, 375, 768, 1024, 1440];
const _gruppen = [
  'profil',
  'konto',
  'garmin',
  'erinnerungen',
  'darstellung',
  'sitzung',
];
const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'onboarding_version': 1,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
  'gewicht_kg': 80.0,
  'groesse_cm': 180.0,
  'alter': 30,
  'training_days': 3,
  'training_level': 'erfahren',
  'ziel': 'muskelaufbau',
};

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
      testWidgets('einstellungen_gruppen_' + breite.toString() + '_' + theme, (
        tester,
      ) async {
        final db = AppDb(
          DatabaseConnection(
            NativeDatabase.memory(),
            closeStreamsSynchronously: true,
          ),
        );
        addTearDown(db.close);
        final api = mockApi([], <http.Request>[]);
        addTearDown(api.dispose);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await pumpMitEinstellungen(
          tester,
          const EinstellungenScreen(),
          einstellungen: _lokal,
          overrides: [
            dbProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(api),
          ],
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
        await tester.pumpAndSettle();

        for (final gruppe in _gruppen) {
          final gruppenKachel = find.byKey(Key('einstellungen_gruppe_$gruppe'));
          await tester.ensureVisible(gruppenKachel);
          await tester.tap(gruppenKachel);
          await tester.pumpAndSettle();
          final detail = find.byKey(ValueKey('einstellungen_detail_$gruppe'));
          expect(detail, findsOneWidget);
          expect(tester.takeException(), isNull);
          await expectLater(
            detail,
            matchesGoldenFile(
              'goldens/einstellungen_gruppe_' +
                  gruppe +
                  '_' +
                  breite.toString() +
                  '_' +
                  theme +
                  '.png',
            ),
          );

          if (breite <= 375) {
            final scrollable = find.descendant(
              of: detail,
              matching: find.byType(Scrollable),
            );
            expect(scrollable, findsOneWidget);
            await tester.drag(scrollable, const Offset(0, -10000));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            await expectLater(
              detail,
              matchesGoldenFile(
                'goldens/einstellungen_gruppe_' +
                    gruppe +
                    '_' +
                    breite.toString() +
                    '_' +
                    theme +
                    '_ende.png',
              ),
            );
          }
          if (breite < 900) {
            await tester.tap(find.byType(BackButton));
            await tester.pumpAndSettle();
          }
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
      });
    }
  }
}
