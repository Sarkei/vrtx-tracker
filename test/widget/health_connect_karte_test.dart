import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/health_connect.dart';
import 'package:vrtx_tracker/data/health_connect.dart';
import 'package:vrtx_tracker/state/health_connect.dart';
import 'package:vrtx_tracker/ui/einstellungen/health_connect_karte.dart';

import 'test_harness.dart';

class _FakeQuelle implements HealthConnectQuelle {
  final bool verfuegbarWert;
  final bool berechtigtWert;
  final HealthConnectSdkZustand? zustandWert;
  bool angefragt = false;

  _FakeQuelle({
    this.verfuegbarWert = true,
    this.berechtigtWert = true,
    this.zustandWert,
  });

  @override
  Future<bool> verfuegbar() async => verfuegbarWert;

  @override
  Future<HealthConnectSdkZustand> sdkZustand() async =>
      zustandWert ??
      (verfuegbarWert
          ? HealthConnectSdkZustand.verfuegbar
          : HealthConnectSdkZustand.appFehlt);

  @override
  Future<bool> berechtigungVorhanden() async => berechtigtWert;

  @override
  Future<bool> berechtigungAnfragen() async {
    angefragt = true;
    return true;
  }

  @override
  Future<HealthConnectLeseergebnis<HealthRohWert>> werteLesen(
    DateTime von,
    DateTime bis,
  ) async => const HealthConnectLeseergebnis<HealthRohWert>();

  @override
  Future<HealthConnectLeseergebnis<HealthAktivitaet>> aktivitaetenLesen(
    DateTime von,
    DateTime bis,
  ) async => const HealthConnectLeseergebnis<HealthAktivitaet>();
}

void main() {
  testWidgets('aktive Quelle zeigt Sync-Button und Aktiv-Status', (
    tester,
  ) async {
    await pumpMitEinstellungen(
      tester,
      const Scaffold(body: HealthConnectKarte()),
      overrides: [healthConnectQuelleProvider.overrideWithValue(_FakeQuelle())],
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('settings_health_connect_karte')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('settings_health_connect_sync')),
      findsOneWidget,
    );
    expect(find.textContaining('Verbunden'), findsOneWidget);
  });

  testWidgets('fehlende Berechtigung zeigt Anfragen-Button', (tester) async {
    final quelle = _FakeQuelle(berechtigtWert: false);
    await pumpMitEinstellungen(
      tester,
      const Scaffold(body: HealthConnectKarte()),
      overrides: [healthConnectQuelleProvider.overrideWithValue(quelle)],
    );
    await tester.pumpAndSettle();
    final button = find.byKey(
      const Key('settings_health_connect_berechtigung'),
    );
    expect(button, findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(quelle.angefragt, isTrue);
  });

  testWidgets('nicht verfügbar zeigt Hinweis ohne Buttons', (tester) async {
    await pumpMitEinstellungen(
      tester,
      const Scaffold(body: HealthConnectKarte()),
      overrides: [
        healthConnectQuelleProvider.overrideWithValue(
          _FakeQuelle(verfuegbarWert: false),
        ),
      ],
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('nicht verfügbar'), findsOneWidget);
    expect(find.byKey(const Key('settings_health_connect_sync')), findsNothing);
  });

  testWidgets('Update-Zustand zeigt eigenen Hinweis statt „nicht verfügbar"', (
    tester,
  ) async {
    await pumpMitEinstellungen(
      tester,
      const Scaffold(body: HealthConnectKarte()),
      overrides: [
        healthConnectQuelleProvider.overrideWithValue(
          _FakeQuelle(
            verfuegbarWert: false,
            zustandWert: HealthConnectSdkZustand.updateNoetig,
          ),
        ),
      ],
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('braucht ein Update'), findsOneWidget);
    expect(find.byKey(const Key('settings_health_connect_sync')), findsNothing);
  });

  testWidgets('letzter Sync und Fehler werden aus den Einstellungen gezeigt', (
    tester,
  ) async {
    await pumpMitEinstellungen(
      tester,
      const Scaffold(body: HealthConnectKarte()),
      einstellungen: const {
        'hc_letzter_sync': '2026-01-02T03:04:00',
        'hc_letzte_datensaetze': 42,
        'hc_letzter_fehler': 'Timeout',
      },
      overrides: [healthConnectQuelleProvider.overrideWithValue(_FakeQuelle())],
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('settings_health_connect_letzter_sync')),
      findsOneWidget,
    );
    expect(
      find.text('Letzter Abruf: 02.01.2026 03:04 · 42 Datensätze'),
      findsOneWidget,
    );
    expect(find.text('Letzter Fehler: Timeout'), findsOneWidget);
  });
}
