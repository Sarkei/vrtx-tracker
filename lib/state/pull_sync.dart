import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/sync_pull.dart';
import '../core/util.dart';
import '../data/api.dart';
import '../data/db.dart';
import 'app_state.dart';
import 'settings.dart';

part 'pull_sync_ernaehrung.dart';
part 'pull_sync_koerper.dart';
part 'pull_sync_training.dart';

/// Ergebnis eines Sync-Pulls (F4): Zähler für die Rückmeldung an den Nutzer.
class PullErgebnis {
  final int uebernommen;
  final int uebersprungen;
  final int loeschungen;
  final String? serverZeit;

  const PullErgebnis({
    required this.uebernommen,
    required this.uebersprungen,
    required this.loeschungen,
    this.serverZeit,
  });

  String get zusammenfassung =>
      '$uebernommen Einträge übernommen, $loeschungen Löschungen angewendet, '
      '$uebersprungen Einträge übersprungen (lokaler Stand neuer oder bereits gelöscht).';
}

int? _i(Object? v) =>
    v == null ? null : (v is int ? v : num.tryParse('$v')?.toInt());
double? _d(Object? v) => v == null
    ? null
    : (v is num ? v.toDouble() : num.tryParse('$v')?.toDouble());
String? _t(Object? v) => v?.toString();
bool? _b(Object? v) => v is bool ? v : null;

/// JSON-Wert der Serverantwort als lokaler JSON-Text: Text bleibt Text,
/// Objekte/Listen (Postgres `jsonb`) werden kodiert.
String? _jsonText(Object? v) {
  if (v == null) return null;
  if (v is String) return v;
  if (v is Map || v is List) return jsonEncode(v);
  return v.toString();
}

/// Defensives Lesen einer Entitätsgruppe: Nur Map-Zeilen zählen,
/// unbekannte oder falsch typisierte Gruppen ergeben eine leere Liste.
List<Map<String, dynamic>> _liste(Object? v) => v is List
    ? [
        for (final e in v)
          if (e is Map<String, dynamic>) e,
      ]
    : const [];

/// Value nur setzen, wenn ein Wert vorliegt (sonst greift der
/// Spalten-Standard bzw. bleibt der Bestand unverändert).
Value<T> _wert<T>(T? v) => v == null ? Value.absent() : Value(v);

class _PullKontext {
  final AppDb db;
  final int? userId;

  /// Tombstones der Antwort: Schlüssel `entity_type|entity_id`.
  final Map<String, DateTime> tombstones;

  /// Server-ID → lokale ID der eigenen Lebensmittel (für Tagebuch/Items).
  final Map<int, int> lebensmittelIds = {};

  /// Server-ID → clientId der Supplements (für Supplement-Logs).
  final Map<int, String> supplementClientIds = {};

  int uebernommen = 0;
  int uebersprungen = 0;
  int loeschungen = 0;

  _PullKontext(this.db, this.userId, this.tombstones);
}

/// F7-Konfliktentscheidung für eine eingehende Zeile (siehe
/// `lib/core/sync_pull.dart`): eingehende Zeit ist `updated_at`,
/// ersatzweise `created_at` bzw. `aktualisiert`.
SyncKonfliktErgebnis _entscheidung(
  _PullKontext k, {
  required String entityTyp,
  required String clientId,
  required Map<String, dynamic> zeile,
  DateTime? bestandUpdated,
  DateTime? bestandDeleted,
}) {
  return entscheideSyncKonflikt(
    eingehend:
        pullZeit(zeile['updated_at']) ??
        pullZeit(zeile['created_at']) ??
        pullZeit(zeile['aktualisiert']),
    bestandUpdated: bestandUpdated,
    bestandDeleted: bestandDeleted,
    tombstone: k.tombstones['$entityTyp|$clientId'],
  );
}

/// Holt Daten vom eigenen Server und spielt sie lokal ein (F4).
///
/// Mit `voll: true` wird der vollständige Stand geholt (Wiederherstellung),
/// sonst ab dem in den Einstellungen gespeicherten `seit`-Wert
/// (`Einstellungen.letzterPullSeit`). Jede Zeile durchläuft die
/// F7-Konfliktregel: Lokale neuere Daten und lokale Löschungen gewinnen
/// gegen ältere Serverstände. Nach Erfolg wird die `serverZeit` der
/// Antwort als neuer `seit`-Wert persistiert.
Future<PullErgebnis> datenVomServerHolen(
  WidgetRef ref, {
  bool voll = false,
}) async {
  final db = ref.read(dbProvider);
  final api = ref.read(apiClientProvider);
  final e = ref.read(einstellungenProvider);
  if (!api.bereit) {
    throw const ApiException(
      'Für die Wiederherstellung wird ein VRTX-Konto benötigt.',
      0,
    );
  }
  final seit = voll || e.letzterPullSeit.isEmpty ? null : e.letzterPullSeit;
  final antwort = await api.pullSync(seit: seit);
  final serverZeit = _t(antwort['serverZeit']) ?? _t(antwort['seit']);
  final daten = antwort['daten'];
  if (daten is! Map<String, dynamic>) {
    throw const ApiException('Die Serverantwort enthält keine Pull-Daten.', 0);
  }

  final ergebnis = await pullDatenEinspielen(db, e.userId, daten);

  if (serverZeit != null && serverZeit.isNotEmpty) {
    await ref
        .read(einstellungenProvider.notifier)
        .pullSeitSpeichern(serverZeit);
  }
  final mitServerZeit = PullErgebnis(
    uebernommen: ergebnis.uebernommen,
    uebersprungen: ergebnis.uebersprungen,
    loeschungen: ergebnis.loeschungen,
    serverZeit: serverZeit,
  );
  ref.read(syncStatusProvider.notifier).state =
      'Wiederherstellung: ${mitServerZeit.zusammenfassung}';
  return mitServerZeit;
}

/// Spielt eine vollständige Pull-Datenmenge (`daten`-Objekt im Format von
/// `server/src/pull-export.ts`) lokal ein: jede Zeile durchläuft die
/// F7-Konfliktregel, Kindzeilen werden vollständig ersetzt, Tombstones
/// zuletzt angewendet. Wird vom Server-Pull ([datenVomServerHolen]) und
/// vom lokalen Backup-Import (C3, `lib/state/backup_sync.dart`) gemeinsam
/// genutzt, damit beide Wege exakt dieselbe Einspiel-Logik teilen.
Future<PullErgebnis> pullDatenEinspielen(
  AppDb db,
  int? userId,
  Map<String, dynamic> daten,
) async {
  final tombstoneZeilen = _liste(daten['tombstones']);
  final tombstones = <String, DateTime>{};
  for (final z in tombstoneZeilen) {
    final typ = _t(z['entity_type']);
    final id = _t(z['entity_id']);
    final zeit = pullZeit(z['deleted_at']);
    if (typ == null || id == null || zeit == null) continue;
    final schluessel = '$typ|$id';
    final alt = tombstones[schluessel];
    if (alt == null || zeit.isAfter(alt)) tombstones[schluessel] = zeit;
  }

  final k = _PullKontext(db, userId, tombstones);
  // Reihenfolge: Lebensmittel zuerst (IDs für Tagebuch/Items), Supplements
  // vor ihren Logs (Server-ID → clientId), Garmin-Schlaf wird über das
  // Datum mit den Garmin-Tagen zusammengeführt. Unbekannte Gruppen der
  // Antwort werden ignoriert.
  await _pullLebensmittel(k, _liste(daten['lebensmittel']));
  await _pullSessions(k, _liste(daten['sessions']));
  await _pullCardio(k, _liste(daten['cardio']));
  await _pullTagebuch(k, _liste(daten['tagebuch']));
  await _pullTrainingsvorlagen(k, _liste(daten['trainingsvorlagen']));
  await _pullMahlzeitenvorlagen(k, _liste(daten['mahlzeitenvorlagen']));
  await _pullTagesvorlagen(k, _liste(daten['tagesvorlagen']));
  await _pullSupplements(k, _liste(daten['supplements']));
  await _pullSupplementLogs(k, _liste(daten['supplementLogs']));
  await _pullKoerper(k, _liste(daten['koerper']));
  await _pullUmfaenge(k, _liste(daten['koerperUmfaenge']));
  await _pullVerletzungen(k, _liste(daten['verletzungen']));
  await _pullCardioPlaene(k, _liste(daten['cardioPlaene']));
  await _pullCardioRouten(k, _liste(daten['cardioRouten']));
  await _pullReadiness(k, _liste(daten['readinessChecks']));
  await _pullGarmin(
    k,
    _liste(daten['garminTage']),
    _liste(daten['garminSchlaf']),
  );
  // Garmin-Aktivitäten haben keine lokale Tabelle (die Anzeige läuft über
  // die Garmin-API des Servers) und werden nicht übernommen.
  k.uebersprungen += _liste(daten['garminAktivitaeten']).length;
  await _pullTombstonesAnwenden(k, tombstoneZeilen);

  return PullErgebnis(
    uebernommen: k.uebernommen,
    uebersprungen: k.uebersprungen,
    loeschungen: k.loeschungen,
  );
}
