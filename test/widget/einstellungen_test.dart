import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/common.dart';
import 'package:vrtx_tracker/ui/einstellungen/einstellungen_screen.dart';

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

Future<void> _gruppeOeffnen(WidgetTester tester, String id) async {
  final kachel = find.byKey(Key('einstellungen_gruppe_$id'));
  await tester.ensureVisible(kachel);
  await tester.tap(kachel);
  await tester.pumpAndSettle();
}

Future<void> _zurueckZurUebersicht(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Einstellungen migrieren das Altziel und erklären den Konto-Login',
    (tester) async {
      final anfragen = <http.Request>[];
      final api = mockApi([], anfragen);
      addTearDown(api.dispose);
      final db = _testDb(tester);
      await pumpMitEinstellungen(
        tester,
        const EinstellungenScreen(),
        einstellungen: const {
          'auth_mode': 'lokal',
          'onboarding_completed': true,
          'display_name': 'Tim Test',
          'ziel': 'muskelaufbau',
        },
        overrides: [
          apiClientProvider.overrideWithValue(api),
          dbProvider.overrideWithValue(db),
        ],
        groesse: const Size(400, 900),
      );

      await _gruppeOeffnen(tester, 'profil');
      expect(find.text('Muskeln aufbauen'), findsOneWidget);
      expect(find.text('muskelaufbau'), findsNothing);

      await _zurueckZurUebersicht(tester);
      await _gruppeOeffnen(tester, 'konto');
      final kontoButton = find.widgetWithText(FilledButton, 'Konto hinzufügen');
      await tester.ensureVisible(kontoButton);
      await tester.tap(kontoButton);
      await tester.pumpAndSettle();
      expect(find.text('VRTX-Konto hinzufügen?'), findsOneWidget);
      expect(find.text('Anmeldung beenden?'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(VrtxAlertDialog),
          matching: find.textContaining('nicht automatisch'),
        ),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(FilledButton, 'Zur Anmeldung'),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(TextButton, 'Abbrechen'));
      await tester.pumpAndSettle();
      await _zurueckZurUebersicht(tester);
      await _gruppeOeffnen(tester, 'garmin');
      final garminKontoButton = find.widgetWithText(
        OutlinedButton,
        'Zuerst VRTX-Konto einrichten',
      );
      await tester.ensureVisible(garminKontoButton);
      await tester.tap(garminKontoButton);
      await tester.pumpAndSettle();
      expect(find.text('VRTX-Konto hinzufügen?'), findsOneWidget);
      expect(find.text('Anmeldung beenden?'), findsNothing);
      expect(anfragen, isEmpty);
    },
  );

  testWidgets('Garmin-Verknüpfung erklärt den E-Mail-Code und setzt ihn zurück', (
    tester,
  ) async {
    const hinweis =
        'Garmin sendet den Code per E-Mail an deine hinterlegte Adresse. Öffne dein Postfach und gib ihn hier ein.';
    final anfragen = <http.Request>[];
    final api = mockApi([
      {
        'status': 'mfa',
        'flowId': 'flow-settings',
        'mfaMethode': 'email',
        'hinweis': hinweis,
      },
    ], anfragen);
    addTearDown(api.dispose);
    api.konfiguriere(url: 'https://vrtx.test', token: 'test-token');
    final db = _testDb(tester);
    await pumpMitEinstellungen(
      tester,
      const EinstellungenScreen(),
      einstellungen: const {
        'auth_mode': 'passwort',
        'onboarding_completed': true,
        'display_name': 'Tim Test',
        'server_url': 'https://vrtx.test',
      },
      overrides: [
        apiClientProvider.overrideWithValue(api),
        dbProvider.overrideWithValue(db),
      ],
      groesse: const Size(400, 900),
    );

    await _gruppeOeffnen(tester, 'garmin');
    final email = find.widgetWithText(TextField, 'Garmin-E-Mail');
    final passwort = find.widgetWithText(TextField, 'Garmin-Passwort');
    await tester.ensureVisible(email);
    await tester.enterText(email, 'garmin@example.invalid');
    await tester.ensureVisible(passwort);
    await tester.enterText(passwort, 'nur-ein-testpasswort');
    final verbinden = find.widgetWithText(FilledButton, 'Garmin verbinden');
    await tester.ensureVisible(verbinden);
    await tester.pumpAndSettle();
    await tester.tap(verbinden);
    await tester.pumpAndSettle();

    final hinweisFinder = find.text(hinweis, skipOffstage: false);
    expect(hinweisFinder, findsOneWidget);
    await tester.ensureVisible(hinweisFinder);
    await tester.pumpAndSettle();
    expect(find.text(hinweis), findsOneWidget);
    expect(
      find.widgetWithText(
        TextField,
        'Garmin-Bestätigungscode',
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    expect(anfragen, hasLength(1));

    final neuStarten = find.widgetWithText(
      TextButton,
      'Verbindung neu starten',
      skipOffstage: false,
    );
    await tester.ensureVisible(neuStarten);
    await tester.pumpAndSettle();
    await tester.tap(neuStarten);
    await tester.pumpAndSettle();
    expect(find.text(hinweis, skipOffstage: false), findsNothing);
    expect(find.widgetWithText(TextField, 'Garmin-E-Mail'), findsOneWidget);
  });

  testWidgets(
    'Mobile Bereiche öffnen sich und System-zurück kehrt zur Übersicht zurück',
    (tester) async {
      final anfragen = <http.Request>[];
      final api = mockApi([], anfragen);
      addTearDown(api.dispose);
      final db = _testDb(tester);
      await pumpMitEinstellungen(
        tester,
        const EinstellungenScreen(),
        einstellungen: const {
          'auth_mode': 'lokal',
          'onboarding_completed': true,
        },
        overrides: [
          apiClientProvider.overrideWithValue(api),
          dbProvider.overrideWithValue(db),
        ],
        groesse: const Size(375, 812),
      );

      expect(
        find.byKey(const Key('einstellungen_gruppe_profil')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('einstellungen_gruppe_sitzung')),
        findsOneWidget,
      );
      expect(find.text('Trainingserinnerung'), findsNothing);

      await _gruppeOeffnen(tester, 'erinnerungen');
      expect(find.text('Trainingserinnerung'), findsOneWidget);
      expect(find.text('Urlaubsmodus'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('einstellungen_gruppe_profil')),
        findsOneWidget,
      );
      expect(find.text('Trainingserinnerung'), findsNothing);

      await _gruppeOeffnen(tester, 'darstellung');
      expect(find.text('Akzentfarbe'), findsOneWidget);
      await _zurueckZurUebersicht(tester);
      expect(
        find.byKey(const Key('einstellungen_gruppe_garmin')),
        findsOneWidget,
      );
    },
  );

  testWidgets('Breite Ansicht zeigt Bereiche und Detail neben einander', (
    tester,
  ) async {
    final anfragen = <http.Request>[];
    final api = mockApi([], anfragen);
    addTearDown(api.dispose);
    final db = _testDb(tester);
    await pumpMitEinstellungen(
      tester,
      const EinstellungenScreen(),
      einstellungen: const {'auth_mode': 'lokal', 'onboarding_completed': true},
      overrides: [
        apiClientProvider.overrideWithValue(api),
        dbProvider.overrideWithValue(db),
      ],
      groesse: const Size(1024, 800),
    );

    expect(
      find.byKey(const Key('einstellungen_detail_profil')),
      findsOneWidget,
    );
    expect(find.text('Profil und Onboarding bearbeiten'), findsOneWidget);
    final darstellung = find.byKey(
      const Key('einstellungen_gruppe_darstellung'),
    );
    await tester.ensureVisible(darstellung);
    await tester.tap(darstellung);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('einstellungen_detail_darstellung')),
      findsOneWidget,
    );
    expect(find.text('Akzentfarbe'), findsOneWidget);
    expect(find.text('Profil und Onboarding bearbeiten'), findsNothing);
  });
}
