import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/einkaufsliste.dart';

/// Persistenz der Einkaufsliste (C7).
///
/// Bewusste Entscheidung gegen eine neue Drift-Tabelle: Ein neues
/// Tabellen-Schema erforderte einen Generator-Lauf für db.g.dart
/// (Datei wird erst in der CI erzeugt) und einen Schema-Bump mit
/// Migration, obwohl die Liste rein lokaler, nicht synchronisierter
/// Arbeitszustand ist. Stattdessen folgt sie dem bestehenden
/// Settings-Muster: ein JSON-String in den SharedPreferences
/// (vgl. `garmin_profil_vorschlag` in settings.dart). Serialisierung
/// und tolerantes Lesen liegen in core/einkaufsliste.dart.
const einkaufslistePrefsSchluessel = 'einkaufsliste_v1';

class EinkaufslisteNotifier extends Notifier<List<EinkaufsEintrag>> {
  SharedPreferences? _prefs;
  bool _geladen = false;

  @override
  List<EinkaufsEintrag> build() => const [];

  /// Lädt die gespeicherte Liste einmalig. Vom Screen beim Öffnen
  /// aufgerufen; mehrfache Aufrufe sind harmlos.
  Future<void> laden() async {
    if (_geladen) return;
    _geladen = true;
    _prefs ??= await SharedPreferences.getInstance();
    state = einkaufslisteAusJson(
      _prefs!.getString(einkaufslistePrefsSchluessel),
    );
  }

  Future<void> _speichern() async {
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.setString(
      einkaufslistePrefsSchluessel,
      einkaufslisteZuJson(state),
    );
  }

  /// Übernimmt Zutaten (z. B. aus gewählten Rezepten) aggregiert in
  /// die bestehende Liste; erledigte Einträge bleiben unberührt.
  Future<void> zutatenUebernehmen(Iterable<EinkaufsZutat> zutaten) async {
    await laden();
    state = einkaufslisteErweitern(state, zutaten);
    await _speichern();
  }

  /// Fügt einen einzelnen (manuell eingegebenen) Eintrag hinzu.
  Future<void> eintragHinzufuegen(EinkaufsZutat zutat) =>
      zutatenUebernehmen([zutat]);

  Future<void> umschalten(int index) async {
    if (index < 0 || index >= state.length) return;
    final neu = [...state];
    neu[index] = neu[index].copyWith(erledigt: !neu[index].erledigt);
    state = neu;
    await _speichern();
  }

  Future<void> entfernen(int index) async {
    if (index < 0 || index >= state.length) return;
    state = [...state]..removeAt(index);
    await _speichern();
  }

  /// Entfernt alle abgehakten Einträge („Erledigte entfernen“).
  Future<void> erledigteEntfernen() async {
    state = [for (final e in state) if (!e.erledigt) e];
    await _speichern();
  }
}

final einkaufslisteProvider =
    NotifierProvider<EinkaufslisteNotifier, List<EinkaufsEintrag>>(
      EinkaufslisteNotifier.new,
    );
