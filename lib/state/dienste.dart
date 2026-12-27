import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/api.dart';
import '../data/garmin.dart';
import 'app_state.dart';
import 'garmin.dart';
import 'settings.dart';

/// Überträgt ein lokal abgeschlossenes Profil, ohne die lokale Nutzung bei
/// einem Offline-Fehler zu blockieren. Der ausstehende Stand bleibt erhalten.
Future<void> profilSynchronisieren(WidgetRef ref) async {
  final e = ref.read(einstellungenProvider);
  final api = ref.read(apiClientProvider);
  if (!e.profilSyncAusstehend || !e.authModus.istKonto || !api.bereit) return;
  try {
    await api.profilSpeichern(e.profil.toJson());
    await ref.read(einstellungenProvider.notifier).profilSyncErledigt();
  } on ApiException {
    // Der nächste App-Start oder manuelle Sync versucht es erneut.
  }
}

Future<GarminSyncErgebnis?> garminSynchronisieren(
  WidgetRef ref, {
  int tage = 14,
}) async {
  final e = ref.read(einstellungenProvider);
  final api = ref.read(apiClientProvider);
  if (!e.garminVerbunden || !api.bereit) return null;
  ref.read(garminLetzterSyncProvider.notifier).state = null;
  try {
    final ergebnis = GarminSyncErgebnis.fromJson(
      await api.garminSync(tage: tage),
    );
    ref.read(garminLetzterSyncProvider.notifier).state = ergebnis;
    ref.read(garminFehlerProvider.notifier).state =
        ergebnis.ok ? null : ergebnis.kurzmeldung;
    ref.invalidate(garminStatusProvider);
    ref.invalidate(garminAktivitaetenProvider);
    ref.invalidate(gesundheitHeuteProvider);
    await ref.read(gesundheitHeuteProvider.future);
    if (!ergebnis.ok) {
      ref.read(garminFehlerProvider.notifier).state = ergebnis.kurzmeldung;
    }
    return ergebnis;
  } catch (fehler) {
    ref.read(garminFehlerProvider.notifier).state = fehler is ApiException
        ? fehler.meldung
        : 'Garmin ist derzeit nicht erreichbar. Lokale Daten bleiben verfügbar.';
    rethrow;
  }
}

Future<void> _garminSynchronisierenIgnore(WidgetRef ref) async {
  try {
    await garminSynchronisieren(ref);
  } catch (_) {
    // Gesperrte oder abgelaufene Garmin-Sessions stören lokale Daten nicht.
  }
}

Future<void> appDiensteStarten(WidgetRef ref) async {
  final e = ref.read(einstellungenProvider);
  if (!e.initialisiert ||
      e.authModus == AuthModus.unbestimmt ||
      !e.onboardingAbgeschlossen) {
    return;
  }
  await Future.wait([
    pushUngesichert(ref),
    profilSynchronisieren(ref),
    if (e.garminVerbunden) _garminSynchronisierenIgnore(ref),
  ]);
}

/// Startet nach Login, Onboarding und Rückkehr in die App genau einen Lauf.
void diensteBeiBedarfStarten(
    WidgetRef ref, Einstellungen? alt, Einstellungen neu) {
  final frischBereit = neu.initialisiert &&
      neu.authModus != AuthModus.unbestimmt &&
      neu.onboardingAbgeschlossen;
  if (!frischBereit) return;
  final neuBetreten = alt == null ||
      !alt.initialisiert ||
      alt.authModus == AuthModus.unbestimmt ||
      !alt.onboardingAbgeschlossen ||
      alt.userId != neu.userId ||
      alt.authModus != neu.authModus;
  final syncAngefordert =
      neu.profilSyncAusstehend && !(alt?.profilSyncAusstehend ?? false);
  if (neuBetreten || syncAngefordert) {
    unawaited(appDiensteStarten(ref));
  }
}
