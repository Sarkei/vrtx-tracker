import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String meldung;
  final int status;
  ApiException(this.meldung, this.status);
  @override
  String toString() => meldung;
}

/// Client für das eigene Backend. Die Basis-URL stammt aus den Einstellungen,
/// der Token aus der sicheren Ablage der SharedPreferences.
class ApiClient {
  final http.Client _http;
  ApiClient({http.Client? client}) : _http = client ?? http.Client();

  String basis = '';
  String token = '';

  void dispose() => _http.close();

  void konfiguriere({required String url, String? token}) {
    var u = url.trim();
    if (u.endsWith('/')) u = u.substring(0, u.length - 1);
    basis = u;
    if (token != null) this.token = token;
  }

  bool get bereit => basis.isNotEmpty;

  Map<String, String> get _kopf => {
        'Content-Type': 'application/json',
        if (token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  Future<Map<String, dynamic>> _anfrage(
    String methode,
    String pfad, {
    Object? body,
  }) async {
    if (!bereit) {
      throw ApiException('Kein Server konfiguriert. In den Einstellungen hinterlegen.', 0);
    }
    late http.Response res;
    try {
      final uri = Uri.parse('$basis$pfad');
      if (methode == 'GET') {
        res = await _http.get(uri, headers: _kopf);
      } else {
        res = await _http.post(uri, headers: _kopf, body: jsonEncode(body ?? {}));
      }
    } catch (e) {
      throw ApiException('Server nicht erreichbar: ${e.toString()}', 0);
    }
    Map<String, dynamic> daten = {};
    try {
      final roh = jsonDecode(res.body);
      if (roh is Map<String, dynamic>) daten = roh;
    } catch (_) {
      /* leere oder unstrukturierte Antwort */
    }
    if (res.statusCode >= 400) {
      throw ApiException(
        (daten['fehler'] as String?) ?? 'Serverfehler ${res.statusCode}',
        res.statusCode,
      );
    }
    return daten;
  }

  Future<Map<String, dynamic>> ping() => _anfrage('GET', '/api/ping');
  Future<Map<String, dynamic>> register(String email, String passwort) =>
      _anfrage('POST', '/api/auth/register', body: {'email': email, 'passwort': passwort});
  Future<Map<String, dynamic>> login(String email, String passwort) =>
      _anfrage('POST', '/api/auth/login', body: {'email': email, 'passwort': passwort});

  Future<Map<String, dynamic>> garminLogin(String email, String passwort) =>
      _anfrage('POST', '/api/garmin/login', body: {'email': email, 'passwort': passwort});
  Future<Map<String, dynamic>> garminMfa(String code) =>
      _anfrage('POST', '/api/garmin/mfa', body: {'code': code});
  Future<Map<String, dynamic>> garminStatus() => _anfrage('GET', '/api/garmin/status');
  Future<Map<String, dynamic>> garminSync({int tage = 7}) =>
      _anfrage('POST', '/api/garmin/sync', body: {'tage': tage});
  Future<Map<String, dynamic>> garminTag(String datum) =>
      _anfrage('GET', '/api/garmin/tag/$datum');
  Future<Map<String, dynamic>> garminReihe(String von, String bis) =>
      _anfrage('GET', '/api/garmin/reihe?von=$von&bis=$bis');
  Future<Map<String, dynamic>> garminAktivitaeten() =>
      _anfrage('GET', '/api/garmin/aktivitaeten?tage=30');
  Future<Map<String, dynamic>> garminAbmelden() =>
      _anfrage('POST', '/api/garmin/abmelden');

  Future<Map<String, dynamic>> suche(String begriff) =>
      _anfrage('GET', '/api/ernaehrung/suche?q=${Uri.encodeQueryComponent(begriff)}');
  Future<Map<String, dynamic>> barcode(String code) =>
      _anfrage('GET', '/api/ernaehrung/barcode/$code');
  Future<Map<String, dynamic>> foto(String bildBase64, {String? hinweis}) =>
      _anfrage('POST', '/api/ernaehrung/foto',
          body: {'bildBase64': bildBase64, if (hinweis != null) 'hinweis': hinweis});
  Future<Map<String, dynamic>> eigenesLebensmittel(Map<String, dynamic> lm) =>
      _anfrage('POST', '/api/ernaehrung/lebensmittel', body: lm);

  Future<Map<String, dynamic>> pushTraining(List<Map<String, dynamic>> sessions) =>
      _anfrage('POST', '/api/sync/training', body: {'sessions': sessions});
  Future<Map<String, dynamic>> pushCardio(List<Map<String, dynamic>> aktivitaeten) =>
      _anfrage('POST', '/api/sync/cardio', body: {'aktivitaeten': aktivitaeten});
  Future<Map<String, dynamic>> pushErnaehrung(List<Map<String, dynamic>> eintraege) =>
      _anfrage('POST', '/api/sync/ernaehrung', body: {'eintraege': eintraege});
  Future<Map<String, dynamic>> pushKoerper(Map<String, dynamic> daten) =>
      _anfrage('POST', '/api/koerper', body: daten);
}
