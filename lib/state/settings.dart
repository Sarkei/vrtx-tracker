import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/api.dart';

/// Einstellungen: Server-URL, Account-Token, Garmin-Zustand, Erinnerungen,
/// Hell-Standard mit Dunkel-Schalter (Dauervorgabe).
class Einstellungen {
  final String serverUrl;
  final String token;
  final String email;
  final bool dunkel;
  final bool garminVerbunden;
  final int kalorienZiel;
  final double gewichtKg;
  final double groesseCm;
  final int alter;
  final bool wieMann;
  final bool erinnereTraining;
  final String trainingsZeit; // HH:MM
  final bool erinnereWasser;
  final Einstellungen({
    this.serverUrl = '',
    this.token = '',
    this.email = '',
    this.dunkel = false,
    this.garminVerbunden = false,
    this.kalorienZiel = 2400,
    this.gewichtKg = 80,
    this.groesseCm = 180,
    this.alter = 22,
    this.wieMann = true,
    this.erinnereTraining = false,
    this.trainingsZeit = '18:00',
    this.erinnereWasser = false,
  });

  Einstellungen kopie({
    String? serverUrl,
    String? token,
    String? email,
    bool? dunkel,
    bool? garminVerbunden,
    int? kalorienZiel,
    double? gewichtKg,
    double? groesseCm,
    int? alter,
    bool? wieMann,
    bool? erinnereTraining,
    String? trainingsZeit,
    bool? erinnereWasser,
  }) =>
      Einstellungen(
        serverUrl: serverUrl ?? this.serverUrl,
        token: token ?? this.token,
        email: email ?? this.email,
        dunkel: dunkel ?? this.dunkel,
        garminVerbunden: garminVerbunden ?? this.garminVerbunden,
        kalorienZiel: kalorienZiel ?? this.kalorienZiel,
        gewichtKg: gewichtKg ?? this.gewichtKg,
        groesseCm: groesseCm ?? this.groesseCm,
        alter: alter ?? this.alter,
        wieMann: wieMann ?? this.wieMann,
        erinnereTraining: erinnereTraining ?? this.erinnereTraining,
        trainingsZeit: trainingsZeit ?? this.trainingsZeit,
        erinnereWasser: erinnereWasser ?? this.erinnereWasser,
      );
}

class EinstellungenNotifier extends Notifier<Einstellungen> {
  late SharedPreferences _prefs;
  bool _geladen = false;

  @override
  Einstellungen build() {
    _laden();
    return Einstellungen();
  }

  Future<void> _laden() async {
    if (_geladen) return;
    _prefs = await SharedPreferences.getInstance();
    _geladen = true;
    state = Einstellungen(
      serverUrl: _prefs.getString('server_url') ?? '',
      token: _prefs.getString('token') ?? '',
      email: _prefs.getString('email') ?? '',
      dunkel: _prefs.getBool('dunkel') ?? false,
      garminVerbunden: _prefs.getBool('garmin_verbunden') ?? false,
      kalorienZiel: _prefs.getInt('kalorien_ziel') ?? 2400,
      gewichtKg: _prefs.getDouble('gewicht_kg') ?? 80,
      groesseCm: _prefs.getDouble('groesse_cm') ?? 180,
      alter: _prefs.getInt('alter') ?? 22,
      wieMann: _prefs.getBool('wie_mann') ?? true,
      erinnereTraining: _prefs.getBool('erinnere_training') ?? false,
      trainingsZeit: _prefs.getString('trainings_zeit') ?? '18:00',
      erinnereWasser: _prefs.getBool('erinnere_wasser') ?? false,
    );
  }

  Future<void> speichern(Einstellungen neu) async {
    state = neu;
    if (!_geladen) await _laden();
    await _prefs.setString('server_url', neu.serverUrl);
    await _prefs.setString('token', neu.token);
    await _prefs.setString('email', neu.email);
    await _prefs.setBool('dunkel', neu.dunkel);
    await _prefs.setBool('garmin_verbunden', neu.garminVerbunden);
    await _prefs.setInt('kalorien_ziel', neu.kalorienZiel);
    await _prefs.setDouble('gewicht_kg', neu.gewichtKg);
    await _prefs.setDouble('groesse_cm', neu.groesseCm);
    await _prefs.setInt('alter', neu.alter);
    await _prefs.setBool('wie_mann', neu.wieMann);
    await _prefs.setBool('erinnere_training', neu.erinnereTraining);
    await _prefs.setString('trainings_zeit', neu.trainingsZeit);
    await _prefs.setBool('erinnere_wasser', neu.erinnereWasser);
  }

  Future<void> abmelden() async {
    await speichern(state.kopie(token: '', email: '', garminVerbunden: false));
  }
}

final einstellungenProvider =
    NotifierProvider<EinstellungenNotifier, Einstellungen>(EinstellungenNotifier.new);

final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient();
  ref.listen(einstellungenProvider, (alt, neu) {
    client.konfiguriere(url: neu.serverUrl, token: neu.token);
  }, fireImmediately: true);
  ref.onDispose(client.dispose);
  return client;
});

final themeModusProvider = Provider<ThemeMode>((ref) {
  final e = ref.watch(einstellungenProvider);
  return e.dunkel ? ThemeMode.dark : ThemeMode.light;
});
