import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/fasten.dart';

/// Persistenz des Intervallfasten-Timers (C8).
///
/// Bewusste Entscheidung gegen eine neue Drift-Tabelle und gegen
/// einen Eintrag im zentralen Einstellungen-Objekt: Der Timer ist
/// rein lokaler, nicht synchronisierter Zustand (Startzeitpunkt +
/// Zielstunden). Er folgt dem C7-Muster der Einkaufsliste: ein
/// JSON-String in den SharedPreferences (vgl.
/// `garmin_profil_vorschlag` in settings.dart). Serialisierung und
/// tolerantes Lesen liegen in core/fasten.dart. Folge: Der Timer
/// überlebt einen App-Neustart, ist aber gerätelokal und nicht Teil
/// von Sync oder Backup.
const fastenPrefsSchluessel = 'fasten_v1';

class FastenNotifier extends Notifier<FastenZustand> {
  SharedPreferences? _prefs;
  bool _geladen = false;

  @override
  FastenZustand build() => const FastenZustand();

  /// Lädt den gespeicherten Zustand einmalig. Von der Karte beim
  /// Öffnen aufgerufen; mehrfache Aufrufe sind harmlos.
  Future<void> laden() async {
    if (_geladen) return;
    _geladen = true;
    _prefs ??= await SharedPreferences.getInstance();
    state = fastenZustandAusJson(_prefs!.getString(fastenPrefsSchluessel));
  }

  Future<void> _speichern() async {
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.setString(
      fastenPrefsSchluessel,
      fastenZustandZuJson(state),
    );
  }

  /// Startet das Fasten ab jetzt mit dem aktuell gewählten Ziel.
  Future<void> starten() async {
    await laden();
    state = FastenZustand(start: clock.now(), zielStunden: state.zielStunden);
    await _speichern();
  }

  /// Beendet das laufende Fasten; die Zielauswahl bleibt bestehen.
  Future<void> stoppen() async {
    await laden();
    state = FastenZustand(zielStunden: state.zielStunden);
    await _speichern();
  }

  /// Wählt ein anderes Fastenziel (16:8, 18:6 oder 20:4). Bei
  /// laufendem Fasten verschiebt sich dadurch die Zielzeit, der
  /// Start bleibt unverändert. Werte außerhalb von [fastenZiele]
  /// werden ignoriert.
  Future<void> zielSetzen(int stunden) async {
    await laden();
    if (!fastenZiele.any((ziel) => ziel.stunden == stunden)) return;
    if (stunden == state.zielStunden) return;
    state = FastenZustand(start: state.start, zielStunden: stunden);
    await _speichern();
  }
}

final fastenProvider = NotifierProvider<FastenNotifier, FastenZustand>(
  FastenNotifier.new,
);
