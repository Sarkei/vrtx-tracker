import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/gesundheit_merge.dart';
import '../core/health_connect.dart';
import '../data/db.dart';
import '../data/health_connect.dart';
import 'app_state.dart';
import 'garmin.dart';
import 'settings.dart';

/// Quelle für Health-Connect-Daten. Tests überschreiben diesen Provider
/// mit einem Fake; die App nutzt die Plugin-Implementierung.
final healthConnectQuelleProvider = Provider<HealthConnectQuelle>(
  (ref) => PluginHealthConnectQuelle(),
);

/// Anzeige-Status für die Einstellungen.
enum HealthConnectStatus {
  nichtVerfuegbar,
  updateNoetig,
  berechtigungFehlt,
  aktiv,
}

final healthConnectStatusProvider = FutureProvider<HealthConnectStatus>((
  ref,
) async {
  final quelle = ref.watch(healthConnectQuelleProvider);
  if (!await quelle.verfuegbar()) {
    final zustand = await quelle.sdkZustand();
    return zustand == HealthConnectSdkZustand.updateNoetig
        ? HealthConnectStatus.updateNoetig
        : HealthConnectStatus.nichtVerfuegbar;
  }
  if (!await quelle.berechtigungVorhanden()) {
    return HealthConnectStatus.berechtigungFehlt;
  }
  return HealthConnectStatus.aktiv;
});

/// Ergebnis eines Health-Connect-Sync-Laufs.
class HealthConnectSyncErgebnis {
  /// Tage, bei denen mindestens ein Feld gefüllt wurde.
  final int tageAktualisiert;

  /// Tage mit neu übernommenem Gewicht oder Körperfett (KoerperLogs).
  final int gewichtTage;

  /// Grund, wenn nichts gelesen wurde (z. B. keine Berechtigung).
  final String? grund;

  /// Zahl der gelesenen Health-Connect-Rohwerte.
  final int datensaetze;

  /// Zeitpunkt des erfolgreichen Abrufs.
  final DateTime? letzterAbruf;

  /// Neu importierte und wegen vorhandener Aktivitäten übersprungene Workouts.
  final int aktivitaetenImportiert;
  final int aktivitaetenUebersprungen;

  /// Sichtbarer Text eines Lesefehlers.
  final String? fehlerText;

  const HealthConnectSyncErgebnis({
    this.tageAktualisiert = 0,
    this.gewichtTage = 0,
    this.grund,
    this.datensaetze = 0,
    this.letzterAbruf,
    this.aktivitaetenImportiert = 0,
    this.aktivitaetenUebersprungen = 0,
    this.fehlerText,
  });

  bool get aktiv => grund == null;
}

/// Liest Health Connect für die letzten [tage] Tage und führt die Daten mit
/// den lokalen Gesundheitsdaten zusammen. Die Merge-Matrix legt je Feld fest, ob
/// Health Connect oder Garmin führt. Die Provenienz wird je Tag in
/// `HealthDays.syncStatusJson` unter dem Schlüssel `healthConnect`
/// vermerkt (geschriebene Felder + Zeitstempel). Gewicht und Körperfett
/// gehen — wie bei der manuellen Erfassung — in die KoerperLogs, ebenfalls
/// nur, wenn für den Tag noch kein jeweiliger Wert vorliegt.
///
/// Ohne verfügbare Health Connect oder ohne Berechtigung ist der Lauf
/// ein No-op (Ergebnis mit [HealthConnectSyncErgebnis.grund]). Lesefehler
/// werden im Ergebnis und in den Einstellungen sichtbar gemacht.
Future<HealthConnectSyncErgebnis> healthConnectSynchronisieren(
  WidgetRef ref, {
  int tage = 14,
}) async {
  final quelle = ref.read(healthConnectQuelleProvider);
  if (!await quelle.verfuegbar()) {
    const grund = 'nicht-verfuegbar';
    await _syncMerken(ref, fehler: grund);
    return const HealthConnectSyncErgebnis(grund: grund);
  }
  if (!await quelle.berechtigungVorhanden()) {
    const grund = 'keine-berechtigung';
    await _syncMerken(ref, fehler: grund);
    return const HealthConnectSyncErgebnis(grund: grund);
  }
  final db = ref.read(dbProvider);
  final jetzt = clock.now();
  final von = DateTime(jetzt.year, jetzt.month, jetzt.day)
      .subtract(Duration(days: tage - 1));
  final bis = jetzt.add(const Duration(minutes: 1));
  final lese = await quelle.werteLesen(von, bis);
  if (lese.hatFehler) {
    await _syncMerken(ref, fehler: lese.fehler);
    return HealthConnectSyncErgebnis(
      grund: 'lesefehler',
      fehlerText: lese.fehler,
    );
  }

  final datensaetze = lese.werte.length;
  final tagWerte = healthTageAggregieren(lese.werte);
  var tageAktualisiert = 0;
  var gewichtTage = 0;
  for (final werte in tagWerte) {
    if (await _tagSchreiben(db, werte, jetzt)) {
      tageAktualisiert += 1;
    }
    if ((werte.gewichtKg != null || werte.koerperFettProzent != null) &&
        await _gewichtFuellen(db, werte, jetzt)) {
      gewichtTage += 1;
    }
  }
  final aktivitaeten = await _aktivitaetenImportieren(
    ref,
    db,
    von,
    bis,
    jetzt,
  );
  if (tageAktualisiert > 0 || gewichtTage > 0) {
    ref.invalidate(gesundheitReiheProvider);
    ref.invalidate(gesundheitHeuteProvider);
    ref.invalidate(koerperProvider);
  }
  if (aktivitaeten.importiert > 0) {
    ref.invalidate(cardioVerlaufProvider);
  }
  await _syncMerken(ref, datensaetze: datensaetze, zeit: jetzt);
  return HealthConnectSyncErgebnis(
    tageAktualisiert: tageAktualisiert,
    gewichtTage: gewichtTage,
    datensaetze: datensaetze,
    letzterAbruf: jetzt,
    aktivitaetenImportiert: aktivitaeten.importiert,
    aktivitaetenUebersprungen: aktivitaeten.uebersprungen,
  );
}

/// Sync-Einstieg mit einmaligem 90-Tage-Backfill: Ist HC aktiv und
/// das Backfill-Flag noch falsch, läuft einmalig der lange Lauf und
/// setzt danach das Flag. Normale Läufe bleiben bei 14 Tagen.
Future<HealthConnectSyncErgebnis> healthConnectSynchronisierenMitBackfill(
  WidgetRef ref,
) async {
  final e = ref.read(einstellungenProvider);
  if (!e.hcBackfillErledigt) {
    final status = await ref.read(healthConnectStatusProvider.future);
    if (status == HealthConnectStatus.aktiv) {
      final erg = await healthConnectSynchronisieren(ref, tage: 90);
      if (erg.aktiv) {
        final aktuell = ref.read(einstellungenProvider);
        await ref
            .read(einstellungenProvider.notifier)
            .speichern(aktuell.kopie(hcBackfillErledigt: true));
      }
      return erg;
    }
  }
  return healthConnectSynchronisieren(ref);
}

Future<void> _syncMerken(
  WidgetRef ref, {
  DateTime? zeit,
  int? datensaetze,
  String? fehler,
}) async {
  final aktuell = ref.read(einstellungenProvider);
  await ref.read(einstellungenProvider.notifier).speichern(
    aktuell.kopie(
      hcLetzterSync: zeit ?? aktuell.hcLetzterSync,
      hcLetzteDatensaetze: datensaetze ?? aktuell.hcLetzteDatensaetze,
      hcLetzterFehler: fehler ?? '',
    ),
  );
}

Value<int?> _intWert(int? wert) =>
    wert == null ? const Value.absent() : Value(wert);

Value<double?> _realWert(double? wert) =>
    wert == null ? const Value.absent() : Value(wert);

/// Schreibt alle vorhandenen HC-Felder über die Merge-Matrix der DB-Schicht.
Future<bool> _tagSchreiben(
  AppDb db,
  HealthTagWerte werte,
  DateTime jetzt,
) async {
  final felder = <String>[
    if (werte.schritte != null) 'schritte',
    if (werte.distanzM != null) 'distanzM',
    if (werte.etagen != null) 'etagen',
    if (werte.kcalAktiv != null) 'kcalAktiv',
    if (werte.kcalGesamt != null) 'kcalGesamt',
    if (werte.kcalRuhe != null) 'kcalRuhe',
    if (werte.hfRuhe != null) 'hfRuhe',
    if (werte.hfMin != null) 'hfMin',
    if (werte.hfMax != null) 'hfMax',
    if (werte.spo2 != null) 'spo2',
    if (werte.atem != null) 'atem',
    if (werte.hrv != null) 'hrv',
    if (werte.vo2max != null) 'vo2max',
    if (werte.schlafDauerS != null) 'schlafDauerS',
    if (werte.tiefS != null) 'tiefS',
    if (werte.leichtS != null) 'leichtS',
    if (werte.remS != null) 'remS',
    if (werte.wachS != null) 'wachS',
  ];
  if (felder.isEmpty) return false;

  await db.gesundheitTagSpeichern(
    HealthDaysCompanion.insert(
      tagYmd: werte.tagYmd,
      schritte: _intWert(werte.schritte),
      distanzM: _intWert(werte.distanzM),
      etagen: _intWert(werte.etagen),
      kcalAktiv: _intWert(werte.kcalAktiv),
      kcalGesamt: _intWert(werte.kcalGesamt),
      kcalRuhe: _intWert(werte.kcalRuhe),
      hfRuhe: _intWert(werte.hfRuhe),
      hfMin: _intWert(werte.hfMin),
      hfMax: _intWert(werte.hfMax),
      spo2: _realWert(werte.spo2),
      atem: _realWert(werte.atem),
      hrv: _realWert(werte.hrv),
      vo2max: _realWert(werte.vo2max),
      schlafDauerS: _intWert(werte.schlafDauerS),
      tiefS: _intWert(werte.tiefS),
      leichtS: _intWert(werte.leichtS),
      remS: _intWert(werte.remS),
      wachS: _intWert(werte.wachS),
      syncStatusJson: const Value.absent(),
      aktualisiert: jetzt,
    ),
    quelle: quelleHealthConnect,
    syncStatusZusatz: {
      'healthConnect': {
        'stand': jetzt.toUtc().toIso8601String(),
        'felder': felder,
      },
      if (werte.kcalGesamt != null)
        'kcalBlock': {
          'quelleName': werte.kcalQuelleName,
          'stand': werte.kcalStand?.toUtc().toIso8601String(),
        },
    },
  );
  return true;
}

/// Gewicht und Körperfett in die KoerperLogs übernehmen — nur, wenn der
/// jeweilige Wert für den Tag noch fehlt. Vorhandene Werte und Wasser
/// bleiben erhalten.
Future<bool> _gewichtFuellen(
  AppDb db,
  HealthTagWerte werte,
  DateTime jetzt,
) async {
  final bestand =
      await (db.select(db.koerperLogs)
            ..where((t) => t.tagYmd.equals(werte.tagYmd)))
          .getSingleOrNull();
  final gewichtFuellen =
      bestand?.gewichtKg == null && werte.gewichtKg != null;
  final fettFuellen =
      bestand?.koerperFettProzent == null && werte.koerperFettProzent != null;
  if (!gewichtFuellen && !fettFuellen) return false;

  await db.koerperSpeichern(
    KoerperLogsCompanion.insert(
      tagYmd: werte.tagYmd,
      gewichtKg: Value(
        gewichtFuellen ? werte.gewichtKg : bestand?.gewichtKg,
      ),
      koerperFettProzent: Value(
        fettFuellen ? werte.koerperFettProzent : bestand?.koerperFettProzent,
      ),
      wasserMl: Value(bestand?.wasserMl),
      updatedAt: jetzt,
    ),
  );
  return true;
}

/// Importiert HC-Aktivitäten und überspringt lokale oder Garmin-Workouts
/// im gleichen zehnminütigen Zeitfenster.
Future<({int importiert, int uebersprungen})> _aktivitaetenImportieren(
  WidgetRef ref,
  AppDb db,
  DateTime von,
  DateTime bis,
  DateTime jetzt,
) async {
  final quelle = ref.read(healthConnectQuelleProvider);
  final akt = await quelle.aktivitaetenLesen(von, bis);
  if (akt.hatFehler) return (importiert: 0, uebersprungen: 0);

  var garminStarts = <DateTime>[];
  final e = ref.read(einstellungenProvider);
  if (e.garminVerbunden) {
    try {
      final liste = await ref.read(garminAktivitaetenProvider.future);
      garminStarts = [for (final g in liste) if (g.start != null) g.start!];
    } catch (_) {
      garminStarts = [];
    }
  }

  var importiert = 0;
  var uebersprungen = 0;
  for (final a in akt.werte) {
    bool nah(DateTime s) => s.difference(a.start).inMinutes.abs() <= 10;
    final lokal = await (db.select(
      db.cardioActivities,
    )..where((t) => t.deletedAt.isNull())).get();
    if (lokal.any((c) => nah(c.startedAt)) || garminStarts.any(nah)) {
      uebersprungen++;
      continue;
    }
    await db.into(db.cardioActivities).insert(
      CardioActivitiesCompanion.insert(
        clientId: 'hc-${a.start.toUtc().toIso8601String()}-${a.typ}',
        typ: a.typ,
        startedAt: a.start,
        dauerS: a.dauerS,
        distanzM: a.distanzM ?? 0.0,
        kcal: Value(a.kcal),
        hfAvg: Value(a.hfAvg),
        hfMax: Value(a.hfMax),
        notizen: const Value('Health Connect'),
        updatedAt: Value(jetzt),
      ),
    );
    importiert++;
  }
  return (importiert: importiert, uebersprungen: uebersprungen);
}
