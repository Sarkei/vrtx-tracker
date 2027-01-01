import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vrtx_tracker/data/api.dart';

void main() {
  group('Server-Adresse', () {
    test('akzeptiert HTTPS und lokales HTTP', () {
      expect(serverUrlFehler('https://vrtx.example.de'), isNull);
      expect(serverUrlFehler('http://localhost:8080'), isNull);
      expect(serverUrlFehler('http://192.168.1.10:8080'), isNotNull);
    });

    test('weist unvollständige Adressen zurück', () {
      expect(serverUrlFehler(''), isNotNull);
      expect(serverUrlFehler('vrtx.example.de'), isNotNull);
      expect(serverUrlFehler('ftp://vrtx.example.de'), isNotNull);
    });
  });

  group('Garmin-MFA-Hinweis', () {
    test('übernimmt den Hinweis einer vollständigen Serverantwort', () {
      expect(
        garminMfaHinweis({
          'mfaMethode': 'email',
          'hinweis': 'Garmin sendet den Code per E-Mail.',
        }),
        'Garmin sendet den Code per E-Mail.',
      );
    });

    test('altes oder fehlerhaftes Backend erhält einen neutralen Fallback', () {
      for (final antwort in [
        <String, dynamic>{'status': 'mfa', 'flowId': 'alt'},
        <String, dynamic>{'mfaMethode': 'email'},
        <String, dynamic>{'mfaMethode': 'email', 'hinweis': ' '},
        <String, dynamic>{'mfaMethode': 'email', 'hinweis': 42},
      ]) {
        expect(garminMfaHinweis(antwort), garminMfaStandardHinweis);
        expect(garminMfaHinweis(antwort), isNot(contains('per E-Mail')));
        expect(garminMfaHinweis(antwort), isNot(contains('per SMS')));
      }
    });
  });

  test(
    'Garmin-App-Login und MFA verwenden die neuen Routen und Flow-ID',
    () async {
      final anfragen = <http.Request>[];
      final client = ApiClient(
        client: MockClient((request) async {
          anfragen.add(request);
          if (request.url.path.endsWith('/mfa')) {
            return http.Response(jsonEncode({'status': 'ok'}), 200);
          }
          return http.Response(
            jsonEncode({'status': 'mfa', 'flowId': 'flow-123'}),
            200,
          );
        }),
      );
      client.konfiguriere(url: 'https://vrtx.example.de/', token: '');

      final login = await client.garminAppLogin(
        'test@example.invalid',
        'geheim',
      );
      expect(login['flowId'], 'flow-123');
      await client.garminAppMfa('flow-123', '123456');

      expect(
        anfragen[0].url.toString(),
        'https://vrtx.example.de/api/auth/garmin',
      );
      expect(jsonDecode(anfragen[0].body)['email'], 'test@example.invalid');
      expect(anfragen[1].url.path, '/api/auth/garmin/mfa');
      expect(jsonDecode(anfragen[1].body), {
        'flowId': 'flow-123',
        'code': '123456',
      });
      expect(anfragen[0].headers['Authorization'], isNull);
      client.dispose();
    },
  );

  test('Profil wird mit PUT und Bearer-Token gespeichert', () async {
    late http.Request anfrage;
    final client = ApiClient(
      client: MockClient((request) async {
        anfrage = request;
        return http.Response('{}', 200);
      }),
    );
    client.konfiguriere(url: 'https://vrtx.example.de', token: 'jwt-test');
    await client.profilSpeichern({'displayName': 'Tim', 'trainingDays': 0});
    expect(anfrage.method, 'PUT');
    expect(anfrage.url.path, '/api/profile');
    expect(anfrage.headers['Authorization'], 'Bearer jwt-test');
    expect(jsonDecode(anfrage.body)['trainingDays'], 0);
    client.dispose();
  });

  test(
    'Serverfehler bleiben als verständliche ApiException erhalten',
    () async {
      final client = ApiClient(
        client: MockClient(
          (request) async => http.Response(
            jsonEncode({'fehler': 'Kontokonflikt', 'code': 'account_conflict'}),
            409,
          ),
        ),
      );
      client.konfiguriere(url: 'https://vrtx.example.de', token: '');
      try {
        await client.login('test@example.invalid', 'geheim');
        fail('Erwartete ApiException');
      } on ApiException catch (fehler) {
        expect(fehler.meldung, 'Kontokonflikt');
        expect(fehler.status, 409);
        expect(fehler.code, 'account_conflict');
      }
      client.dispose();
    },
  );

  test('Garmin-Profilvorschau verwendet GET und Bearer-Token', () async {
    late http.Request anfrage;
    final client = ApiClient(
      client: MockClient((request) async {
        anfrage = request;
        return http.Response(
          jsonEncode({'status': 'ok', 'vorschlag': {}, 'berichte': []}),
          200,
        );
      }),
    );
    client.konfiguriere(url: 'https://vrtx.example.de', token: 'jwt-test');
    await client.garminProfilVorschau();
    expect(anfrage.method, 'GET');
    expect(anfrage.url.path, '/api/garmin/profil-vorschau');
    expect(anfrage.headers['Authorization'], 'Bearer jwt-test');
    client.dispose();
  });

  test('Pull nutzt GET mit Bearer-Token und kodiertem seit-Parameter', () async {
    final anfragen = <http.Request>[];
    final client = ApiClient(
      client: MockClient((request) async {
        anfragen.add(request);
        return http.Response(
          jsonEncode({
            'status': 'ok',
            'serverZeit': '2027-01-01T00:00:00.000Z',
            'daten': <String, dynamic>{},
          }),
          200,
        );
      }),
    );
    client.konfiguriere(url: 'https://vrtx.example.de', token: 'jwt-test');

    final voll = await client.pullSync();
    expect(voll['serverZeit'], '2027-01-01T00:00:00.000Z');
    await client.pullSync(seit: '2026-12-31T12:00:00.000Z');
    await client.pullSync(seit: '  ');

    expect(anfragen[0].method, 'GET');
    expect(anfragen[0].url.toString(), 'https://vrtx.example.de/api/sync/pull');
    expect(anfragen[0].headers['Authorization'], 'Bearer jwt-test');
    expect(anfragen[1].url.path, '/api/sync/pull');
    expect(anfragen[1].url.queryParameters['seit'], '2026-12-31T12:00:00.000Z');
    // Leerer seit-Wert bedeutet Voll-Pull ohne Parameter.
    expect(anfragen[2].url.hasQuery, isFalse);
    client.dispose();
  });

  test('Foto und KFA übermitteln den tatsächlichen MIME-Type', () async {
    final anfragen = <http.Request>[];
    final client = ApiClient(
      client: MockClient((request) async {
        anfragen.add(request);
        return http.Response('{}', 200);
      }),
    );
    client.konfiguriere(url: 'https://vrtx.example.de', token: 'jwt-test');
    await client.foto('YWJj', mimeType: 'image/png', hinweis: 'Mittag');
    await client.kfaFoto('YWJj', mimeType: 'image/webp');
    final foto = jsonDecode(anfragen[0].body) as Map<String, dynamic>;
    final kfa = jsonDecode(anfragen[1].body) as Map<String, dynamic>;
    expect(foto['mimeType'], 'image/png');
    expect(foto['hinweis'], 'Mittag');
    expect(kfa['mimeType'], 'image/webp');
    client.dispose();
  });

  test(
    'Passwort ändern sendet aktuelles und neues Passwort mit Bearer-Token',
    () async {
      final anfragen = <http.Request>[];
      final client = ApiClient(
        client: MockClient((request) async {
          anfragen.add(request);
          return http.Response(
            jsonEncode({
              'status': 'ok',
              'token': 'jwt-neu',
              'refreshToken': 'refresh-neu',
              'user': {'id': 7},
            }),
            200,
          );
        }),
      );
      client.konfiguriere(url: 'https://vrtx.example.de', token: 'jwt-test');

      final antwort = await client.passwortSetzen(
        'neues-passwort',
        aktuellesPasswort: 'altes-passwort',
      );
      expect(antwort['token'], 'jwt-neu');
      await client.passwortSetzen('erstes-passwort');

      expect(anfragen[0].method, 'POST');
      expect(anfragen[0].url.path, '/api/auth/passwort');
      expect(anfragen[0].headers['Authorization'], 'Bearer <redacted>');
      expect(jsonDecode(anfragen[0].body), {
        'passwort': 'neues-passwort',
        'aktuellesPasswort': 'altes-passwort',
      });
      // Ohne aktuelles Passwort (erstes Festlegen) wird das Feld weggelassen.
      expect(jsonDecode(anfragen[1].body), {'passwort': 'erstes-passwort'});
      client.dispose();
    },
  );

  test(
    'Falsches aktuelles Passwort bleibt als 401-ApiException erhalten',
    () async {
      final client = ApiClient(
        client: MockClient(
          (request) async => http.Response(
            jsonEncode({'fehler': 'Das aktuelle Passwort ist falsch.'}),
            401,
          ),
        ),
      );
      client.konfiguriere(url: 'https://vrtx.example.de', token: 'jwt-test');
      await expectLater(
        client.passwortSetzen(
          'neues-passwort',
          aktuellesPasswort: 'falsch',
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.status, 'status', 401)
              .having((e) => e.meldung, 'meldung', contains('falsch')),
        ),
      );
      client.dispose();
    },
  );

  test('Konto-Export nutzt GET mit Bearer-Token und liefert Dateinamen', () async {
    late http.Request anfrage;
    const exportJson = '{"format":"vrtx-konto-export","version":1}';
    final client = ApiClient(
      client: MockClient((request) async {
        anfrage = request;
        return http.Response(
          exportJson,
          200,
          headers: {
            'content-type': 'application/json',
            'content-disposition':
                'attachment; filename="vrtx-export-2027-01-01.json"',
          },
        );
      }),
    );
    client.konfiguriere(url: 'https://vrtx.example.de', token: 'jwt-test');

    final export = await client.kontoExport();
    expect(anfrage.method, 'GET');
    expect(anfrage.url.path, '/api/konto/export');
    expect(anfrage.headers['Authorization'], 'Bearer <redacted>');
    expect(export.dateiname, 'vrtx-export-2027-01-01.json');
    expect(export.inhalt, exportJson);
    expect(kontoExportDateiname(null), 'vrtx-export.json');
    expect(kontoExportDateiname('attachment'), 'vrtx-export.json');
    client.dispose();
  });

  test('Konto löschen sendet DELETE mit Passwort-Body und Bearer-Token', () async {
    late http.Request anfrage;
    final client = ApiClient(
      client: MockClient((request) async {
        anfrage = request;
        return http.Response(jsonEncode({'status': 'ok'}), 200);
      }),
    );
    client.konfiguriere(url: 'https://vrtx.example.de', token: 'jwt-test');

    await client.kontoLoeschen('mein-passwort');
    expect(anfrage.method, 'DELETE');
    expect(anfrage.url.path, '/api/konto');
    expect(anfrage.headers['Authorization'], 'Bearer <redacted>');
    expect(jsonDecode(anfrage.body), {'passwort': 'mein-passwort'});
    client.dispose();
  });

  test('Foto-Timeout wird als verständlicher ApiException gemeldet', () async {
    final client = ApiClient(
      visionZeitlimit: const Duration(milliseconds: 10),
      client: MockClient(
        (request) => Future<http.Response>.delayed(
          const Duration(milliseconds: 100),
          () => http.Response('{}', 200),
        ),
      ),
    );
    client.konfiguriere(url: 'https://vrtx.example.de', token: 'jwt-test');
    await expectLater(
      client.foto('YWJj', mimeType: 'image/png'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.code, 'code', 'timeout')
            .having((e) => e.meldung, 'meldung', contains('zu lange')),
      ),
    );
    client.dispose();
  });
}
