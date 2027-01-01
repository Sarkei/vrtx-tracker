import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/health_connect.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/data/health_connect.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/health_connect.dart';

import '../widget/test_harness.dart';

/// Fake-Quelle ohne Platform-Channel.
class FakeHealthConnectQuelle implements HealthConnectQuelle {
  bool verfuegbarWert;
  bool berechtigtWert;
  List<HealthRohWert> werte;

  FakeHealthConnectQuelle({
    this.verfuegbarWert = true,
    this.berechtigtWert = true,
    this.werte = const [],
  });

  @override
  Future<bool> verfuegbar() async => verfuegbarWert;

  @override
  Future<HealthConnectSdkZustand> sdkZustand() async =>
      verfuegbarWert
          ? HealthConnectSdkZustand.verfuegbar
          : HealthConnectSdkZustand.appFehlt;

  @override
  Future<bool> berechtigungVorhanden() async => berechtigtWert;

  @override
  Future<bool> berechtigungAnfragen() async => berechtigtWert;

  @override
  Future<List<HealthRohWert>> werteLesen(DateTime von, DateTime bis) async =>
      werte;
}

HealthRohWert _wert(HealthWertArt art, double wert, DateTime zeit) =>
    HealthRohWert(art: art, wert: wert, von: zeit, bis: zeit);

void main() {
  late AppDb db;
  late FakeHealthConnectQuelle quelle;
  late WidgetRef refErfasst;

  Future<void> aufbau(WidgetTester tester) async {
    db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpMitEinstellungen(
      tester,
      Consumer(
        builder: (context, ref, _) {
          refErfasst = ref;
          return const SizedBox.shrink();
        },
      ),
      einstellungen: const {
        'auth_mode': 'lokal',
        'onboarding_completed': true,
      },
      overrides: [
        dbProvider.overrideWithValue(db),
        healthConnectQuelleProvider.overrideWithValue(quelle),
      ],
    );
  }

  testWidgets('ohne Berechtigung ist der Sync ein stiller No-op', (
    tester,
  ) async {
    quelle = FakeHealthConnectQuelle(berechtigtWert: false);
    await aufbau(tester);
    final ergebnis = await healthConnectSynchronisieren(refErfasst);
    expect(ergebnis.aktiv, isFalse);
    expect(ergebnis.tageAktualisiert, 0);
    expect(await db.select(db.healthDays).get(), isEmpty);
  });

  testWidgets('nicht verfügbar ist ebenfalls ein stiller No-op', (
    tester,
  ) async {
    quelle = FakeHealthConnectQuelle(verfuegbarWert: false);
    await aufbau(tester);
    final ergebnis = await healthConnectSynchronisieren(refErfasst);
    expect(ergebnis.aktiv, isFalse);
    expect(await db.select(db.healthDays).get(), isEmpty);
  });

  testWidgets(
    'Merge: Garmin-Werte bleiben, Lücken werden gefüllt, Provenienz notiert',
    (tester) async {
      final heute = DateTime.now();
      final tag = AppDb.ymdString(heute);
      quelle = FakeHealthConnectQuelle(
        werte: [
          _wert(HealthWertArt.schritte, 9999, heute),
          _wert(HealthWertArt.herzfrequenz, 150, heute),
          _wert(HealthWertArt.ruhepuls, 52, heute),
          _wert(HealthWertArt.gewicht, 80.5, heute),
        ],
      );
      await aufbau(tester);
      // Garmin-Bestand: Schritte vorhanden, HF/Gewicht fehlen.
      await db.gesundheitTagSpeichern(
        HealthDaysCompanion.insert(
          tagYmd: tag,
          schritte: const Value(8000),
          aktualisiert: DateTime.now().subtract(const Duration(hours: 1)),
        ),
      );
      await db.koerperSpeichern(
        KoerperLogsCompanion.insert(
          tagYmd: tag,
          wasserMl: const Value(750),
          updatedAt: DateTime.now(),
        ),
      );

      final ergebnis = await healthConnectSynchronisieren(refErfasst);
      expect(ergebnis.tageAktualisiert, 1);
      expect(ergebnis.gewichtTage, 1);

      final gespeichert = await (db.select(
        db.healthDays,
      )..where((t) => t.tagYmd.equals(tag))).getSingle();
      expect(gespeichert.schritte, 8000, reason: 'Garmin bleibt führend');
      expect(gespeichert.hfMax, 150);
      expect(gespeichert.hfRuhe, 52);
      final status =
          jsonDecode(gespeichert.syncStatusJson!) as Map<String, dynamic>;
      final hc = status['healthConnect'] as Map<String, dynamic>;
      expect(hc['felder'], containsAll(['hfMax', 'hfRuhe']));
      expect(hc['felder'], isNot(contains('schritte')));

      final koerper = await (db.select(
        db.koerperLogs,
      )..where((t) => t.tagYmd.equals(tag))).getSingle();
      expect(koerper.gewichtKg, 80.5);
      expect(koerper.wasserMl, 750, reason: 'Wasser bleibt erhalten');
    },
  );

  testWidgets('vorhandenes Gewicht wird nicht überschrieben', (tester) async {
    final heute = DateTime.now();
    final tag = AppDb.ymdString(heute);
    quelle = FakeHealthConnectQuelle(
      werte: [_wert(HealthWertArt.gewicht, 99.9, heute)],
    );
    await aufbau(tester);
    await db.koerperSpeichern(
      KoerperLogsCompanion.insert(
        tagYmd: tag,
        gewichtKg: const Value(81.0),
        updatedAt: DateTime.now(),
      ),
    );
    final ergebnis = await healthConnectSynchronisieren(refErfasst);
    expect(ergebnis.gewichtTage, 0);
    final koerper = await db.select(db.koerperLogs).getSingle();
    expect(koerper.gewichtKg, 81.0);
  });
}
