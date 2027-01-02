import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:clock/clock.dart';

import '../core/gesundheit_merge.dart';
import '../core/util.dart';
import '../data/api.dart';
import '../data/db.dart';
import 'settings.dart';

export '../core/gesundheit_merge.dart' show quelleGarmin;
export 'koerper_state.dart';
export 'push_sync.dart';
export 'training_state.dart';

final dbProvider = Provider<AppDb>((ref) {
  final e = ref.watch(einstellungenProvider);
  final datei = e.authModus == AuthModus.unbestimmt
      ? 'vrtx_local.sqlite'
      : e.datenbankDatei;
  final db = AppDb.offen(dateiName: datei);
  ref.onDispose(db.close);
  return db;
});

/* ------------------------------------------------------------- Garmin */

int? _i(Object? v) =>
    v == null ? null : (v is int ? v : num.tryParse('$v')?.toInt());
double? _d(Object? v) => v == null
    ? null
    : (v is num ? v.toDouble() : num.tryParse('$v')?.toDouble());
String? _t(Object? v) => v?.toString();

final garminFehlerProvider = StateProvider<String?>((ref) => null);
/// Fehler des reinen Heute-Serverabrufs (Vital-Screen). Getrennt vom
/// garminFehlerProvider, damit ein transienter Abruffehler nicht als
/// Sync-Fehler kleben bleibt; wird bei Erfolg wieder gelöscht.
final heuteServerFehlerProvider = StateProvider<String?>((ref) => null);
final syncStatusProvider = StateProvider<String>((ref) => '');

/// Übernimmt einen Garmin-Tag aus der Server-API in die lokale Datenbank.
/// Die Schlüssel entsprechen den Server-Spalten von garmin_tage und
/// garmin_schlaf; sie sind für Einzelabruf und Reihe identisch.
HealthDaysCompanion healthTagAusServer(
  Map<String, dynamic> tag,
  Map<String, dynamic>? schlaf, [
  DateTime? jetzt,
]) {
  final zeit = jetzt ?? clock.now();
  final datum = datumKurz(tag['datum']);
  if (datum == null) {
    throw FormatException('Ungültiges Garmin-Datum', tag['datum']);
  }
  return HealthDaysCompanion.insert(
    tagYmd: datum,
    datenBis: Value(_t(tag['daten_bis'])),
    schritte: Value(_i(tag['schritte'])),
    distanzM: Value(_i(tag['distanz_m'])),
    etagen: Value(_i(tag['etagen'])),
    kcalAktiv: Value(_i(tag['kcal_aktiv'])),
    kcalGesamt: Value(_i(tag['kcal_gesamt'])),
    kcalRuhe: Value(_i(tag['kcal_ruhe'])),
    hfRuhe: Value(_i(tag['hf_ruhe'])),
    hfMin: Value(_i(tag['hf_min'])),
    hfMax: Value(_i(tag['hf_max'])),
    stressAvg: Value(_i(tag['stress_avg'])),
    stressMax: Value(_i(tag['stress_max'])),
    bbMax: Value(_i(tag['body_battery_max'])),
    bbMin: Value(_i(tag['body_battery_min'])),
    spo2: Value(_d(tag['spo2_tag'])),
    atem: Value(_d(tag['atem_tag'])),
    hrv: Value(_d(tag['hrv'])),
    hrvStatus: Value(_t(tag['hrv_status'])),
    vo2max: Value(_d(tag['vo2max'])),
    fitnessAlter: Value(_i(tag['fitness_alter'])),
    readiness: Value(_i(tag['readiness'])),
    readinessLevel: Value(_t(tag['readiness_level'])),
    trainingsStatus: Value(_t(tag['training_status'])),
    fitnessTrend: Value(_d(tag['fitness_trend'])),
    schlafDauerS: Value(_i(schlaf?['dauer_s'])),
    schlafScore: Value(_i(schlaf?['score'])),
    schlafQualitaet: Value(_t(schlaf?['qualitaet'])),
    tiefS: Value(_i(schlaf?['tief_s'])),
    leichtS: Value(_i(schlaf?['leicht_s'])),
    remS: Value(_i(schlaf?['rem_s'])),
    wachS: Value(_i(schlaf?['wach_s'])),
    schlafStress: Value(_d(schlaf?['schlaf_stress'])),
    schlafHf: Value(_d(schlaf?['schlaf_hf'])),
    spo2Nacht: Value(_d(schlaf?['spo2_nacht'])),
    atemNacht: Value(_d(schlaf?['atem_nacht'])),
    aktualisiert: zeit,
  );
}

/// Heutiger Gesundheitswert: vom Server holen (der hält die Garmin-Verbindung),
/// in die lokale Datenbank cachen und den Ortsbestand zurückgeben.
final gesundheitHeuteProvider = FutureProvider<HealthDay?>((ref) async {
  final db = ref.watch(dbProvider);
  final api = ref.watch(apiClientProvider);
  final heute = ymd(clock.now());
  final e = ref.watch(einstellungenProvider);
  if (e.garminVerbunden && api.bereit) {
    try {
      final antwort = await api.garminTag(heute);
      final tag = antwort['tag'] as Map<String, dynamic>?;
      final schlaf = antwort['schlaf'] as Map<String, dynamic>?;
      if (tag != null) {
        await db.gesundheitTagSpeichern(
          healthTagAusServer(tag, schlaf, clock.now()),
          quelle: quelleGarmin,
        );
      }
      ref.read(heuteServerFehlerProvider.notifier).state = null;
    } catch (fehler) {
      ref.read(heuteServerFehlerProvider.notifier).state =
          fehler is ApiException && fehler.meldung.isNotEmpty
          ? 'Der heutige Serverstand konnte nicht geladen werden (${fehler.meldung}). Gespeicherte lokale Werte bleiben sichtbar.'
          : 'Der heutige Serverstand konnte nicht geladen werden. Gespeicherte lokale Werte bleiben sichtbar.';
    }
  }
  final reihe = await (db.select(
    db.healthDays,
  )..where((t) => t.tagYmd.equals(heute))).get();
  return reihe.isEmpty ? null : reihe.first;
});

/// Gesundheitsreihe der letzten 30 Tage aus der Ortsdatenbank.
final gesundheitReiheProvider = StreamProvider<List<HealthDay>>((ref) {
  final db = ref.watch(dbProvider);
  final von = ymd(clock.now().subtract(const Duration(days: 365)));
  final query = db.select(db.healthDays)
    ..where((t) => t.tagYmd.isBiggerOrEqualValue(von))
    ..orderBy([(t) => OrderingTerm.asc(t.tagYmd)]);
  return query.watch();
});

/// Gemessener Alltagverbrauch: Durchschnitt der Gesamt-Kalorien
/// vollständiger Vergangenheitstage (ohne heute) aus der lokalen Datenbank.
/// Null, solange weniger als drei Messwerte vorliegen. Grundlage für das
/// dynamische Kalorienziel; ohne Messung greift die Mifflin-Schätzung.
final umsatzMessungProvider = StreamProvider<double?>((ref) {
  final db = ref.watch(dbProvider);
  final heute = ymd(clock.now());
  final query = db.select(db.healthDays)
    ..where(
      (t) =>
          t.tagYmd.isSmallerThanValue(heute) &
          t.kcalGesamt.isBiggerThanValue(0),
    )
    ..orderBy([(t) => OrderingTerm.desc(t.tagYmd)])
    ..limit(7);
  return query.watch().map((tage) {
    if (tage.length < 3) return null;
    final summe = tage.fold<double>(0, (s, tag) => s + (tag.kcalGesamt ?? 0));
    return summe / tage.length;
  });
});

/* --------------------------------------------------------- Ernährung */

final tagebuchProvider = StreamProvider.family<List<DiaryEntry>, String>((
  ref,
  tagYmd,
) {
  final db = ref.watch(dbProvider);
  final query = db.select(db.diaryEntries)
    ..where((t) => t.tagYmd.equals(tagYmd) & t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.asc(t.id)]);
  return query.watch();
});

/* ------------------------------------------------------------ Cardio */

/// Cardio-Verlauf der letzten 365 Tage (F10: Datumsfenster wie bei den
/// übrigen Verlaufs-Providern). Ältere Einheiten bleiben in der Datenbank
/// und im Sync/Backup erhalten, nur die Verlaufs-Abfrage ist gefenstert.
final cardioVerlaufProvider = StreamProvider<List<CardioActivity>>((ref) {
  final db = ref.watch(dbProvider);
  final von = clock.now().subtract(const Duration(days: 365));
  final query = db.select(db.cardioActivities)
    ..where(
      (t) => t.deletedAt.isNull() & t.startedAt.isBiggerOrEqualValue(von),
    )
    ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]);
  return query.watch();
});

final koerperProvider = StreamProvider<KoerperLog?>((ref) {
  final db = ref.watch(dbProvider);
  final heute = ymd(clock.now());
  final query = db.select(db.koerperLogs)..where((t) => t.tagYmd.equals(heute));
  return query.watchSingleOrNull();
});

/// Eigene Körpermessungen im einschließlich heutigen Zeitraum.
final koerperReiheProvider = StreamProvider.family<List<KoerperLog>, int>((
  ref,
  tage,
) {
  final db = ref.watch(dbProvider);
  final von = ymd(clock.now().subtract(Duration(days: tage - 1)));
  final query = db.select(db.koerperLogs)
    ..where((t) => t.tagYmd.isBiggerOrEqualValue(von))
    ..orderBy([(t) => OrderingTerm.asc(t.tagYmd)]);
  return query.watch();
});

/* ------------------------------------------------- Garmin Write-Back */

final writebackStatusProvider = FutureProvider<Map<String, dynamic>>((
  ref,
) async {
  final api = ref.watch(apiClientProvider);
  if (!api.bereit) return {};
  try {
    return await api.writebackStatus();
  } catch (_) {
    return {};
  }
});

/* ------------------------------------------------------------- Strava */

// Paket 2: Strava-Status für die Einstellungen-Karte und die
// Upload-Aktionen. Fehler und „nicht bereit" ergeben eine leere Map —
// die UI blendet die Strava-Elemente dann aus (dormant).
final stravaStatusProvider = FutureProvider<Map<String, dynamic>>((
  ref,
) async {
  final api = ref.watch(apiClientProvider);
  if (!api.bereit) return {};
  try {
    return await api.stravaStatus();
  } catch (_) {
    return {};
  }
});
