import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/util.dart';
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
  Duration? zeitlimit,
}) async {
  final e = ref.read(einstellungenProvider);
  final api = ref.read(apiClientProvider);
  if (!e.garminVerbunden || !api.bereit) return null;
  ref.read(garminLetzterSyncProvider.notifier).state = null;
  try {
    final ergebnis = GarminSyncErgebnis.fromJson(
      await api.garminSync(tage: tage, zeitlimit: zeitlimit),
    );
    ref.read(garminLetzterSyncProvider.notifier).state = ergebnis;
    ref.read(garminFehlerProvider.notifier).state =
        ergebnis.ok ? null : ergebnis.kurzmeldung;
    ref.invalidate(garminStatusProvider);
    ref.invalidate(garminAktivitaetenProvider);
    ref.invalidate(gesundheitHeuteProvider);
    await ref.read(gesundheitHeuteProvider.future);
    try {
      await garminReiheUebernehmen(ref);
    } catch (_) {
      // Die Reihe ist eine Ergänzung; der Sync selbst bleibt erfolgreich.
    }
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

/// Überträgt die beim Server gespeicherte Garmin-Reihe in die lokale
/// Datenbank, damit der Verlauf unabhängig vom Öffnungstag der App sichtbar
/// ist. Frischere lokale Selbstmessungen werden von Garmin-Tagen überlagert,
/// das ist beabsichtigt: Garmin-Tage tragen ihre eigene Quelle im Datensatz.
Future<void> garminReiheUebernehmen(WidgetRef ref) async {
  final e = ref.read(einstellungenProvider);
  final api = ref.read(apiClientProvider);
  if (!e.garminVerbunden || !api.bereit) return;
  final heute = ymd(clock.now());
  final von = ymd(clock.now().subtract(const Duration(days: 366)));
  final antwort = await api.garminReihe(von, heute);
  final db = ref.read(dbProvider);
  final schlafJeTag = <String, Map<String, dynamic>>{};
  final schlafRoh = antwort['schlaf'];
  if (schlafRoh is List) {
    for (final eintrag in schlafRoh) {
      if (eintrag is Map) {
        final datum = eintrag['datum'];
        if (datum is String) {
          schlafJeTag[datum.substring(0, 10)] =
              Map<String, dynamic>.from(eintrag);
        }
      }
    }
  }
  final tageRoh = antwort['tage'];
  if (tageRoh is List) {
    for (final eintrag in tageRoh) {
      if (eintrag is! Map) continue;
      final tag = Map<String, dynamic>.from(eintrag);
      final datum = tag['datum'];
      if (datum is! String) continue;
      await db.gesundheitTagSpeichern(
        healthTagAusServer(
          tag,
          schlafJeTag[datum.substring(0, 10)],
          clock.now(),
        ),
      );
    }
  }
  ref.invalidate(gesundheitReiheProvider);
  ref.invalidate(umsatzMessungProvider);
}

/// Lädt die Garmin-Historie in Schritten von 60 Tagen bis zum Server-Maximum
/// von 365 Tagen und übernimmt die Reihe anschließend lokal. Frisch
/// gespeicherte Tage werden serverseitig übersprungen; jedes Fenster füllt
/// nur den verbleibenden Rest. Rückgabe null bedeutet Erfolg.
Future<String?> garminHistorieLaden(
  WidgetRef ref, {
  void Function(String meldung)? fortschritt,
}) async {
  const fenster = [60, 120, 180, 240, 300, 365];
  for (final tage in fenster) {
    fortschritt?.call('Garmin-Historie: Lade Fenster bis $tage Tage.');
    try {
      final ergebnis = await garminSynchronisieren(
        ref,
        tage: tage,
        zeitlimit: const Duration(minutes: 10),
      );
      if (ergebnis == null) {
        return 'Historie konnte nicht geladen werden. Bitte später erneut versuchen.';
      }
    } catch (_) {
      return 'Garmin ist derzeit nicht erreichbar. Bereits geladene Tage bleiben gespeichert.';
    }
  }
  fortschritt?.call('Garmin-Historie: Übernehme die Reihe.');
  await garminReiheUebernehmen(ref);
  final e = ref.read(einstellungenProvider);
  if (!e.garminHistorieGeladen) {
    await ref
        .read(einstellungenProvider.notifier)
        .speichern(e.kopie(garminHistorieGeladen: true));
  }
  return null;
}

Future<void> _garminHistorieLadenIgnore(WidgetRef ref) async {
  try {
    await garminHistorieLaden(ref);
  } catch (_) {
    // Der nächste App-Start versucht den Historie-Aufbau erneut.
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
  ]);
  if (e.garminVerbunden) {
    await _garminSynchronisierenIgnore(ref);
    if (!e.garminHistorieGeladen) {
      await _garminHistorieLadenIgnore(ref);
    }
  }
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
