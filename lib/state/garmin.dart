import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/garmin.dart';
import 'settings.dart';

/// Letzter manueller oder automatischer Sync-Lauf in dieser App-Sitzung.
final garminLetzterSyncProvider = StateProvider<GarminSyncErgebnis?>(
  (ref) => null,
);

/// Serverseitiger Verbindungs- und Fehlerstatus. Ein Statusfehler blockiert
/// nicht die lokalen Gesundheitsdaten.
final garminStatusProvider = FutureProvider<GarminStatus?>((ref) async {
  final einstellungen = ref.watch(einstellungenProvider);
  final api = ref.watch(apiClientProvider);
  if (!einstellungen.garminVerbunden || !api.bereit) return null;
  return GarminStatus.fromJson(await api.garminStatus());
});

/// Gespeicherte Garmin-Aktivitäten inklusive der serverseitig angereicherten
/// Details. Die Liste bleibt bei einem Sync-Teilausfall weiter lesbar.
final garminAktivitaetenProvider = FutureProvider<List<GarminAktivitaet>>((
  ref,
) async {
  final einstellungen = ref.watch(einstellungenProvider);
  final api = ref.watch(apiClientProvider);
  if (!einstellungen.authModus.istKonto || !api.bereit) {
    return const <GarminAktivitaet>[];
  }
  return garminAktivitaetenAusJson(await api.garminAktivitaeten(tage: 30));
});
