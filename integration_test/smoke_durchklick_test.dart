// Durchklick-Smoketest auf dem Android-Emulator (CI, android-smoke.yml):
// Die echte VrtxApp wird mit In-Memory-Datenbank und Mock-HTTP-Client
// gestartet und einmal quer durch die Kernflows geklickt: Onboarding,
// Training, Ernährung erfassen, Cardio-Tracking öffnen und Einstellungen
// bis zum Konto-Bereich. Kein Server und keine Kamera nötig: Es ist keine
// server_url konfiguriert, der ApiClient ist ein MockClient, der auf jede
// Anfrage mit {} und Status 200 antwortet.
//
// Zwei Szenarien: Der Hauptlauf fährt im Lokal-Modus durch Onboarding und
// die Tabs. Die Einstellungen-Prüfung läuft in einem zweiten Szenario im
// Konto-Modus (auth_mode passwort, Onboarding abgeschlossen), weil der
// Button „Daten wiederherstellen“ (settings_daten_wiederherstellen) nur
// bei einem Konto existiert – im Lokal-Modus zeigt die Konto-Gruppe
// stattdessen nur den Hinweis „Nur lokale Nutzung“.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/main.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/cardio/tracking_screen.dart';
import 'package:vrtx_tracker/ui/einstellungen/einstellungen_screen.dart';
import 'package:vrtx_tracker/ui/ernaehrung/ernaehrung_screen.dart';
import 'package:vrtx_tracker/ui/ernaehrung/hinzufuegen_screen.dart';
import 'package:vrtx_tracker/ui/onboarding/onboarding_screen.dart';
import 'package:vrtx_tracker/ui/shell.dart';
import 'package:vrtx_tracker/ui/training/training_hub_screen.dart';

import '../test/widget/test_harness.dart' show mockSecureStorage;

/// Pump-Schleife statt fester Sleeps: wartet in Echtzeit-Schritten, bis die
/// Bedingung erfüllt ist, und schlägt sonst mit klarer Meldung fehl.
Future<void> _warteBis(
  WidgetTester tester,
  bool Function() bedingung, {
  required String meldung,
  int schritte = 300,
}) async {
  for (var i = 0; i < schritte; i++) {
    if (bedingung()) return;
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(bedingung(), isTrue, reason: meldung);
}

/// Wartet, bis der Finder etwas findet, scrollt das erste Element sichtbar
/// und tippt es an.
Future<void> _tippe(
  WidgetTester tester,
  Finder finder, {
  required String meldung,
}) async {
  await _warteBis(
    tester,
    () => finder.evaluate().isNotEmpty,
    meldung: meldung,
  );
  await tester.ensureVisible(finder.first);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.tap(finder.first);
  await tester.pump(const Duration(milliseconds: 100));
}

/// Wartet, bis das Textfeld wirklich im Baum ist und einen montierten
/// EditableText-State hat, tippt es an und gibt dann den Text ein. Ein
/// direktes enterText direkt nach dem Screen-Aufbau lief auf dem langsamen
/// Emulator in „Bad state: No element“ (showKeyboard ohne State), deshalb
/// läuft auch die Texteingabe über die Warte-Schleife.
Future<void> _gibTextEin(
  WidgetTester tester,
  Finder finder,
  String text, {
  required String meldung,
}) async {
  await _warteBis(
    tester,
    () =>
        finder.evaluate().isNotEmpty &&
        find
            .descendant(of: finder, matching: find.byType(EditableText))
            .evaluate()
            .isNotEmpty,
    meldung: meldung,
  );
  await tester.ensureVisible(finder.first);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.tap(finder.first);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.enterText(finder.first, text);
  await tester.pump(const Duration(milliseconds: 100));
}

/// Tippt einen Hauptreiter der unteren Navigation an. Die Beschriftung ist
/// breitenabhängig (unter 420 dp z. B. „Essen“ statt „Ernährung“), deshalb
/// werden alle Kandidaten innerhalb der NavigationBar gesucht.
Future<void> _tabTippen(
  WidgetTester tester,
  List<String> beschriftungen, {
  required String meldung,
}) async {
  Finder? ziel;
  await _warteBis(
    tester,
    () {
      for (final text in beschriftungen) {
        final kandidat = find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(text),
        );
        if (kandidat.evaluate().isNotEmpty) {
          ziel = kandidat;
          return true;
        }
      }
      return false;
    },
    meldung: meldung,
  );
  await tester.tap(ziel!.first);
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _foto(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
  String name,
) async {
  await tester.pump(const Duration(milliseconds: 300));
  await binding.takeScreenshot(name);
  // ignore: avoid_print
  print('SMOKE_SCREENSHOT_OK=$name');
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Durchklick: Onboarding, Tabs, Erfassen, Cardio, Einstellungen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'settings_version': 2,
      'auth_mode': 'lokal',
      'onboarding_completed': false,
      'gewicht_kg': 80.0,
      'groesse_cm': 180.0,
      'alter': 30,
    });
    mockSecureStorage({});
    // Die echte VrtxApp folgt der System-Locale; der AOSP-Emulator läuft
    // auf en_US. Für deterministische deutsche Labels (Navigation, l10n)
    // erzwingt der Test die Sprache über die Sprachvorgabe der App –
    // localeTestValue wirkt im Drive-Modus nicht auf den echten
    // App-Prozess (Lehre aus zwei roten Läufen am 01.01.2027).

    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final api = ApiClient(
      client: MockClient(
        (_) async => http.Response(jsonEncode(<String, dynamic>{}), 200),
      ),
    );
    addTearDown(api.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dbProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(api),
        ],
        child: const VrtxApp(sprachVorgabe: Locale('de')),
      ),
    );

    // --- Station a: Onboarding komplett durchklicken ---------------------
    await _warteBis(
      tester,
      () => find.byType(OnboardingScreen).evaluate().isNotEmpty,
      meldung: 'OnboardingScreen wurde nach dem Start nicht gezeigt.',
    );
    await binding.convertFlutterSurfaceToImage();
    await _foto(binding, tester, '01-onboarding-start');

    await _gibTextEin(
      tester,
      find.widgetWithText(TextField, 'Anzeigename'),
      'Smoke Test',
      meldung: 'Anzeigename-Feld im Onboarding nicht gefunden.',
    );
    await _tippe(
      tester,
      find.text('Allgemein fitter werden'),
      meldung: 'Ziel-Chip im Onboarding nicht gefunden.',
    );
    await _tippe(
      tester,
      find.text('Weiter'),
      meldung: 'Weiter-Button im Onboarding nicht gefunden.',
    );
    await _warteBis(
      tester,
      () => find.text('Wie sieht dein Training aus?').evaluate().isNotEmpty,
      meldung: 'Trainingsseite des Onboardings nicht erreicht.',
    );
    await _tippe(
      tester,
      find.text('Neu dabei'),
      meldung: 'Erfahrungs-Chip im Onboarding nicht gefunden.',
    );
    await _tippe(
      tester,
      find.text('3 Tage'),
      meldung: 'Tages-Chip im Onboarding nicht gefunden.',
    );
    await _tippe(
      tester,
      find.text('Weiter'),
      meldung: 'Weiter-Button (Training) nicht gefunden.',
    );
    await _warteBis(
      tester,
      () => find.text('Deine Ausgangsdaten').evaluate().isNotEmpty,
      meldung: 'Körperseite des Onboardings nicht erreicht.',
    );
    // Gewicht, Größe, Alter und Geschlecht sind aus dem Preset vorbefüllt.
    await _tippe(
      tester,
      find.text('Weiter'),
      meldung: 'Weiter-Button (Körper) nicht gefunden.',
    );
    await _warteBis(
      tester,
      () =>
          find.text('Wie möchtest du dich ernähren?').evaluate().isNotEmpty,
      meldung: 'Ernährungsseite des Onboardings nicht erreicht.',
    );
    await _tippe(
      tester,
      find.text('Weiter'),
      meldung: 'Weiter-Button (Ernährung) nicht gefunden.',
    );
    await _warteBis(
      tester,
      () => find.text('Dein VRTX ist bereit').evaluate().isNotEmpty,
      meldung: 'Abschlussseite des Onboardings nicht erreicht.',
    );
    await _tippe(
      tester,
      find.text('VRTX starten'),
      meldung: 'Start-Button am Onboarding-Ende nicht gefunden.',
    );
    await _warteBis(
      tester,
      () => find.byType(AppShell).evaluate().isNotEmpty,
      meldung: 'AppShell nach dem Onboarding nicht erreicht.',
    );
    expect(find.byType(AppShell), findsOneWidget);
    await _foto(binding, tester, '02-start');
    // ignore: avoid_print
    print('SMOKE_STATION_OK=onboarding');

    // --- Station b: Tab Training -----------------------------------------
    await _tabTippen(
      tester,
      ['Training'],
      meldung: 'Tab „Training“ in der Navigation nicht gefunden.',
    );
    await _warteBis(
      tester,
      () => find.byType(TrainingHubScreen).evaluate().isNotEmpty,
      meldung: 'TrainingHubScreen nach Tabwechsel nicht sichtbar.',
    );
    expect(find.byType(TrainingHubScreen), findsOneWidget);
    await _foto(binding, tester, '03-training');
    // ignore: avoid_print
    print('SMOKE_STATION_OK=training');

    // --- Station c: Ernährung, Hinzufügen-Flow öffnen --------------------
    await _tabTippen(
      tester,
      ['Ernährung', 'Essen', 'Food', 'Nutrition'],
      meldung: 'Tab „Ernährung“ in der Navigation nicht gefunden.',
    );
    await _warteBis(
      tester,
      () => find.byType(ErnaehrungScreen).evaluate().isNotEmpty,
      meldung: 'ErnaehrungScreen nach Tabwechsel nicht sichtbar.',
    );
    expect(find.byType(ErnaehrungScreen), findsOneWidget);
    await _foto(binding, tester, '04-ernaehrung');

    await _tippe(
      tester,
      find.byTooltip('Frühstück hinzufügen'),
      meldung: 'Hinzufügen-Button der ersten Mahlzeit-Sektion nicht da.',
    );
    await _warteBis(
      tester,
      () =>
          find
              .byKey(const Key('erfassen_mahlzeit_sheet'))
              .evaluate()
              .isNotEmpty,
      meldung: 'Erfassen-BottomSheet (erfassen_mahlzeit_sheet) blieb aus.',
    );
    await _tippe(
      tester,
      find.text('Suchen oder manuell'),
      meldung: 'Eintrag „Suchen oder manuell“ im BottomSheet nicht da.',
    );
    await _warteBis(
      tester,
      () => find.byType(HinzufuegenScreen).evaluate().isNotEmpty,
      meldung: 'HinzufuegenScreen nach „Suchen oder manuell“ nicht da.',
    );
    expect(find.byType(HinzufuegenScreen), findsOneWidget);
    await _foto(binding, tester, '05-hinzufuegen');
    // Nicht tester.pageBack(): Das sucht den Back-Button über den
    // englischen Tooltip „Back“ und läuft mit deutscher Material-Locale
    // ins Leere. Der BackButton-Typ ist sprachunabhängig.
    await _tippe(
      tester,
      find.byType(BackButton),
      meldung: 'Zurück-Button des HinzufuegenScreen nicht gefunden.',
    );
    await _warteBis(
      tester,
      () => find.byType(HinzufuegenScreen).evaluate().isEmpty,
      meldung: 'HinzufuegenScreen ließ sich nicht wieder schließen.',
    );
    // ignore: avoid_print
    print('SMOKE_STATION_OK=ernaehrung-hinzufuegen');

    // --- Station d: Training → Cardio → TrackingScreen -------------------
    await _tabTippen(
      tester,
      ['Training'],
      meldung: 'Tab „Training“ (für Cardio) nicht gefunden.',
    );
    await _warteBis(
      tester,
      () => find.byType(TrainingHubScreen).evaluate().isNotEmpty,
      meldung: 'TrainingHubScreen für Cardio nicht sichtbar.',
    );
    final cardioSchalter = find.descendant(
      of: find.byWidgetPredicate((w) => w is SegmentedButton<String>),
      matching: find.text('Cardio'),
    );
    await _tippe(
      tester,
      cardioSchalter,
      meldung: 'Cardio-Umschalter im TrainingHub nicht gefunden.',
    );
    await _tippe(
      tester,
      find.text('Laufen'),
      meldung: 'Aktivitäts-Kachel „Laufen“ im Cardio-Bereich nicht da.',
    );
    await _warteBis(
      tester,
      () => find.byType(TrackingScreen).evaluate().isNotEmpty,
      meldung: 'TrackingScreen nach Kachel-Tap nicht geöffnet.',
    );
    expect(find.byType(TrackingScreen), findsOneWidget);
    await _foto(binding, tester, '06-cardio-tracking');
    // Der TrackingScreen hat keinen BackButton, sondern ein eigenes
    // Schließen-Icon in der AppBar (pageBack() würde ins Leere laufen).
    await _tippe(
      tester,
      find.descendant(
        of: find.byType(TrackingScreen),
        matching: find.byIcon(Icons.close),
      ),
      meldung: 'Schließen-Icon im TrackingScreen nicht gefunden.',
    );
    await _warteBis(
      tester,
      () => find.byType(TrackingScreen).evaluate().isEmpty,
      meldung: 'TrackingScreen ließ sich nicht wieder schließen.',
    );
    // ignore: avoid_print
    print('SMOKE_STATION_OK=cardio-tracking');

    // ignore: avoid_print
    print('SMOKE_DURCHKICK_OK');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('Einstellungen: Konto-Bereich im Konto-Modus', (tester) async {
    tester.platformDispatcher.localeTestValue = const Locale('de');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    SharedPreferences.setMockInitialValues({
      'settings_version': 2,
      'auth_mode': 'passwort',
      'onboarding_completed': true,
      'onboarding_version': 1,
      'display_name': 'Smoke Test',
      'gewicht_kg': 80.0,
      'groesse_cm': 180.0,
      'alter': 30,
    });
    // Falls die SharedPreferences-Instanz noch Werte des ersten Szenarios
    // zwischenspeichert: Preset notfalls direkt über die Instanz schreiben.
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString('auth_mode') != 'passwort') {
      await prefs.clear();
      await prefs.setInt('settings_version', 2);
      await prefs.setString('auth_mode', 'passwort');
      await prefs.setBool('onboarding_completed', true);
      await prefs.setInt('onboarding_version', 1);
      await prefs.setString('display_name', 'Smoke Test');
      await prefs.setDouble('gewicht_kg', 80.0);
      await prefs.setDouble('groesse_cm', 180.0);
      await prefs.setInt('alter', 30);
    }
    mockSecureStorage({});

    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final api = ApiClient(
      client: MockClient(
        (_) async => http.Response(jsonEncode(<String, dynamic>{}), 200),
      ),
    );
    addTearDown(api.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dbProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(api),
        ],
        child: const VrtxApp(sprachVorgabe: Locale('de')),
      ),
    );
    await _warteBis(
      tester,
      () => find.byType(AppShell).evaluate().isNotEmpty,
      meldung: 'AppShell im Konto-Modus-Szenario nicht erreicht.',
    );
    try {
      await binding.convertFlutterSurfaceToImage();
    } catch (_) {
      // Oberfläche wurde im ersten Szenario bereits umgestellt.
    }

    // --- Station e: Einstellungen → Gruppe Konto --------------------------
    await _tippe(
      tester,
      find.byKey(const Key('einstellungen_action')),
      meldung: 'Einstellungen-Button (einstellungen_action) nicht da.',
    );
    await _warteBis(
      tester,
      () => find.byType(EinstellungenScreen).evaluate().isNotEmpty,
      meldung: 'EinstellungenScreen wurde nicht geöffnet.',
    );
    expect(find.byType(EinstellungenScreen), findsOneWidget);
    await _foto(binding, tester, '07-einstellungen');

    await _tippe(
      tester,
      find.byKey(const Key('einstellungen_gruppe_konto')),
      meldung: 'Einstellungs-Gruppe „konto“ nicht gefunden.',
    );
    await _warteBis(
      tester,
      () =>
          find
              .byKey(const Key('settings_daten_wiederherstellen'))
              .evaluate()
              .isNotEmpty,
      meldung:
          'Button settings_daten_wiederherstellen im Konto-Bereich fehlt.',
    );
    expect(
      find.byKey(const Key('settings_daten_wiederherstellen')),
      findsOneWidget,
    );
    await tester.ensureVisible(
      find.byKey(const Key('settings_daten_wiederherstellen')),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await _foto(binding, tester, '08-einstellungen-konto');
    // ignore: avoid_print
    print('SMOKE_STATION_OK=einstellungen-konto');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  });
}
