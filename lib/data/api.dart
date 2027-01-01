import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String meldung;
  final int status;
  final String? code;

  const ApiException(this.meldung, this.status, [this.code]);

  @override
  String toString() => meldung;
}

const garminMfaStandardHinweis =
    'Garmin verlangt einen Bestätigungscode. Bitte verwende die in Garmin angezeigte Bestätigungsmethode.';

/// Ergebnis von `GET /api/konto/export`: die rohen JSON-Bytes und der vom
/// Server im Content-Disposition-Header genannte Dateiname.
class KontoExport {
  final List<int> bytes;
  final String dateiname;

  const KontoExport({required this.bytes, required this.dateiname});

  String get inhalt => utf8.decode(bytes);
}

/// Dateiname aus einem Content-Disposition-Header wie
/// attachment; filename="vrtx-export-2027-01-01.json" (in Anführungszeichen).
/// Ohne erkennbaren Namen gilt der Fallback `vrtx-export.json`.
String kontoExportDateiname(String? contentDisposition) {
  if (contentDisposition != null) {
    final treffer = RegExp(
      r'''filename="([^"]+)"|filename=([^;\s]+)''',
    ).firstMatch(contentDisposition);
    final name = (treffer?.group(1) ?? treffer?.group(2) ?? '').trim();
    if (name.isNotEmpty) return name;
  }
  return 'vrtx-export.json';
}

/// Übernimmt den Methodenhinweis nur aus einer vollständigen neuen Antwort.
/// Alte oder fehlerhafte Serverantworten führen nie zu einer geratenen Kanalangabe.
String garminMfaHinweis(Map<String, dynamic> antwort) {
  if (antwort['mfaMethode'] == null) return garminMfaStandardHinweis;
  final hinweis = antwort['hinweis'];
  if (hinweis is String && hinweis.trim().isNotEmpty) return hinweis;
  return garminMfaStandardHinweis;
}

String? serverUrlFehler(String roh) {
  final wert = roh.trim();
  if (wert.isEmpty) return 'Bitte gib die Adresse deines VRTX-Servers ein.';
  final uri = Uri.tryParse(wert);
  if (uri == null ||
      uri.host.isEmpty ||
      (uri.scheme != 'https' && uri.scheme != 'http')) {
    return 'Bitte gib eine vollständige Adresse wie https://vrtx.example.de ein.';
  }
  final lokal =
      uri.host == 'localhost' || uri.host == '127.0.0.1' || uri.host == '::1';
  if (uri.scheme == 'http' && !lokal) {
    return 'Verwende HTTPS. Unverschlüsseltes HTTP ist nur für localhost erlaubt.';
  }
  return null;
}

/// HTTP-Client für das eigene Backend. Authentifizierte Sync-Aufrufe pruefen
/// mit [bereit] zusaetzlich, ob ein JWT vorhanden ist.
class ApiClient {
  final http.Client _http;
  final Duration visionZeitlimit;
  ApiClient({
    http.Client? client,
    this.visionZeitlimit = const Duration(seconds: 120),
  }) : _http = client ?? http.Client();

  String basis = '';
  String token = '';

  void dispose() => _http.close();

  void konfiguriere({required String url, String? token}) {
    var u = url.trim();
    if (u.endsWith('/')) u = u.substring(0, u.length - 1);
    basis = u;
    if (token != null) this.token = token;
  }

  bool get konfiguriert => basis.isNotEmpty;
  bool get bereit => basis.isNotEmpty && token.isNotEmpty;

  Map<String, String> get _kopf => {
    'Content-Type': 'application/json',
    if (token.isNotEmpty) 'Authorization': 'Bearer $token',
  };

  Future<Map<String, dynamic>> _anfrage(
    String methode,
    String pfad, {
    Object? body,
    Duration? zeitlimit,
  }) async {
    if (!konfiguriert) {
      throw const ApiException(
        'Bitte konfiguriere zuerst die Server-Adresse.',
        0,
      );
    }
    late http.Response res;
    try {
      final uri = Uri.parse('$basis$pfad');
      final anfrage = switch (methode) {
        'GET' => _http.get(uri, headers: _kopf),
        'PUT' => _http.put(uri, headers: _kopf, body: jsonEncode(body ?? {})),
        // DELETE kann einen Body tragen (Konto-Löschung bestätigt per
        // Passwort im Body); ohne Body bleibt die Anfrage wie bisher leer.
        'DELETE' => _http.delete(
          uri,
          headers: _kopf,
          body: body == null ? null : jsonEncode(body),
        ),
        _ => _http.post(uri, headers: _kopf, body: jsonEncode(body ?? {})),
      };
      res = await anfrage.timeout(zeitlimit ?? const Duration(seconds: 30));
    } on TimeoutException {
      throw const ApiException(
        'Die Serveranfrage hat zu lange gedauert. Bitte versuche es erneut.',
        0,
        'timeout',
      );
    } catch (_) {
      throw const ApiException(
        'Server nicht erreichbar. Prüfe Server-Adresse und Internetverbindung.',
        0,
      );
    }
    Map<String, dynamic> daten = {};
    try {
      final roh = jsonDecode(res.body);
      if (roh is Map<String, dynamic>) daten = roh;
    } catch (_) {
      // Leere oder unstrukturierte Antwort.
    }
    if (res.statusCode >= 400) {
      throw ApiException(
        (daten['fehler'] as String?) ??
            (daten['meldung'] as String?) ??
            'Serverfehler ${res.statusCode}',
        res.statusCode,
        daten['code'] as String?,
      );
    }
    return daten;
  }

  Future<Map<String, dynamic>> ping() => _anfrage('GET', '/api/ping');

  Future<Map<String, dynamic>> register(String email, String passwort) =>
      _anfrage(
        'POST',
        '/api/auth/register',
        body: {'email': email, 'passwort': passwort},
      );

  Future<Map<String, dynamic>> login(String email, String passwort) => _anfrage(
    'POST',
    '/api/auth/login',
    body: {'email': email, 'passwort': passwort},
  );

  Future<Map<String, dynamic>> garminAppLogin(String email, String passwort) =>
      _anfrage(
        'POST',
        '/api/auth/garmin',
        body: {'email': email, 'passwort': passwort},
      );

  Future<Map<String, dynamic>> garminAppMfa(String flowId, String code) =>
      _anfrage(
        'POST',
        '/api/auth/garmin/mfa',
        body: {'flowId': flowId, 'code': code},
      );

  Future<Map<String, dynamic>> garminProfilVorschau() =>
      _anfrage('GET', '/api/garmin/profil-vorschau');

  /// Authentifizierter Link-Flow in den Einstellungen.
  Future<Map<String, dynamic>> garminLogin(String email, String passwort) =>
      _anfrage(
        'POST',
        '/api/garmin/login',
        body: {'email': email, 'passwort': passwort},
      );

  Future<Map<String, dynamic>> garminMfa(String flowId, String code) =>
      _anfrage(
        'POST',
        '/api/garmin/mfa',
        body: {'flowId': flowId, 'code': code},
      );

  Future<Map<String, dynamic>> garminStatus() =>
      _anfrage('GET', '/api/garmin/status');
  Future<Map<String, dynamic>> garminSync({
    int tage = 7,
    Duration? zeitlimit,
  }) => _anfrage(
    'POST',
    '/api/garmin/sync',
    body: {'tage': tage},
    zeitlimit: zeitlimit,
  );
  Future<Map<String, dynamic>> garminTag(String datum) =>
      _anfrage('GET', '/api/garmin/tag/$datum');
  Future<Map<String, dynamic>> garminReihe(String von, String bis) =>
      _anfrage('GET', '/api/garmin/reihe?von=$von&bis=$bis');
  Future<Map<String, dynamic>> garminAktivitaeten({int tage = 30}) =>
      _anfrage('GET', '/api/garmin/aktivitaeten?tage=${tage.clamp(1, 365)}');
  Future<Map<String, dynamic>> garminAktivitaetDetails(String id) =>
      _anfrage('GET', '/api/garmin/aktivitaeten/${Uri.encodeComponent(id)}');
  Future<Map<String, dynamic>> garminAbmelden() =>
      _anfrage('POST', '/api/garmin/abmelden');

  // Paket 2: Strava-Anbindung. Der Server meldet ohne konfigurierte
  // Strava-Credentials konfiguriert=false (dormant); der Upload läuft
  // serverseitig aus dem gespeicherten Track bzw. der Route.
  Future<Map<String, dynamic>> stravaStatus() =>
      _anfrage('GET', '/api/strava/status');
  Future<Map<String, dynamic>> stravaAuthUrl() =>
      _anfrage('GET', '/api/strava/auth-url');
  Future<Map<String, dynamic>> stravaTrennen() =>
      _anfrage('POST', '/api/strava/trennen');
  Future<Map<String, dynamic>> stravaUpload(String clientId) =>
      _anfrage('POST', '/api/strava/upload', body: {'clientId': clientId});

  Future<Map<String, dynamic>> profilLaden() => _anfrage('GET', '/api/auth/me');
  Future<Map<String, dynamic>> profilSpeichern(Map<String, dynamic> profil) =>
      _anfrage('PUT', '/api/profile', body: profil);
  /// Setzt ein neues VRTX-Passwort. Hat das Konto bereits ein Passwort, ist
  /// [aktuellesPasswort] Pflicht und wird serverseitig geprüft (falsch oder
  /// fehlend → 401, nichts ändert sich). Nur Konten ohne Passwort (reiner
  /// Garmin-Login) setzen ihr erstes Passwort ohne diese Angabe. Die Antwort
  /// ist eine vollständige Auth-Antwort mit frischem Token-Paar, weil der
  /// Wechsel alle bisherigen Sitzungen entwertet.
  Future<Map<String, dynamic>> passwortSetzen(
    String passwort, {
    String? aktuellesPasswort,
  }) => _anfrage(
    'POST',
    '/api/auth/passwort',
    body: {
      'passwort': passwort,
      if (aktuellesPasswort != null && aktuellesPasswort.isNotEmpty)
        'aktuellesPasswort': aktuellesPasswort,
    },
  );

  /// Vollständiger JSON-Export des eigenen Kontos
  /// (`GET /api/konto/export`). Liefert die rohen Bytes und den Dateinamen
  /// aus dem Content-Disposition-Header des Servers.
  Future<KontoExport> kontoExport() async {
    if (!konfiguriert) {
      throw const ApiException(
        'Bitte konfiguriere zuerst die Server-Adresse.',
        0,
      );
    }
    late http.Response res;
    try {
      res = await _http
          .get(Uri.parse('$basis/api/konto/export'), headers: _kopf)
          .timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw const ApiException(
        'Die Serveranfrage hat zu lange gedauert. Bitte versuche es erneut.',
        0,
        'timeout',
      );
    } catch (_) {
      throw const ApiException(
        'Server nicht erreichbar. Prüfe Server-Adresse und Internetverbindung.',
        0,
      );
    }
    if (res.statusCode >= 400) {
      Map<String, dynamic> daten = {};
      try {
        final roh = jsonDecode(res.body);
        if (roh is Map<String, dynamic>) daten = roh;
      } catch (_) {
        // Leere oder unstrukturierte Fehlerantwort.
      }
      throw ApiException(
        (daten['fehler'] as String?) ??
            (daten['meldung'] as String?) ??
            'Serverfehler ${res.statusCode}',
        res.statusCode,
        daten['code'] as String?,
      );
    }
    return KontoExport(
      bytes: res.bodyBytes,
      dateiname: kontoExportDateiname(res.headers['content-disposition']),
    );
  }

  /// Löscht das eigene Konto endgültig serverseitig (`DELETE /api/konto`).
  /// Das Passwort im Body ist die Bestätigung; falsch oder fehlend löscht
  /// der Server nichts (401 bzw. 400 als [ApiException]).
  Future<Map<String, dynamic>> kontoLoeschen(String passwort) =>
      _anfrage('DELETE', '/api/konto', body: {'passwort': passwort});

  Future<Map<String, dynamic>> suche(String begriff) => _anfrage(
    'GET',
    '/api/ernaehrung/suche?q=${Uri.encodeQueryComponent(begriff)}',
  );
  Future<Map<String, dynamic>> barcode(String code) =>
      _anfrage('GET', '/api/ernaehrung/barcode/$code');
  Future<Map<String, dynamic>> foto(
    String bildBase64, {
    String? hinweis,
    String mimeType = 'image/jpeg',
  }) => _anfrage(
    'POST',
    '/api/ernaehrung/foto',
    zeitlimit: visionZeitlimit,
    body: {
      'bildBase64': bildBase64,
      'mimeType': mimeType,
      if (hinweis != null) 'hinweis': hinweis,
    },
  );
  Future<Map<String, dynamic>> eigenesLebensmittel(Map<String, dynamic> lm) =>
      _anfrage('POST', '/api/ernaehrung/lebensmittel', body: lm);

  Future<Map<String, dynamic>> ernaehrungText(String text) => _anfrage(
    'POST',
    '/api/ernaehrung/text',
    body: {'text': text},
    zeitlimit: visionZeitlimit,
  );

  Future<Map<String, dynamic>> rezeptGenerieren({
    String? text,
    List<Map<String, dynamic>> suchtreffer = const [],
    List<String> barcodes = const [],
    String? bildBase64,
    String? mimeType,
    String? hinweis,
  }) => _anfrage(
    'POST',
    '/api/rezepte/generate',
    zeitlimit: visionZeitlimit,
    body: {
      if (text != null) 'text': text,
      'suchtreffer': suchtreffer,
      'barcodes': barcodes,
      if (bildBase64 != null) 'bildBase64': bildBase64,
      if (mimeType != null) 'mimeType': mimeType,
      if (hinweis != null) 'hinweis': hinweis,
    },
  );

  Future<Map<String, dynamic>> routingStatus() =>
      _anfrage('GET', '/api/routing/status');
  Future<Map<String, dynamic>> routingRoute(Map<String, dynamic> anfrage) =>
      _anfrage(
        'POST',
        '/api/routing/route',
        body: anfrage,
        zeitlimit: const Duration(seconds: 120),
      );

  Future<Map<String, dynamic>> pushTraining(
    List<Map<String, dynamic>> sessions,
  ) => _anfrage('POST', '/api/sync/training', body: {'sessions': sessions});
  Future<Map<String, dynamic>> pushCardio(
    List<Map<String, dynamic>> aktivitaeten,
  ) => _anfrage(
    'POST',
    '/api/sync/cardio',
    body: {'aktivitaeten': aktivitaeten},
  );
  Future<Map<String, dynamic>> pushErnaehrung(
    List<Map<String, dynamic>> eintraege,
  ) => _anfrage('POST', '/api/sync/ernaehrung', body: {'eintraege': eintraege});
  Future<Map<String, dynamic>> pushTrainingsVorlagen(
    List<Map<String, dynamic>> vorlagen,
  ) => _anfrage(
    'POST',
    '/api/sync/trainingsvorlagen',
    body: {'vorlagen': vorlagen},
  );
  Future<Map<String, dynamic>> pushMahlzeitenVorlagen(
    List<Map<String, dynamic>> vorlagen,
  ) => _anfrage(
    'POST',
    '/api/sync/mahlzeitenvorlagen',
    body: {'vorlagen': vorlagen},
  );
  Future<Map<String, dynamic>> pushTagesVorlagen(
    List<Map<String, dynamic>> vorlagen,
    List<Map<String, dynamic>> loeschungen,
  ) => _anfrage(
    'POST',
    '/api/sync/tagesvorlagen',
    body: {'vorlagen': vorlagen, 'loeschungen': loeschungen},
  );
  Future<Map<String, dynamic>> pushCardioPlaene(
    List<Map<String, dynamic>> plaene,
    List<Map<String, dynamic>> loeschungen,
  ) => _anfrage(
    'POST',
    '/api/sync/cardio-plaene',
    body: {'plaene': plaene, 'loeschungen': loeschungen},
  );
  Future<Map<String, dynamic>> pushCardioRouten(
    List<Map<String, dynamic>> routen,
    List<Map<String, dynamic>> loeschungen,
  ) => _anfrage(
    'POST',
    '/api/sync/cardio-routen',
    body: {'routen': routen, 'loeschungen': loeschungen},
  );
  Future<Map<String, dynamic>> pushReadinessChecks(
    List<Map<String, dynamic>> checks,
    List<Map<String, dynamic>> loeschungen,
  ) => _anfrage(
    'POST',
    '/api/sync/readiness',
    body: {'checks': checks, 'loeschungen': loeschungen},
  );

  /// F4-Pull: Holt den eigenen Serverstand ab `seit` (ISO-Zeitstempel).
  /// Ohne `seit` liefert der Server den vollständigen Stand. Die Antwort
  /// trägt `serverZeit` als neuen `seit`-Wert für den nächsten Pull.
  Future<Map<String, dynamic>> pullSync({String? seit}) {
    final wert = seit?.trim() ?? '';
    return _anfrage(
      'GET',
      wert.isEmpty
          ? '/api/sync/pull'
          : '/api/sync/pull?seit=${Uri.encodeQueryComponent(wert)}',
      zeitlimit: const Duration(seconds: 60),
    );
  }

  Future<Map<String, dynamic>> pushSyncLoeschungen(
    List<Map<String, dynamic>> loeschungen,
  ) => _anfrage(
    'POST',
    '/api/sync/loeschungen',
    body: {'loeschungen': loeschungen},
  );

  Future<Map<String, dynamic>> pushSupplements(Map<String, dynamic> daten) =>
      _anfrage('POST', '/api/sync/supplements', body: daten);
  Future<Map<String, dynamic>> pushUmfaenge(
    List<Map<String, dynamic>> eintraege,
  ) => _anfrage('POST', '/api/sync/umfaenge', body: {'eintraege': eintraege});
  Future<Map<String, dynamic>> pushVerletzungen(
    List<Map<String, dynamic>> eintraege,
  ) => _anfrage(
    'POST',
    '/api/sync/verletzungen',
    body: {'eintraege': eintraege},
  );
  Future<Map<String, dynamic>> writebackStatus() =>
      _anfrage('GET', '/api/garmin/writeback');
  Future<Map<String, dynamic>> writebackJetzt() =>
      _anfrage('POST', '/api/garmin/writeback');
  Future<Map<String, dynamic>> kfaFoto(
    String bildBase64, {
    int? groesseCm,
    double? gewichtKg,
    int? alter,
    String? geschlecht,
    String mimeType = 'image/jpeg',
  }) => _anfrage(
    'POST',
    '/api/vision/kfa',
    zeitlimit: visionZeitlimit,
    body: {
      'bildBase64': bildBase64,
      'mimeType': mimeType,
      'groesseCm': groesseCm,
      'gewichtKg': gewichtKg,
      'alter': alter,
      'geschlecht': geschlecht,
    },
  );
  Future<Map<String, dynamic>> pushKoerper(Map<String, dynamic> daten) =>
      _anfrage('POST', '/api/koerper', body: daten);
}
