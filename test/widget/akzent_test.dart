import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vrtx_tracker/core/akzent.dart';
import 'package:vrtx_tracker/core/theme.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/einstellungen/akzent_karte.dart';
import 'package:vrtx_tracker/ui/einstellungen/einstellungen_screen.dart';

import 'test_harness.dart';

void main() {
  test('Akzent-Schluessel werden sicher gelesen', () {
    expect(VrtxAkzent.ausSchluessel('blau'), VrtxAkzent.blau);
    expect(VrtxAkzent.ausSchluessel('keine_farbe'), isNull);
    expect(VrtxAkzent.ausSchluessel(null), isNull);
  });

  test('Themen uebernehmen den gewaehlten Akzent in beiden Designs', () {
    expect(
      vrtxThemeLight(VrtxAkzent.gruen).colorScheme.primary,
      const Color(0xFF385000),
    );
    expect(
      vrtxThemeLight(VrtxAkzent.blau).colorScheme.primary,
      const Color(0xFF0B57CF),
    );
    expect(
      vrtxThemeDark(VrtxAkzent.blau).colorScheme.primary,
      const Color(0xFFAEC6FF),
    );
    expect(
      vrtxThemeDark(VrtxAkzent.rosa).colorScheme.primary,
      const Color(0xFFFFB1C4),
    );
    final schema = vrtxThemeLight(VrtxAkzent.blau).colorScheme;
    expect(schema.primaryContainer, const Color(0xFFD9E2FF));
    expect(schema.onPrimaryContainer, const Color(0xFF001945));
  });

  testWidgets('Einstellungen wechseln die Akzentfarbe live und speichern sie', (
    tester,
  ) async {
    final anfragen = <http.Request>[];
    final api = mockApi([], anfragen);
    addTearDown(api.dispose);
    final db = AppDb(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await db.close();
    });
    await pumpMitEinstellungen(
      tester,
      const EinstellungenScreen(),
      einstellungen: const {
        'auth_mode': 'lokal',
        'onboarding_completed': true,
        'display_name': 'Tim Test',
      },
      overrides: [
        apiClientProvider.overrideWithValue(api),
        dbProvider.overrideWithValue(db),
      ],
      groesse: const Size(400, 900),
    );

    final bereich = find.byKey(const Key('einstellungen_gruppe_darstellung'));
    await tester.ensureVisible(bereich);
    await tester.tap(bereich);
    await tester.pumpAndSettle();
    final kreis = find.byTooltip('Blau');
    await tester.ensureVisible(kreis);
    await tester.tap(kreis);
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme?.colorScheme.primary, const Color(0xFF0B57CF));

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('akzent_farbe'), 'blau');

    final kreise = tester.widgetList<AkzentKreis>(find.byType(AkzentKreis));
    final blau = kreise.firstWhere((k) => k.akzent == VrtxAkzent.blau);
    final gruen = kreise.firstWhere((k) => k.akzent == VrtxAkzent.gruen);
    expect(blau.gewaehlt, isTrue);
    expect(gruen.gewaehlt, isFalse);
  });
}
