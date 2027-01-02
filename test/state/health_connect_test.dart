import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vrtx_tracker/core/health_connect.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/data/health_connect.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/health_connect.dart';
import 'package:vrtx_tracker/state/settings.dart';

import '../widget/test_harness.dart';

/// Fake-Quelle ohne Platform-Channel.
class FakeHealthConnectQuelle implements HealthConnectQuelle {
  bool verfuegbarWert;
  bool berechtigtWert;
  List<HealthRohWert> werte;
  List<HealthAktivitaet> aktivitaeten;
  String? leseFehler;
  final List<DateTime> geleseneVon = [];

  FakeHealthConnectQuelle({
    this.verfuegbarWert = true,
    this.berechtigtWert = true,
    this.werte = const [],
    this.aktivitaeten = const [],
    this.leseFehler,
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
  Future<HealthConnectLeseergebnis<HealthRohWert>> werteLesen(
    DateTime von,
    DateTime bis,
  ) async {
    geleseneVon.add(von);
    if (leseFehler != null) {
      return HealthConnectLeseergebnis<HealthRohWert>(fehler: leseFehler);
    }
    return HealthConnectLeseergebnis<HealthRohWert>(werte: werte);
  }

  @override
  Future<HealthConnectLeseergebnis<HealthAktivitaet>> aktivitaetenLesen(
    DateTime von,
    DateTime bis,
  ) async => HealthConnectLeseergebnis<HealthAktivitaet>(
    werte: aktivitaeten,
    fehler: leseFehler,
  );
}

HealthRohWert _wert(HealthWertArt art, double wert, DateTime zeit) =>
    HealthRohWert(art: art, wert: wert, von: zeit, bis: zeit);

HealthAktivitaet _aktivitaet(DateTime start) => HealthAktivitaet(
  typ: 'lauf',
  start: start,
  ende: start.add(const Duration(minutes: 30)),
  distanzM: 5000,
  kcal: 300,
  hfAvg: 140,
  hfMax: 170,
);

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
    expect(ergebnis.grund, 'keine-berechtigung');
    expect(ergebnis.tageAktualisiert, 0);
    expect(await db.select(db.healthDays).get(), isEmpty);
    expect(
      refErfasst.read(einstellungenProvider).hcLetzterFehler,
      'keine-berechtigung',
    );
  });

  testWidgets('nicht verfügbar ist ebenfalls ein stiller No-op', (
    tester,
  ) async {
    quelle = FakeHealthConnectQuelle(verfuegbarWert: false);
    await aufbau(tester);
    final ergebnis = await healthConnectSynchronisieren(refErfasst);
    expect(ergebnis.aktiv, isFalse);
    expect(ergebnis.grund, 'nicht-verfuegbar');
    expect(await db.select(db.healthDays).get(), isEmpty);
    expect(
      refErfasst.read(einstellungenProvider).hcLetzterFehler,
      'nicht-verfuegbar',
    );
  });

  testWidgets(
    'Merge-Matrix: HC führt Basisdaten, Gewicht bleibt füll-nur-wenn-leer',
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
        quelle: quelleGarmin,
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
      expect(gespeichert.schritte, 9999, reason: 'HC führt das Feld schritte');
      expect(gespeichert.hfMax, 150);
      expect(gespeichert.hfRuhe, 52);
      final status =
          jsonDecode(gespeichert.syncStatusJson!) as Map<String, dynamic>;
      final hc = status['healthConnect'] as Map<String, dynamic>;
      expect(hc['felder'], containsAll(['schritte', 'hfMax', 'hfRuhe']));
      final quellen = status['quellen'] as Map<String, dynamic>;
      expect(quellen['schritte'], 'healthConnect');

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

  testWidgets('Lesefehler wird gemeldet und in den Einstellungen gemerkt', (
    tester,
  ) async {
    quelle = FakeHealthConnectQuelle(leseFehler: 'HC lesen fehlgeschlagen');
    await aufbau(tester);

    final ergebnis = await healthConnectSynchronisieren(refErfasst);

    expect(ergebnis.aktiv, isFalse);
    expect(ergebnis.grund, 'lesefehler');
    expect(ergebnis.fehlerText, 'HC lesen fehlgeschlagen');
    expect(ergebnis.datensaetze, 0);
    expect(await db.select(db.healthDays).get(), isEmpty);
    expect(
      refErfasst.read(einstellungenProvider).hcLetzterFehler,
      'HC lesen fehlgeschlagen',
    );
  });

  testWidgets('Datensatzanzahl und letzter Abruf werden persistiert', (
    tester,
  ) async {
    final jetzt = DateTime.now();
    quelle = FakeHealthConnectQuelle(
      werte: [
        _wert(HealthWertArt.schritte, 1234, jetzt),
        _wert(HealthWertArt.ruhepuls, 55, jetzt),
        _wert(HealthWertArt.gewicht, 82, jetzt),
      ],
    );
    await aufbau(tester);

    final ergebnis = await healthConnectSynchronisieren(refErfasst);

    expect(ergebnis.aktiv, isTrue);
    expect(ergebnis.datensaetze, 3);
    expect(ergebnis.letzterAbruf, isNotNull);
    final einstellungen = refErfasst.read(einstellungenProvider);
    expect(einstellungen.hcLetzterSync, isNotNull);
    expect(einstellungen.hcLetzteDatensaetze, 3);
    expect(einstellungen.hcLetzterFehler, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('hc_letzter_sync'), isNotNull);
    expect(prefs.getInt('hc_letzte_datensaetze'), 3);
  });

  testWidgets('Backfill läuft einmalig mit 90 Tagen, danach mit 14', (
    tester,
  ) async {
    quelle = FakeHealthConnectQuelle();
    await aufbau(tester);

    final erster = await healthConnectSynchronisierenMitBackfill(refErfasst);

    expect(erster.aktiv, isTrue);
    expect(quelle.geleseneVon, hasLength(1));
    expect(
      DateTime.now().difference(quelle.geleseneVon.single).inDays,
      greaterThanOrEqualTo(89),
    );
    expect(refErfasst.read(einstellungenProvider).hcBackfillErledigt, isTrue);

    final zweiter = await healthConnectSynchronisierenMitBackfill(refErfasst);

    expect(zweiter.aktiv, isTrue);
    expect(quelle.geleseneVon, hasLength(2));
    final abstand = DateTime.now().difference(quelle.geleseneVon[1]).inDays;
    expect(abstand, greaterThanOrEqualTo(13));
    expect(abstand, lessThan(14));
  });

  testWidgets('Workout-Import dedupliziert lokale Aktivitäten', (tester) async {
    final basis = DateTime.now().subtract(const Duration(hours: 3));
    quelle = FakeHealthConnectQuelle(
      aktivitaeten: [
        _aktivitaet(basis.add(const Duration(minutes: 5))),
        _aktivitaet(basis.add(const Duration(hours: 2))),
      ],
    );
    await aufbau(tester);
    await db.into(db.cardioActivities).insert(
      CardioActivitiesCompanion.insert(
        clientId: 'lokal-1',
        typ: 'lauf',
        startedAt: basis,
        dauerS: 1200,
        distanzM: 4000,
        notizen: const Value('Lokal'),
        updatedAt: Value(DateTime.now()),
      ),
    );

    final erster = await healthConnectSynchronisieren(refErfasst);

    expect(erster.aktivitaetenImportiert, 1);
    expect(erster.aktivitaetenUebersprungen, 1);
    final nachErstem = await db.select(db.cardioActivities).get();
    final importiert = nachErstem
        .where((a) => a.clientId.startsWith('hc-'))
        .toList();
    expect(importiert, hasLength(1));
    expect(importiert.single.notizen, 'Health Connect');

    final zweiter = await healthConnectSynchronisieren(refErfasst);

    expect(zweiter.aktivitaetenImportiert, 0);
    expect(zweiter.aktivitaetenUebersprungen, 2);
    expect(await db.select(db.cardioActivities).get(), hasLength(2));
  });
}
