import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/makro.dart';
import '../core/profil.dart';
import '../data/api.dart';

enum AuthModus { unbestimmt, garmin, passwort, lokal }

extension AuthModusX on AuthModus {
  bool get istKonto => this == AuthModus.garmin || this == AuthModus.passwort;

  String get bezeichnung => switch (this) {
    AuthModus.garmin => 'Garmin-Konto',
    AuthModus.passwort => 'VRTX-Konto',
    AuthModus.lokal => 'Lokales Profil',
    AuthModus.unbestimmt => 'Nicht angemeldet',
  };

  static AuthModus von(String? wert) => AuthModus.values.firstWhere(
    (modus) => modus.name == wert,
    orElse: () => AuthModus.unbestimmt,
  );
}

/// Ladezustand, Konto, Profil und Geräteeinstellungen an einer Stelle.
class Einstellungen {
  static const Object _unveraendert = Object();

  final bool initialisiert;
  final String serverUrl;
  final String token;
  final String email;
  final AuthModus authModus;
  final int? userId;
  final ProfilDaten profil;
  final bool profilHatEigeneAngaben;
  final GarminProfilVorschlag? garminProfilVorschlag;
  final bool garminProfilVorschauFehler;
  final bool onboardingAbgeschlossen;
  final int onboardingVersion;
  final String datenbankDatei;
  final bool profilSyncAusstehend;
  final bool dunkel;
  final String akzent;
  final bool garminVerbunden;
  final String garminEmail;
  final bool hatPasswort;
  final bool erinnereTraining;
  final String trainingsZeit;
  final bool erinnereWasser;
  final bool urlaubsModus;
  final bool garminHistorieGeladen;
  final DateTime? hcLetzterSync;
  final int hcLetzteDatensaetze;
  final String hcLetzterFehler;
  final bool hcBackfillErledigt;
  final bool garminBackfillErledigt;

  /// Serverzeit (`serverZeit`) des letzten erfolgreichen Sync-Pulls (F4).
  /// Leer, solange noch kein Pull lief; dient als `seit`-Wert des nächsten
  /// inkrementellen Pulls.
  final String letzterPullSeit;

  const Einstellungen({
    this.initialisiert = false,
    this.serverUrl = '',
    this.token = '',
    this.email = '',
    this.authModus = AuthModus.unbestimmt,
    this.userId,
    this.profil = const ProfilDaten(),
    this.profilHatEigeneAngaben = false,
    this.garminProfilVorschlag,
    this.garminProfilVorschauFehler = false,
    this.onboardingAbgeschlossen = false,
    this.onboardingVersion = 0,
    this.datenbankDatei = 'vrtx_local.sqlite',
    this.profilSyncAusstehend = false,
    this.dunkel = false,
    this.akzent = 'gruen',
    this.garminVerbunden = false,
    this.garminEmail = '',
    this.hatPasswort = false,
    this.erinnereTraining = false,
    this.trainingsZeit = '18:00',
    this.erinnereWasser = false,
    this.urlaubsModus = false,
    this.garminHistorieGeladen = false,
    this.hcLetzterSync,
    this.hcLetzteDatensaetze = 0,
    this.hcLetzterFehler = '',
    this.hcBackfillErledigt = false,
    this.garminBackfillErledigt = false,
    this.letzterPullSeit = '',
  });

  String get displayName => profil.displayName;
  String get ziel => profil.ziel;
  String get trainingLevel => profil.trainingLevel;
  int get trainingDays => profil.trainingDays;
  int get kalorienZiel => profil.kalorienZiel;
  int? get kalorienOffset => profil.kalorienOffset;
  double get gewichtKg => profil.gewichtKg;
  double get groesseCm => profil.groesseCm;
  int get alter => profil.alter;
  String get geschlecht => profil.geschlecht;
  bool get wieMann => profil.wieMann;
  MakroStyle get makroStyle =>
      makroStyleVonSchluessel(profil.makroStyle) ?? MakroStyle.standard;

  Einstellungen kopie({
    bool? initialisiert,
    String? serverUrl,
    String? token,
    String? email,
    AuthModus? authModus,
    Object? userId = _unveraendert,
    ProfilDaten? profil,
    bool? profilHatEigeneAngaben,
    Object? garminProfilVorschlag = _unveraendert,
    bool? garminProfilVorschauFehler,
    bool? onboardingAbgeschlossen,
    int? onboardingVersion,
    String? datenbankDatei,
    bool? profilSyncAusstehend,
    bool? dunkel,
    String? akzent,
    bool? garminVerbunden,
    String? garminEmail,
    bool? hatPasswort,
    bool? erinnereTraining,
    String? trainingsZeit,
    bool? erinnereWasser,
    bool? urlaubsModus,
    bool? garminHistorieGeladen,
    Object? hcLetzterSync = _unveraendert,
    int? hcLetzteDatensaetze,
    String? hcLetzterFehler,
    bool? hcBackfillErledigt,
    bool? garminBackfillErledigt,
    String? letzterPullSeit,
  }) {
    return Einstellungen(
      initialisiert: initialisiert ?? this.initialisiert,
      serverUrl: serverUrl ?? this.serverUrl,
      token: token ?? this.token,
      email: email ?? this.email,
      authModus: authModus ?? this.authModus,
      userId: identical(userId, _unveraendert) ? this.userId : userId as int?,
      profil: profil ?? this.profil,
      profilHatEigeneAngaben:
          profilHatEigeneAngaben ?? this.profilHatEigeneAngaben,
      garminProfilVorschlag: identical(garminProfilVorschlag, _unveraendert)
          ? this.garminProfilVorschlag
          : garminProfilVorschlag as GarminProfilVorschlag?,
      garminProfilVorschauFehler:
          garminProfilVorschauFehler ?? this.garminProfilVorschauFehler,
      onboardingAbgeschlossen:
          onboardingAbgeschlossen ?? this.onboardingAbgeschlossen,
      onboardingVersion: onboardingVersion ?? this.onboardingVersion,
      datenbankDatei: datenbankDatei ?? this.datenbankDatei,
      profilSyncAusstehend: profilSyncAusstehend ?? this.profilSyncAusstehend,
      dunkel: dunkel ?? this.dunkel,
      akzent: akzent ?? this.akzent,
      garminVerbunden: garminVerbunden ?? this.garminVerbunden,
      garminEmail: garminEmail ?? this.garminEmail,
      hatPasswort: hatPasswort ?? this.hatPasswort,
      erinnereTraining: erinnereTraining ?? this.erinnereTraining,
      trainingsZeit: trainingsZeit ?? this.trainingsZeit,
      erinnereWasser: erinnereWasser ?? this.erinnereWasser,
      urlaubsModus: urlaubsModus ?? this.urlaubsModus,
      garminHistorieGeladen:
          garminHistorieGeladen ?? this.garminHistorieGeladen,
      hcLetzterSync: identical(hcLetzterSync, _unveraendert)
          ? this.hcLetzterSync
          : hcLetzterSync as DateTime?,
      hcLetzteDatensaetze:
          hcLetzteDatensaetze ?? this.hcLetzteDatensaetze,
      hcLetzterFehler: hcLetzterFehler ?? this.hcLetzterFehler,
      hcBackfillErledigt: hcBackfillErledigt ?? this.hcBackfillErledigt,
      garminBackfillErledigt:
          garminBackfillErledigt ?? this.garminBackfillErledigt,
      letzterPullSeit: letzterPullSeit ?? this.letzterPullSeit,
    );
  }
}

class EinstellungenNotifier extends Notifier<Einstellungen> {
  static const _tokenSchluessel = 'vrtx_jwt';
  static const _settingsVersion = 2;
  static const _lokalProfilSchluessel = 'lokal_profil_snapshot';

  late SharedPreferences _prefs;
  final FlutterSecureStorage _secure = const FlutterSecureStorage();
  bool _geladen = false;
  Future<void>? _ladeVorgang;

  @override
  Einstellungen build() {
    unawaited(laden());
    return const Einstellungen();
  }

  Future<void> laden() {
    if (_geladen) return Future.value();
    return _ladeVorgang ??= _laden();
  }

  Future<void> _laden() async {
    _prefs = await SharedPreferences.getInstance();
    // Vor der Token-Migration lesen, damit ein alter Login nicht als Neuinstallation gilt.
    final bestandsschluessel = _prefs.getKeys();
    final alterKlartextToken = _prefs.getString('token') ?? '';
    var token = await _sicherLesen();
    if (token.isEmpty && alterKlartextToken.isNotEmpty) {
      try {
        await _secure.write(key: _tokenSchluessel, value: alterKlartextToken);
        token = alterKlartextToken;
        await _prefs.remove('token');
      } catch (_) {
        // Bestands-Login nicht verlieren, wenn der Geraetespeicher gesperrt ist.
        token = alterKlartextToken;
      }
    } else if (alterKlartextToken.isNotEmpty) {
      await _prefs.remove('token');
    }

    final versionsNummer = _prefs.getInt('settings_version') ?? 0;
    final istBestand = versionsNummer < _settingsVersion;
    final garminVerbunden = _prefs.getBool('garmin_verbunden') ?? false;
    final serverUrl = _prefs.getString('server_url') ?? '';

    var modus = AuthModusX.von(_prefs.getString('auth_mode'));
    var onboarding = _prefs.getBool('onboarding_completed') ?? false;
    var datenbankDatei =
        _prefs.getString('datenbank_datei') ?? 'vrtx_local.sqlite';
    var userId = _prefs.getInt('user_id');
    var hatPasswort = _prefs.getBool('hat_passwort') ?? false;

    if (istBestand) {
      final hatLokaleSpuren =
          bestandsschluessel.isNotEmpty || await _legacyDbVorhanden();
      if (token.isNotEmpty) {
        modus = garminVerbunden ? AuthModus.garmin : AuthModus.passwort;
      } else if (hatLokaleSpuren) {
        modus = AuthModus.lokal;
      } else {
        modus = AuthModus.unbestimmt;
      }
      onboarding = hatLokaleSpuren;
      datenbankDatei = hatLokaleSpuren ? 'vrtx.sqlite' : 'vrtx_local.sqlite';
      userId = _userIdAusJwt(token);
      hatPasswort = token.isNotEmpty && modus == AuthModus.passwort;
    }

    final profil = ProfilDaten(
      displayName: _prefs.getString('display_name') ?? '',
      ziel: zielSchluessel(_prefs.getString('ziel')),
      trainingLevel: _prefs.getString('training_level') ?? 'neu',
      trainingDays: _prefs.getInt('training_days') ?? 3,
      gewichtKg: _prefs.getDouble('gewicht_kg') ?? 80,
      groesseCm: _prefs.getDouble('groesse_cm') ?? 180,
      alter: _prefs.getInt('alter') ?? 22,
      geschlecht:
          _prefs.getString('geschlecht') ??
          ((_prefs.getBool('wie_mann') ?? true) ? 'mann' : 'frau'),
      kalorienZiel: _prefs.getInt('kalorien_ziel') ?? 2400,
      kalorienOffset: _prefs.getInt('kalorien_offset'),
      makroStyle: _prefs.getString('makro_style') ?? 'standard',
    );

    final onboardingVersionBestand =
        _prefs.getInt('onboarding_version') ?? (onboarding ? 1 : 0);
    final eigeneAngabenErkannt =
        onboarding ||
        onboardingVersionBestand > 0 ||
        profil.displayName.trim().isNotEmpty ||
        profil.ziel != 'allgemein' ||
        profil.trainingLevel != 'neu' ||
        profil.trainingDays != 3 ||
        profil.gewichtKg != 80 ||
        profil.groesseCm != 180 ||
        profil.alter != 22 ||
        profil.geschlecht != 'mann' ||
        profil.kalorienZiel != 2400 ||
        profil.kalorienOffset != null;
    final profilHatEigeneAngaben =
        _prefs.getBool('profil_eigene_angaben') ?? eigeneAngabenErkannt;

    final geladen = Einstellungen(
      initialisiert: true,
      serverUrl: serverUrl,
      token: token,
      email: _prefs.getString('email') ?? '',
      authModus: modus,
      userId: userId,
      profil: profil,
      profilHatEigeneAngaben: profilHatEigeneAngaben,
      garminProfilVorschlag: _vorschlagLesen(
        _prefs.getString('garmin_profil_vorschlag'),
      ),
      garminProfilVorschauFehler:
          _prefs.getBool('garmin_profil_vorschau_fehler') ?? false,
      onboardingAbgeschlossen: onboarding,
      onboardingVersion:
          _prefs.getInt('onboarding_version') ?? (onboarding ? 1 : 0),
      datenbankDatei: datenbankDatei,
      profilSyncAusstehend: _prefs.getBool('profil_sync_ausstehend') ?? false,
      dunkel: _prefs.getBool('dunkel') ?? false,
      akzent: _prefs.getString('akzent_farbe') ?? 'gruen',
      garminVerbunden: garminVerbunden,
      garminEmail: _prefs.getString('garmin_email') ?? '',
      hatPasswort: hatPasswort,
      erinnereTraining: _prefs.getBool('erinnere_training') ?? false,
      trainingsZeit: _prefs.getString('trainings_zeit') ?? '18:00',
      erinnereWasser: _prefs.getBool('erinnere_wasser') ?? false,
      urlaubsModus: _prefs.getBool('urlaubs_modus') ?? false,
      garminHistorieGeladen: _prefs.getBool('garmin_historie_geladen') ?? false,
      hcLetzterSync: DateTime.tryParse(
        _prefs.getString('hc_letzter_sync') ?? '',
      ),
      hcLetzteDatensaetze: _prefs.getInt('hc_letzte_datensaetze') ?? 0,
      hcLetzterFehler: _prefs.getString('hc_letzter_fehler') ?? '',
      hcBackfillErledigt: _prefs.getBool('hc_backfill_erledigt') ?? false,
      garminBackfillErledigt:
          _prefs.getBool('garmin_backfill_erledigt') ?? false,
      letzterPullSeit: _prefs.getString('letzter_pull_seit') ?? '',
    );

    if (modus == AuthModus.lokal) {
      try {
        await _lokalProfilSichern(geladen);
      } catch (_) {
        // Der gelesene lokale Bestand bleibt auch ohne Snapshot nutzbar.
      }
    }
    _geladen = true;
    if (istBestand) {
      try {
        await _persistieren(geladen);
      } catch (_) {
        // Der gelesene Bestand bleibt nutzbar; ein spaeteres Speichern meldet Fehler.
      }
    }
    state = geladen;
  }

  Future<bool> _legacyDbVorhanden() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      return File(p.join(dir.path, 'vrtx.sqlite')).existsSync();
    } catch (_) {
      return false;
    }
  }

  Future<String> _sicherLesen() async {
    try {
      return await _secure.read(key: _tokenSchluessel) ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<void> speichern(Einstellungen neu) async {
    await laden();
    await _persistieren(neu);
    state = neu;
  }

  Future<void> _persistieren(Einstellungen neu) async {
    if (neu.userId == null) {
      await _prefs.remove('user_id');
    } else {
      await _prefs.setInt('user_id', neu.userId!);
    }
    await Future.wait([
      _prefs.setInt('settings_version', _settingsVersion),
      _prefs.setString('server_url', neu.serverUrl),
      _prefs.setString('email', neu.email),
      _prefs.setString('auth_mode', neu.authModus.name),
      _prefs.setString('display_name', neu.displayName),
      _prefs.setString('ziel', neu.ziel),
      _prefs.setString('training_level', neu.trainingLevel),
      _prefs.setInt('training_days', neu.trainingDays),
      _prefs.setDouble('gewicht_kg', neu.gewichtKg),
      _prefs.setDouble('groesse_cm', neu.groesseCm),
      _prefs.setInt('alter', neu.alter),
      _prefs.setString('geschlecht', neu.geschlecht),
      _prefs.setBool('wie_mann', neu.wieMann),
      _prefs.setInt('kalorien_ziel', neu.kalorienZiel),
      neu.profil.kalorienOffset == null
          ? _prefs.remove('kalorien_offset')
          : _prefs.setInt('kalorien_offset', neu.profil.kalorienOffset!),
      _prefs.setBool('onboarding_completed', neu.onboardingAbgeschlossen),
      _prefs.setInt('onboarding_version', neu.onboardingVersion),
      _prefs.setString('datenbank_datei', neu.datenbankDatei),
      _prefs.setBool('profil_eigene_angaben', neu.profilHatEigeneAngaben),
      neu.garminProfilVorschlag == null
          ? _prefs.remove('garmin_profil_vorschlag')
          : _prefs.setString(
              'garmin_profil_vorschlag',
              jsonEncode(neu.garminProfilVorschlag!.toJson()),
            ),
      _prefs.setBool(
        'garmin_profil_vorschau_fehler',
        neu.garminProfilVorschauFehler,
      ),
      _prefs.setBool('profil_sync_ausstehend', neu.profilSyncAusstehend),
      _prefs.setBool('dunkel', neu.dunkel),
      _prefs.setString('akzent_farbe', neu.akzent),
      _prefs.setBool('garmin_verbunden', neu.garminVerbunden),
      _prefs.setString('garmin_email', neu.garminEmail),
      _prefs.setBool('hat_passwort', neu.hatPasswort),
      _prefs.setBool('erinnere_training', neu.erinnereTraining),
      _prefs.setString('trainings_zeit', neu.trainingsZeit),
      _prefs.setBool('erinnere_wasser', neu.erinnereWasser),
      _prefs.setBool('urlaubs_modus', neu.urlaubsModus),
      _prefs.setString('makro_style', neu.profil.makroStyle),
      _prefs.setBool('garmin_historie_geladen', neu.garminHistorieGeladen),
      neu.hcLetzterSync == null
          ? _prefs.remove('hc_letzter_sync')
          : _prefs.setString(
              'hc_letzter_sync',
              neu.hcLetzterSync!.toIso8601String(),
            ),
      _prefs.setInt('hc_letzte_datensaetze', neu.hcLetzteDatensaetze),
      _prefs.setString('hc_letzter_fehler', neu.hcLetzterFehler),
      _prefs.setBool('hc_backfill_erledigt', neu.hcBackfillErledigt),
      _prefs.setBool('garmin_backfill_erledigt', neu.garminBackfillErledigt),
      _prefs.setString('letzter_pull_seit', neu.letzterPullSeit),
    ]);
    if (neu.authModus == AuthModus.lokal) {
      await _lokalProfilSichern(neu);
    }
    if (neu.token.isEmpty) {
      await _secure.delete(key: _tokenSchluessel);
    } else {
      await _secure.write(key: _tokenSchluessel, value: neu.token);
    }
    await _prefs.remove('token');
  }

  Future<void> _lokalProfilSichern(Einstellungen e) async {
    await _prefs.setString(
      _lokalProfilSchluessel,
      jsonEncode({
        'profil': e.profil.toJson(),
        'profilHatEigeneAngaben': e.profilHatEigeneAngaben,
        'onboardingAbgeschlossen': e.onboardingAbgeschlossen,
        'onboardingVersion': e.onboardingVersion,
        'datenbankDatei': e.datenbankDatei,
      }),
    );
  }

  _LokalProfilSnapshot? _lokalProfilLesen() {
    final roh = _prefs.getString(_lokalProfilSchluessel);
    if (roh == null || roh.isEmpty) return null;
    try {
      return _LokalProfilSnapshot.fromJson(jsonDecode(roh));
    } catch (_) {
      return null;
    }
  }

  Future<void> lokalStarten() async {
    final snapshot = _lokalProfilLesen();
    final lokalerBestandOhneSnapshot =
        state.authModus == AuthModus.lokal ||
        (state.authModus == AuthModus.unbestimmt &&
            state.datenbankDatei == 'vrtx_local.sqlite' &&
            state.userId == null &&
            state.token.isEmpty);
    final datei =
        snapshot?.datenbankDatei ??
        (state.datenbankDatei == 'vrtx.sqlite' && lokalerBestandOhneSnapshot
            ? 'vrtx.sqlite'
            : 'vrtx_local.sqlite');
    await speichern(
      state.kopie(
        initialisiert: true,
        authModus: AuthModus.lokal,
        token: '',
        email: '',
        userId: null,
        profil:
            snapshot?.profil ??
            (lokalerBestandOhneSnapshot ? state.profil : const ProfilDaten()),
        profilHatEigeneAngaben:
            snapshot?.profilHatEigeneAngaben ??
            (lokalerBestandOhneSnapshot && state.profilHatEigeneAngaben),
        onboardingAbgeschlossen:
            snapshot?.onboardingAbgeschlossen ??
            (lokalerBestandOhneSnapshot && state.onboardingAbgeschlossen),
        onboardingVersion:
            snapshot?.onboardingVersion ??
            (lokalerBestandOhneSnapshot ? state.onboardingVersion : 0),
        datenbankDatei: datei,
        garminVerbunden: false,
        garminEmail: '',
        hatPasswort: false,
        garminProfilVorschlag: null,
        garminProfilVorschauFehler: false,
        profilSyncAusstehend: false,
      ),
    );
  }

  Future<void> authAntwortUebernehmen(
    Map<String, dynamic> antwort,
    AuthModus modus,
  ) async {
    final token = antwort['token'] as String? ?? '';
    final user = _map(antwort['user']);
    final id = _int(user['id']);
    if (token.isEmpty || id == null) {
      throw const ApiException(
        'Der Server hat keine gültige Anmeldung zurückgegeben.',
        0,
      );
    }
    if (state.authModus == AuthModus.lokal) {
      await _lokalProfilSichern(state);
    }
    final serverProfil = _map(user['profile']);
    final anzeigename = user['displayName'] as String? ?? '';
    final onboardingAbgeschlossen = user['onboardingCompleted'] == true;
    final gleicherBenutzer = state.userId == id;
    final hatEigeneAngaben =
        serverProfil.isNotEmpty ||
        anzeigename.trim().isNotEmpty ||
        onboardingAbgeschlossen ||
        (gleicherBenutzer && state.profilHatEigeneAngaben);
    var profil = ProfilDaten.fromJson(
      serverProfil,
      gleicherBenutzer ? state.profil : const ProfilDaten(),
    );
    if (anzeigename.isNotEmpty) {
      profil = profil.copyWith(displayName: anzeigename);
    }

    GarminProfilVorschlag? vorschlag;
    var vorschauFehler = false;
    if (modus == AuthModus.garmin &&
        !hatEigeneAngaben &&
        !onboardingAbgeschlossen) {
      final api = ref.read(apiClientProvider);
      api.konfiguriere(
        url: state.serverUrl,
        token: token,
      );
      try {
        final vorschau = await api.garminProfilVorschau();
        final gelesen = GarminProfilVorschlag.fromJson(vorschau['vorschlag']);
        vorschlag = gelesen.hatAngaben ? gelesen : null;
        final berichte = vorschau['berichte'];
        vorschauFehler =
            berichte is List &&
            berichte.any((bericht) => bericht is Map && bericht['ok'] == false);
        if (vorschlag != null) {
          final name = vorschlag.displayName;
          if (name != null && profil.displayName.isEmpty) {
            profil = profil.copyWith(displayName: name);
          }
          final gewicht = vorschlag.gewichtKg;
          if (gewicht != null) {
            profil = profil.copyWith(gewichtKg: gewicht);
          }
        }
      } catch (_) {
        // Der Garmin-Login ist bereits erfolgreich. Nur die optionale Vorschau
        // fehlt; das Onboarding bleibt vollständig bedienbar.
        vorschlag = null;
        vorschauFehler = true;
      }
    }

    final datei = gleicherBenutzer && state.datenbankDatei == 'vrtx.sqlite'
        ? 'vrtx.sqlite'
        : 'vrtx_user_$id.sqlite';
    await speichern(
      state.kopie(
        initialisiert: true,
        serverUrl: state.serverUrl,
        token: token,
        email: user['email'] as String? ?? state.email,
        authModus: modus,
        userId: id,
        profil: profil,
        profilHatEigeneAngaben: hatEigeneAngaben,
        garminProfilVorschlag: vorschlag,
        garminProfilVorschauFehler: vorschauFehler,
        onboardingAbgeschlossen: onboardingAbgeschlossen,
        onboardingVersion: _int(user['onboardingVersion']) ?? 0,
        datenbankDatei: datei,
        profilSyncAusstehend: false,
        garminVerbunden: user['garminVerbunden'] == true,
        garminEmail: user['garminEmail'] as String? ?? '',
        hatPasswort: user['hatPasswort'] == true,
      ),
    );
  }

  Future<void> garminVerknuepfungUebernehmen(
    Map<String, dynamic> antwort,
  ) async {
    final user = _map(antwort['user']);
    await speichern(
      state.kopie(
        garminVerbunden: true,
        garminEmail: user['garminEmail'] as String? ?? state.garminEmail,
        hatPasswort: user['hatPasswort'] == true,
        garminProfilVorschlag: null,
        garminProfilVorschauFehler: false,
      ),
    );
  }

  Future<void> profilLokalAbschliessen(ProfilDaten profil) async {
    await speichern(
      state.kopie(
        profil: profil,
        profilHatEigeneAngaben: true,
        garminProfilVorschlag: null,
        garminProfilVorschauFehler: false,
        onboardingAbgeschlossen: true,
        onboardingVersion: 1,
        profilSyncAusstehend: state.authModus.istKonto,
      ),
    );
  }

  Future<void> profilSyncErledigt() async {
    await speichern(state.kopie(profilSyncAusstehend: false));
  }

  /// Merkt sich die Serverzeit eines erfolgreichen Pulls als `seit`-Wert
  /// für den nächsten inkrementellen Pull (F4).
  Future<void> pullSeitSpeichern(String serverZeit) async {
    if (serverZeit.isEmpty || serverZeit == state.letzterPullSeit) return;
    await speichern(state.kopie(letzterPullSeit: serverZeit));
  }

  Future<void> abmelden() async {
    if (state.authModus == AuthModus.lokal) {
      await _lokalProfilSichern(state);
    }
    final neu = state.kopie(
      authModus: AuthModus.unbestimmt,
      token: '',
      email: '',
      userId: null,
      garminVerbunden: false,
      garminEmail: '',
      hatPasswort: false,
      garminProfilVorschlag: null,
      garminProfilVorschauFehler: false,
      profilSyncAusstehend: false,
      // Der Pull-Stand gehört zum alten Konto/Server; ein neues Konto
      // startet mit einem vollständigen Pull.
      letzterPullSeit: '',
    );
    // State zuerst setzen: Das Auth-Gate (main.dart/bestimmeStartZiel)
    // muss sofort auf den Anmeldescreen wechseln. Ein Persistenzfehler
    // (z. B. Secure-Storage auf dem Gerät) darf die Abmeldung nicht
    // mehr still blockieren — bisher hing die App dann im eingeloggten
    // Zustand, obwohl auth_mode schon als abgemeldet gespeichert war.
    state = neu;
    try {
      await _persistieren(neu);
    } catch (_) {
      // Best effort: auth_mode wird in _persistieren vor dem
      // Secure-Storage-Schritt geschrieben; ein Fehler dort wird beim
      // nächsten Speichern/Start erneut versucht.
    }
  }
}

class _LokalProfilSnapshot {
  final ProfilDaten profil;
  final bool profilHatEigeneAngaben;
  final bool onboardingAbgeschlossen;
  final int onboardingVersion;
  final String datenbankDatei;

  const _LokalProfilSnapshot({
    required this.profil,
    required this.profilHatEigeneAngaben,
    required this.onboardingAbgeschlossen,
    required this.onboardingVersion,
    required this.datenbankDatei,
  });

  factory _LokalProfilSnapshot.fromJson(Object? json) {
    if (json is! Map<String, dynamic> ||
        json['profil'] is! Map<String, dynamic> ||
        json['profilHatEigeneAngaben'] is! bool ||
        json['onboardingAbgeschlossen'] is! bool) {
      throw const FormatException('Ungültiger lokaler Profil-Snapshot.');
    }
    final datei = json['datenbankDatei'];
    return _LokalProfilSnapshot(
      profil: ProfilDaten.fromJson(json['profil'] as Map<String, dynamic>),
      profilHatEigeneAngaben: json['profilHatEigeneAngaben'] as bool,
      onboardingAbgeschlossen: json['onboardingAbgeschlossen'] as bool,
      onboardingVersion: _int(json['onboardingVersion']) ?? 0,
      datenbankDatei: datei == 'vrtx.sqlite'
          ? 'vrtx.sqlite'
          : 'vrtx_local.sqlite',
    );
  }
}

Map<String, dynamic> _map(Object? wert) =>
    wert is Map<String, dynamic> ? wert : const <String, dynamic>{};

int? _int(Object? wert) {
  if (wert is int) return wert;
  if (wert is num) return wert.toInt();
  return int.tryParse('${wert ?? ''}');
}

GarminProfilVorschlag? _vorschlagLesen(String? roh) {
  if (roh == null || roh.isEmpty) return null;
  try {
    final vorschlag = GarminProfilVorschlag.fromJson(jsonDecode(roh));
    return vorschlag.hatAngaben ? vorschlag : null;
  } catch (_) {
    return null;
  }
}

int? _userIdAusJwt(String token) {
  try {
    final teile = token.split('.');
    if (teile.length != 3) return null;
    final payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(teile[1]))),
    );
    return _int((payload as Map<String, dynamic>)['sub']);
  } catch (_) {
    return null;
  }
}

final einstellungenProvider =
    NotifierProvider<EinstellungenNotifier, Einstellungen>(
      EinstellungenNotifier.new,
    );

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
