import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/util.dart';
import '../data/api.dart';
import '../data/garmin.dart';
import 'app_state.dart';
import 'garmin.dart';
import 'health_connect.dart';
import 'lade_robustheit.dart';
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
  bool reiheLaden = true,
  bool tiefenBackfillPruefen = true,
}) async {
  final e = ref.read(einstellungenProvider);
  final api = ref.read(apiClientProvider);
  if (!e.garminVerbunden || !api.bereit) return null;
  ref.read(garminLetzterSyncProvider.notifier).state = null;
  try {
    final ergebnis = GarminSyncErgebnis.fromJson(
      await mitWiederholung(
        () => api.garminSync(tage: tage, zeitlimit: zeitlimit),
        maxVersuche: 3,
      ),
    );
    ref.read(garminLetzterSyncProvider.notifier).state = ergebnis;
    ref.read(garminFehlerProvider.notifier).state = ergebnis.ok
        ? null
        : ergebnis.kurzmeldung;
    ref.invalidate(garminStatusProvider);
    ref.invalidate(garminAktivitaetenProvider);
    ref.invalidate(gesundheitHeuteProvider);
    await ref.read(gesundheitHeuteProvider.future);
    if (reiheLaden) {
      try {
        await garminReiheUebernehmen(ref);
      } catch (_) {
        // Die Reihe ist eine Ergänzung; der Sync selbst bleibt erfolgreich.
        // Der Fehler wird aber sichtbar gemacht statt still geschluckt —
        // sonst wirkt es für den Nutzer wie „Garmin lädt keine Historie"
        // (Geräte-Test 2027-01-01).
        if (ref.read(garminFehlerProvider) == null) {
          ref.read(garminFehlerProvider.notifier).state =
              'Der gespeicherte Garmin-Verlauf konnte nicht in die App übernommen werden. Bitte später erneut synchronisieren.';
        }
      }
    }
    // Health Connect läuft beim Gesundheits-Sync mit und füllt nur
    // Lücken (Garmin bleibt führend). Ohne Berechtigung/Gerät stiller
    // No-op; Fehler hier dürfen den Garmin-Sync nicht kippen.
    try {
      await healthConnectSynchronisierenMitBackfill(ref);
    } catch (_) {
      // Health Connect ist eine optionale Zusatzquelle.
    }
    if (!ergebnis.ok) {
      ref.read(garminFehlerProvider.notifier).state = ergebnis.kurzmeldung;
    }
    if (ergebnis.ok &&
        tiefenBackfillPruefen &&
        !ref.read(einstellungenProvider).garminBackfillErledigt) {
      // Fehler-Strings und Exceptions werden bewusst nicht als Sync-Fehler
      // angezeigt: Der optionale Backfill soll keinen Banner auslösen. Das
      // Flag bleibt dann falsch, damit ein späterer Sync es erneut versucht.
      try {
        final fehler = await garminHistorieLaden(ref);
        if (fehler == null) {
          final aktuell = ref.read(einstellungenProvider);
          await ref
              .read(einstellungenProvider.notifier)
              .speichern(aktuell.kopie(garminBackfillErledigt: true));
        }
      } catch (_) {
        // Wie bei einem Fehler-String: still bleiben und später erneut versuchen.
      }
    }
    return ergebnis;
  } catch (fehler) {
    ref.read(garminFehlerProvider.notifier).state = fehler is ApiException
        ? fehler.meldung
        : 'Garmin ist derzeit nicht erreichbar. Lokale Daten bleiben verfügbar.';
    rethrow;
  }
}

/// Überträgt die beim Server gespeicherte Garmin-Reihe in die lokale
/// Datenbank, damit der Verlauf unabhängig vom Öffnungstag der App sichtbar
/// ist. Vorhandene Nicht-null-Werte werden durch leere Serverfelder nicht
/// gelöscht. Die Funktion fragt ausschließlich den VRTX-Server ab und startet
/// keinen externen Garmin-Abruf. Sie funktioniert auch bei getrennter Garmin-
/// Verbindung, solange ein VRTX-Konto angemeldet ist.
Future<GarminReiheErgebnis> garminReiheUebernehmen(WidgetRef ref) async {
  final e = ref.read(einstellungenProvider);
  final api = ref.read(apiClientProvider);
  if (!e.authModus.istKonto || !api.bereit) {
    return const GarminReiheErgebnis(tage: 0, schlafTage: 0);
  }
  final heute = ymd(clock.now());
  final von = ymd(clock.now().subtract(const Duration(days: 366)));
  final antwort = await api.garminReihe(von, heute);
  final db = ref.read(dbProvider);
  final tageJeTag = <String, Map<String, dynamic>>{};
  final schlafJeTag = <String, Map<String, dynamic>>{};
  final tageRoh = antwort['tage'];
  if (tageRoh is List) {
    for (final eintrag in tageRoh) {
      if (eintrag is! Map) continue;
      final tag = Map<String, dynamic>.from(eintrag);
      final datum = datumKurz(tag['datum']);
      if (datum == null) continue;
      tag['datum'] = datum;
      tageJeTag[datum] = tag;
    }
  }
  final schlafRoh = antwort['schlaf'];
  if (schlafRoh is List) {
    for (final eintrag in schlafRoh) {
      if (eintrag is! Map) continue;
      final schlaf = Map<String, dynamic>.from(eintrag);
      final datum = datumKurz(schlaf['datum']);
      if (datum == null) continue;
      schlaf['datum'] = datum;
      schlafJeTag[datum] = schlaf;
    }
  }
  final alleTage = {...tageJeTag.keys, ...schlafJeTag.keys}.toList()..sort();
  var schlafTage = 0;
  for (final datum in alleTage) {
    final schlaf = schlafJeTag[datum];
    await db.gesundheitTagSpeichern(
      healthTagAusServer(
        tageJeTag[datum] ?? {'datum': datum},
        schlaf,
        clock.now(),
      ),
      quelle: quelleGarmin,
    );
    if (schlaf != null) schlafTage += 1;
  }
  ref.invalidate(gesundheitReiheProvider);
  ref.invalidate(gesundheitHeuteProvider);
  ref.invalidate(umsatzMessungProvider);
  return GarminReiheErgebnis(
    tage: alleTage.length,
    schlafTage: schlafTage,
    erstesDatum: alleTage.isEmpty ? null : alleTage.first,
    letztesDatum: alleTage.isEmpty ? null : alleTage.last,
  );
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
        tiefenBackfillPruefen: false,
      );
      if (ergebnis == null) {
        return 'Historie konnte nicht geladen werden. Bitte später erneut versuchen.';
      }
    } catch (fehler) {
      return fehler is ApiException
          ? fehler.meldung
          : 'Garmin ist derzeit nicht erreichbar. Bereits geladene Tage bleiben gespeichert.';
    }
  }
  fortschritt?.call('Garmin-Historie: Übernehme die Reihe.');
  try {
    final reihe = await garminReiheUebernehmen(ref);
    if (reihe.tage == 0) {
      return 'Garmin hat für diesen Zeitraum keine Verlaufsdaten geliefert. Bereits gespeicherte lokale Werte bleiben unverändert.';
    }
  } catch (fehler) {
    return fehler is ApiException
        ? fehler.meldung
        : 'Der geladene Verlauf konnte nicht lokal übernommen werden. Bitte später erneut versuchen.';
  }
  final e = ref.read(einstellungenProvider);
  if (!e.garminHistorieGeladen) {
    await ref
        .read(einstellungenProvider.notifier)
        .speichern(e.kopie(garminHistorieGeladen: true));
  }
  return null;
}

Future<void> appDiensteStarten(WidgetRef ref) async {
  final e = ref.read(einstellungenProvider);
  if (!e.initialisiert ||
      e.authModus == AuthModus.unbestimmt ||
      !e.onboardingAbgeschlossen) {
    return;
  }
  await Future.wait([pushUngesichert(ref), profilSynchronisieren(ref)]);
  // Health Connect auch ohne Garmin-Verbindung mitlaufen lassen (füllt
  // nur Lücken, stiller No-op ohne Berechtigung).
  try {
    await healthConnectSynchronisierenMitBackfill(ref);
  } catch (_) {
    // Optionale Zusatzquelle; lokale Daten bleiben in jedem Fall nutzbar.
  }
  if (e.garminVerbunden) {
    try {
      await garminReiheUebernehmen(ref);
    } catch (_) {
      // Sichtbar machen statt still schlucken (s. o.); der Serverbestand
      // wird beim nächsten Start/manuellem Laden erneut übernommen.
      if (ref.read(garminFehlerProvider) == null) {
        ref.read(garminFehlerProvider.notifier).state =
            'Der gespeicherte Garmin-Verlauf konnte nicht in die App übernommen werden. Bitte später erneut synchronisieren.';
      }
    }
    try {
      await garminSynchronisieren(ref, reiheLaden: false);
    } catch (_) {
      // Gesperrte oder abgelaufene Garmin-Sessions stören lokale Daten nicht.
      // garminSynchronisieren hat den Grund bereits in garminFehlerProvider
      // abgelegt, wo ihn die Gesundheits-Ansicht anzeigt.
    }
    // Einmaliger automatischer Historie-Backfill: Bisher lud die App die
    // Garmin-Historie nur über den manuellen Knopf im Gesundheits-Screen;
    // ohne ihn blieben Verlauf und Diagramme leer, obwohl der Server die
    // Tage längst hatte (Geräte-Test 2027-01-01). Der Lauf ist idempotent
    // (der Server überspringt frische Tage) und setzt am Ende das Flag
    // garminHistorieGeladen, läuft also pro Installation genau einmal.
    final aktuell = ref.read(einstellungenProvider);
    if (aktuell.garminVerbunden && !aktuell.garminHistorieGeladen) {
      try {
        final fehler = await garminHistorieLaden(ref);
        if (fehler != null && ref.read(garminFehlerProvider) == null) {
          ref.read(garminFehlerProvider.notifier).state = fehler;
        }
      } catch (_) {
        // Backfill ist ein Hintergrund-Komfort; Fehler zeigt der nächste
        // manuelle Lauf im Gesundheits-Screen mit Fortschrittsmeldung.
      }
    }
  }
}

/// Startet nach Login, Onboarding und Rückkehr in die App genau einen Lauf.
void diensteBeiBedarfStarten(
  WidgetRef ref,
  Einstellungen? alt,
  Einstellungen neu,
) {
  final frischBereit =
      neu.initialisiert &&
      neu.authModus != AuthModus.unbestimmt &&
      neu.onboardingAbgeschlossen;
  if (!frischBereit) return;
  final neuBetreten =
      alt == null ||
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

final letzteStilleAktualisierungProvider = StateProvider<DateTime?>(
  (_) => null,
);

Future<void> stilleAktualisierung(WidgetRef ref) async {
  final letzte = ref.read(letzteStilleAktualisierungProvider);
  final jetzt = clock.now();
  if (letzte != null && jetzt.difference(letzte) < const Duration(minutes: 2)) {
    return;
  }
  ref.read(letzteStilleAktualisierungProvider.notifier).state = jetzt;
  try {
    await healthConnectSynchronisierenMitBackfill(ref);
  } catch (_) {
    // Gespeicherte Werte bleiben sichtbar; der naechste Trigger versucht es erneut.
  }
  try {
    final e = ref.read(einstellungenProvider);
    final api = ref.read(apiClientProvider);
    if (e.authModus.istKonto && api.bereit) {
      await garminReiheUebernehmen(ref);
    }
  } catch (_) {
    // Die stille Server-Aktualisierung meldet keine transienten Ladefehler.
  }
}
