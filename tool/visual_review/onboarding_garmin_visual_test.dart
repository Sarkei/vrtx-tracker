import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/onboarding/onboarding_screen.dart';

import '../../test/widget/test_harness.dart';

const _breiten = [320, 375, 768, 1024, 1440];
const _szenarien = ['vorschau', 'fehlend', 'teilausfall'];

Size _groesse(int breite) => Size(
  breite.toDouble(),
  breite == 320
      ? 700
      : breite == 375
      ? 812
      : breite == 768
      ? 1024
      : 900,
);

Map<String, Object> _einstellungen(String szenario) {
  final basis = <String, Object>{
    'auth_mode': 'garmin',
    'onboarding_completed': false,
    'profil_eigene_angaben': false,
    'display_name': '',
  };
  if (szenario == 'fehlend') return basis;
  if (szenario == 'teilausfall') {
    return {
      ...basis,
      'display_name': 'Tim Garmin',
      'garmin_profil_vorschau_fehler': true,
      'garmin_profil_vorschlag': jsonEncode({'displayName': 'Tim Garmin'}),
    };
  }
  return {
    ...basis,
    'display_name': 'Tim Garmin',
    'gewicht_kg': 82.5,
    'garmin_profil_vorschlag': jsonEncode({
      'displayName': 'Tim Garmin',
      'gewichtKg': 82.5,
      'gewichtDatum': '2026-12-26',
    }),
  };
}

Future<void> _tippeText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _zumKoerper(
  WidgetTester tester, {
  required bool nameEingeben,
}) async {
  if (nameEingeben) {
    final nameFeld = find.widgetWithText(TextField, 'Anzeigename');
    await tester.ensureVisible(nameFeld);
    await tester.pumpAndSettle();
    await tester.enterText(nameFeld, 'Tim Test');
  }
  await _tippeText(tester, 'Allgemein fitter werden');
  await _tippeText(tester, 'Weiter');
  await _tippeText(tester, 'Neu dabei');
  await _tippeText(tester, '3 Tage');
  await _tippeText(tester, 'Weiter');
  expect(find.text('Deine Ausgangsdaten'), findsOneWidget);
}

Future<void> _golden(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  await expectLater(
    find.byType(Scaffold).first,
    matchesGoldenFile('goldens/$name.png'),
  );
}

Future<void> _profilUntenBei320(
  WidgetTester tester,
  String szenario,
  String theme,
) async {
  final letztesZiel = find.ancestor(
    of: find.text('Allgemein fitter werden'),
    matching: find.byType(ChoiceChip),
  );
  await tester.ensureVisible(letztesZiel);
  await tester.pumpAndSettle();
  final zielRect = tester.getRect(letztesZiel);
  final seitenRect = tester.getRect(find.byType(PageView));
  final aktionRect = tester.getRect(find.byType(FilledButton));
  expect(zielRect.bottom, lessThanOrEqualTo(seitenRect.bottom));
  expect(seitenRect.bottom, lessThanOrEqualTo(aktionRect.top));
  await _golden(
    tester,
    'onboarding_garmin_${szenario}_profil_unten_320_$theme',
  );
}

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

  for (final szenario in _szenarien) {
    for (final breite in _breiten) {
      for (final dunkel in [false, true]) {
        final theme = dunkel ? 'dunkel' : 'hell';
        testWidgets('onboarding_garmin_${szenario}_${breite}_$theme', (
          tester,
        ) async {
          final db = AppDb(NativeDatabase.memory());
          addTearDown(db.close);
          final anfragen = <http.Request>[];
          final api = mockApi([], anfragen);
          addTearDown(api.dispose);
          await pumpMitEinstellungen(
            tester,
            const OnboardingScreen(),
            einstellungen: _einstellungen(szenario),
            overrides: [
              apiClientProvider.overrideWithValue(api),
              dbProvider.overrideWithValue(db),
            ],
            dunkel: dunkel,
            groesse: _groesse(breite),
          );

          if (szenario == 'teilausfall') {
            expect(
              find.text(
                'Einige Garmin-Profildaten konnten nicht geladen werden. Dein Login bleibt bestehen. Vorhandene Vorschläge sind editierbar; bitte ergänze die fehlenden Angaben.',
              ),
              findsOneWidget,
            );
            await _golden(
              tester,
              'onboarding_garmin_teilausfall_profil_${breite}_$theme',
            );
            if (breite == 320) {
              await _profilUntenBei320(tester, szenario, theme);
            }
          } else {
            if (szenario == 'vorschau') {
              expect(
                find.text(
                  'Vorschlag aus Garmin. Bitte bestätigen oder ändern.',
                ),
                findsOneWidget,
              );
              await _golden(
                tester,
                'onboarding_garmin_vorschau_profil_${breite}_$theme',
              );
            }

            if (breite == 320) {
              await _profilUntenBei320(tester, szenario, theme);
            }

            await _zumKoerper(tester, nameEingeben: szenario == 'fehlend');
            final gewicht = tester
                .widget<TextField>(find.widgetWithText(TextField, 'Gewicht'))
                .controller!;
            final groesse = tester
                .widget<TextField>(find.widgetWithText(TextField, 'Größe'))
                .controller!;
            final alter = tester
                .widget<TextField>(find.widgetWithText(TextField, 'Alter'))
                .controller!;
            if (szenario == 'vorschau') {
              expect(gewicht.text, '82.5');
            } else {
              expect(gewicht.text, isEmpty);
            }
            expect(groesse.text, isEmpty);
            expect(alter.text, isEmpty);

            await _golden(
              tester,
              'onboarding_garmin_${szenario}_koerper_oben_${breite}_$theme',
            );
            await tester.ensureVisible(find.widgetWithText(TextField, 'Alter'));
            await tester.pumpAndSettle();
            await _golden(
              tester,
              'onboarding_garmin_${szenario}_koerper_unten_${breite}_$theme',
            );
          }

          expect(anfragen, isEmpty);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 20));
        });
      }
    }
  }
}
