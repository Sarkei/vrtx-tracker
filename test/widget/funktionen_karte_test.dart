import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/services/routing_dienst.dart';
import 'package:vrtx_tracker/services/sprachausgabe.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/schema21_providers.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/state/sprachausgabe_provider.dart';
import 'package:vrtx_tracker/ui/einstellungen/einstellungen_screen.dart';
import 'package:vrtx_tracker/ui/einstellungen/funktionen_karte.dart';

import 'test_harness.dart';

const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
};

class _FakeRoutingDienst extends RoutingDienst {
  final RoutingStatus? antwort;
  final Object? fehler;

  _FakeRoutingDienst(super.api, {this.antwort, this.fehler});

  @override
  Future<RoutingStatus> status() async {
    final fehler = this.fehler;
    if (fehler != null) throw fehler;
    return antwort!;
  }
}

class _FakeSprachausgabe implements Sprachausgabe {
  final bool ergebnis;
  final List<String> texte = [];

  _FakeSprachausgabe(this.ergebnis);

  @override
  bool get initialisiert => true;
  @override
  String? get letzterFehler =>
      ergebnis ? null : 'Keine deutsche Systemstimme gefunden.';
  @override
  Future<bool> initialisieren() async => true;
  @override
  Future<bool> ansagen(String text) async {
    texte.add(text);
    return ergebnis;
  }

  @override
  Future<bool> wiederholen() async => false;

  @override
  Future<void> stoppen() async {}
  @override
  Future<void> dispose() async {}
}

Future<void> _cleanup(WidgetTester tester, ApiClient api) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  api.dispose();
}

void main() {
  testWidgets(
    'Routing-Status und TTS-Test zeigen ehrliche Systemrückmeldungen',
    (tester) async {
      final api = mockApi([], []);
      final routing = _FakeRoutingDienst(
        api,
        antwort: RoutingStatus(
          verfuegbar: true,
          version: '3.5.1',
          hasTiles: true,
          datenStand: DateTime.utc(2026, 12, 31, 8, 30),
        ),
      );
      final tts = _FakeSprachausgabe(true);
      await pumpMitEinstellungen(
        tester,
        const SingleChildScrollView(child: FunktionenKarte()),
        einstellungen: _lokal,
        overrides: [
          routingDienstProvider.overrideWithValue(routing),
          sprachausgabeProvider.overrideWithValue(tts),
        ],
        groesse: const Size(320, 800),
      );

      expect(
        find.textContaining('Zieldistanz ist eine Suchvorgabe'),
        findsOneWidget,
      );
      final routingButton = find.byKey(const Key('routing_status_pruefen'));
      await tester.ensureVisible(routingButton);
      await tester.tap(routingButton);
      await tester.pumpAndSettle();
      expect(find.text('verfügbar'), findsOneWidget);
      expect(find.text('3.5.1'), findsOneWidget);
      expect(find.text('vorhanden'), findsOneWidget);
      expect(find.textContaining('31.12.2026'), findsOneWidget);

      final ttsButton = find.byKey(const Key('tts_test_starten'));
      await tester.ensureVisible(ttsButton);
      await tester.tap(ttsButton);
      await tester.pumpAndSettle();
      expect(tts.texte, ['VRTX Sprachausgabe ist bereit.']);
      expect(
        find.textContaining('Das System hat die Testansage angenommen'),
        findsOneWidget,
      );
      expect(find.textContaining('Hörbarkeit'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _cleanup(tester, api);
    },
  );

  testWidgets('Routing- und TTS-Fehler bleiben sichtbar und blockieren nicht', (
    tester,
  ) async {
    final api = mockApi([], []);
    final routing = _FakeRoutingDienst(
      api,
      fehler: const ApiException(
        'Internes Routing ist nicht konfiguriert.',
        503,
      ),
    );
    final tts = _FakeSprachausgabe(false);
    await pumpMitEinstellungen(
      tester,
      const SingleChildScrollView(child: FunktionenKarte()),
      einstellungen: _lokal,
      overrides: [
        routingDienstProvider.overrideWithValue(routing),
        sprachausgabeProvider.overrideWithValue(tts),
      ],
      groesse: const Size(375, 812),
    );

    final routingButton = find.byKey(const Key('routing_status_pruefen'));
    await tester.ensureVisible(routingButton);
    await tester.tap(routingButton);
    await tester.pumpAndSettle();
    expect(
      find.text('Internes Routing ist nicht konfiguriert.'),
      findsOneWidget,
    );
    final ttsButton = find.byKey(const Key('tts_test_starten'));
    await tester.ensureVisible(ttsButton);
    await tester.tap(ttsButton);
    await tester.pumpAndSettle();
    expect(find.text('Keine deutsche Systemstimme gefunden.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _cleanup(tester, api);
  });

  testWidgets('Einstellungsgruppe enthält Diagnose und Produktgrenzen', (
    tester,
  ) async {
    final api = mockApi([], []);
    final db = AppDb(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    await pumpMitEinstellungen(
      tester,
      const EinstellungenScreen(),
      einstellungen: _lokal,
      overrides: [
        apiClientProvider.overrideWithValue(api),
        dbProvider.overrideWithValue(db),
      ],
      groesse: const Size(375, 812),
    );
    final kachel = find.byKey(const Key('einstellungen_gruppe_funktionen'));
    await tester.ensureVisible(kachel);
    await tester.tap(kachel);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('einstellungen_detail_funktionen')),
      findsOneWidget,
    );
    expect(find.text('Routing und Karten'), findsOneWidget);
    expect(find.text('Deutsche Sprachausgabe'), findsOneWidget);
    expect(
      find.textContaining('Garmin-Daten werden verzögert'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Unter Windows erscheinen Erinnerungen'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await _cleanup(tester, api);
    await db.close();
  });
}
