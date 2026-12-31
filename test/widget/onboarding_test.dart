import 'dart:convert';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/onboarding/onboarding_screen.dart';

import 'test_harness.dart';

AppDb _testDb(WidgetTester tester) {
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
  return db;
}

TextEditingController _controller(WidgetTester tester, String label) {
  return tester
      .widget<TextField>(find.widgetWithText(TextField, label))
      .controller!;
}

Future<void> _tippeText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _oeffneKoerperSeite(WidgetTester tester) async {
  await tester.enterText(
    find.widgetWithText(TextField, 'Anzeigename'),
    'Tim Test',
  );
  await _tippeText(tester, 'Allgemein fitter werden');
  await tester.tap(find.text('Weiter'));
  await tester.pumpAndSettle();
  await _tippeText(tester, 'Neu dabei');
  await _tippeText(tester, '3 Tage');
  await tester.tap(find.text('Weiter'));
  await tester.pumpAndSettle();
}

class _OhneAnimationen extends StatelessWidget {
  const _OhneAnimationen();

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: const OnboardingScreen(),
    );
  }
}

void main() {
  testWidgets(
    'Onboarding validiert und speichert ein personalisiertes Lokalprofil',
    (tester) async {
      final db = _testDb(tester);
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
        overrides: [dbProvider.overrideWithValue(db)],
        groesse: const Size(360, 800),
      );

      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(find.text('Bitte gib deinen Anzeigenamen ein.'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Anzeigename'),
        'Tim Test',
      );
      await _tippeText(tester, 'Gewicht reduzieren');
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(find.text('Wie sieht dein Training aus?'), findsOneWidget);

      await _tippeText(tester, 'Mit Erfahrung');
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(find.text('Deine Ausgangsdaten'), findsOneWidget);

      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(find.text('Wie möchtest du dich ernähren?'), findsOneWidget);
      await _tippeText(tester, 'Keto');
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(find.text('Dein VRTX ist bereit'), findsOneWidget);
      expect(
        find.textContaining('Garmin-Daten werden verzögert'),
        findsOneWidget,
      );
      expect(
        find.textContaining('KI- und OpenFoodFacts-Werte'),
        findsOneWidget,
      );
      expect(find.text('Keto'), findsWidgets);
      expect(find.text('Tim Test'), findsWidgets);

      await tester.tap(find.text('VRTX starten'));
      await tester.pumpAndSettle();
      final e = containerVon(tester).read(einstellungenProvider);
      expect(e.onboardingAbgeschlossen, isTrue);
      expect(e.profilHatEigeneAngaben, isTrue);
      expect(e.displayName, 'Tim Test');
      expect(e.ziel, 'abnehmen');
      expect(e.trainingLevel, 'mittel');
      expect(e.authModus, AuthModus.lokal);
      expect(e.profilSyncAusstehend, isFalse);
    },
  );

  testWidgets('Onboarding wechseln vor und zurück ohne Systemanimationen', (
    tester,
  ) async {
    final db = _testDb(tester);
    await pumpMitEinstellungen(
      tester,
      const _OhneAnimationen(),
      einstellungen: const {
        'auth_mode': 'lokal',
        'onboarding_completed': false,
        'gewicht_kg': 80.0,
        'groesse_cm': 180.0,
        'alter': 30,
      },
      overrides: [dbProvider.overrideWithValue(db)],
      groesse: const Size(360, 800),
    );

    await _oeffneKoerperSeite(tester);
    expect(find.text('Deine Ausgangsdaten'), findsOneWidget);
    await tester.tap(find.text('Zurück'));
    await tester.pumpAndSettle();
    expect(find.text('Wie sieht dein Training aus?'), findsOneWidget);
    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();
    expect(find.text('Deine Ausgangsdaten'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Garmin-Werte sind editierbar und fehlende Angaben bleiben Pflicht',
    (tester) async {
      final db = _testDb(tester);
      await pumpMitEinstellungen(
        tester,
        const OnboardingScreen(),
        einstellungen: {
          'auth_mode': 'garmin',
          'onboarding_completed': false,
          'profil_eigene_angaben': false,
          'display_name': 'Tim Garmin',
          'gewicht_kg': 82.5,
          'garmin_profil_vorschlag': jsonEncode({
            'displayName': 'Tim Garmin',
            'gewichtKg': 82.5,
            'gewichtDatum': '2026-12-26',
          }),
        },
        overrides: [dbProvider.overrideWithValue(db)],
        groesse: const Size(375, 812),
      );

      expect(_controller(tester, 'Anzeigename').text, 'Tim Garmin');
      expect(
        find.text('Vorschlag aus Garmin. Bitte bestätigen oder ändern.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(find.text('Bitte wähle dein Hauptziel.'), findsOneWidget);

      await _tippeText(tester, 'Allgemein fitter werden');
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(
        find.text('Bitte wähle deine Trainingserfahrung.'),
        findsOneWidget,
      );

      await _tippeText(tester, 'Neu dabei');
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(
        find.text('Bitte wähle deine Trainingstage pro Woche.'),
        findsOneWidget,
      );

      await _tippeText(tester, '3 Tage');
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(_controller(tester, 'Gewicht').text, '82.5');
      expect(_controller(tester, 'Größe').text, isEmpty);
      expect(_controller(tester, 'Alter').text, isEmpty);
      expect(
        find.text(
          'Garmin-Wiegung vom 26.12.2026: 82.5 kg. Bitte bestätigen oder ändern.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(
        find.text('Größe muss zwischen 100 und 250 cm liegen.'),
        findsOneWidget,
      );
      await tester.enterText(find.widgetWithText(TextField, 'Größe'), '184');
      await tester.enterText(find.widgetWithText(TextField, 'Alter'), '30');
      await tester.enterText(find.widgetWithText(TextField, 'Gewicht'), '83,0');
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Garmin-Wiegung vom 26.12.2026: 82.5 kg. Dein Eintrag wird verwendet.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(
        find.text('Bitte wähle das Geschlecht für die Kalorienformel.'),
        findsOneWidget,
      );
      await _tippeText(tester, 'Männlich');
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(find.text('Wie möchtest du dich ernähren?'), findsOneWidget);
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(find.text('Dein VRTX ist bereit'), findsOneWidget);
      expect(
        containerVon(tester)
            .read(einstellungenProvider)
            .onboardingAbgeschlossen,
        isFalse,
      );

      await tester.tap(find.text('VRTX starten'));
      await tester.pumpAndSettle();
      final e = containerVon(tester).read(einstellungenProvider);
      expect(e.onboardingAbgeschlossen, isTrue);
      expect(e.profilHatEigeneAngaben, isTrue);
      expect(e.gewichtKg, 83);
      expect(e.groesseCm, 184);
      expect(e.alter, 30);
      expect(e.garminProfilVorschlag, isNull);
    },
  );

  testWidgets(
    'Neues Lokalprofil zeigt keine stillen koerperlichen Standardwerte',
    (tester) async {
      final db = _testDb(tester);
      await pumpMitEinstellungen(
        tester,
        const OnboardingScreen(),
        einstellungen: const {
          'auth_mode': 'lokal',
          'onboarding_completed': false,
          'profil_eigene_angaben': false,
          'display_name': '',
        },
        overrides: [dbProvider.overrideWithValue(db)],
        groesse: const Size(360, 800),
      );
      await _oeffneKoerperSeite(tester);
      expect(find.text('Deine Ausgangsdaten'), findsOneWidget);
      expect(_controller(tester, 'Gewicht').text, isEmpty);
      expect(_controller(tester, 'Größe').text, isEmpty);
      expect(_controller(tester, 'Alter').text, isEmpty);
      expect(
        containerVon(tester)
            .read(einstellungenProvider)
            .onboardingAbgeschlossen,
        isFalse,
      );
    },
  );

  testWidgets(
    'Teilausfall benennt vorhandene Garmin-Werte nicht als Vollfehler',
    (tester) async {
      final db = _testDb(tester);
      await pumpMitEinstellungen(
        tester,
        const OnboardingScreen(),
        einstellungen: {
          'auth_mode': 'garmin',
          'onboarding_completed': false,
          'profil_eigene_angaben': false,
          'display_name': 'Tim Garmin',
          'garmin_profil_vorschau_fehler': true,
          'garmin_profil_vorschlag': jsonEncode({'displayName': 'Tim Garmin'}),
        },
        overrides: [dbProvider.overrideWithValue(db)],
        groesse: const Size(375, 812),
      );

      expect(_controller(tester, 'Anzeigename').text, 'Tim Garmin');
      expect(
        find.text(
          'Einige Garmin-Profildaten konnten nicht geladen werden. Dein Login bleibt bestehen. Vorhandene Vorschläge sind editierbar; bitte ergänze die fehlenden Angaben.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Die Garmin-Profildaten konnten nicht geladen werden. Dein Login bleibt bestehen. Bitte gib die Angaben selbst ein oder melde dich erneut an.',
        ),
        findsNothing,
      );
      expect(
        containerVon(tester)
            .read(einstellungenProvider)
            .onboardingAbgeschlossen,
        isFalse,
      );
    },
  );

  testWidgets(
    'Garmin-Vorschläge für Größe und Alter füllen editierbare Felder',
    (tester) async {
      final db = _testDb(tester);
      await pumpMitEinstellungen(
        tester,
        const OnboardingScreen(),
        einstellungen: {
          'auth_mode': 'garmin',
          'onboarding_completed': false,
          'profil_eigene_angaben': false,
          'garmin_profil_vorschlag': jsonEncode({
            'displayName': 'Tim Garmin',
            'gewichtKg': 82.5,
            'gewichtDatum': '2026-12-26',
            'groesseCm': 184,
            'geburtsdatum': '1996-05-14',
          }),
        },
        overrides: [dbProvider.overrideWithValue(db)],
        groesse: const Size(375, 812),
      );

      expect(
        find.text('Vorschlag aus Garmin. Bitte bestätigen oder ändern.'),
        findsOneWidget,
      );
      await _oeffneKoerperSeite(tester);
      expect(_controller(tester, 'Größe').text, '184');
      expect(_controller(tester, 'Alter').text, isNotEmpty);
      expect(
        find.text('Vorschlag aus Garmin. Bitte bestätigen oder ändern.'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Vorschlag aus Garmin (Geburtsdatum 14.05.1996). Bitte bestätigen oder ändern.',
        ),
        findsOneWidget,
      );
    },
  );
}
