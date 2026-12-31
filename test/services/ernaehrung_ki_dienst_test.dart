import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/services/ernaehrung_ki_dienst.dart';

void main() {
  test('Textservice validiert die Antwort und erhält Unsicherheit', () async {
    late http.Request anfrage;
    final api = ApiClient(
      client: MockClient((request) async {
        anfrage = request;
        return http.Response(
          jsonEncode({
            'lebensmittel': [
              {
                'name': 'Haferflocken',
                'gramm': 50,
                'kcal': null,
                'quelle': 'ki-text',
                'kiKonfidenz': 0.61,
                'kiHinweis': 'Bitte ergänzen',
              },
            ],
            'hinweis': null,
          }),
          200,
        );
      }),
    );
    addTearDown(api.dispose);
    api.konfiguriere(url: 'https://vrtx.test', token: 'token');
    final dienst = ErnaehrungKiDienst(api);

    final entwuerfe = await dienst.text('50 g Haferflocken');
    expect(anfrage.url.path, '/api/ernaehrung/text');
    expect(jsonDecode(anfrage.body)['text'], '50 g Haferflocken');
    expect(entwuerfe.single.kcal, isNull);
    expect(entwuerfe.single.quelle, 'ki-text');
    expect(entwuerfe.single.kiKonfidenz, 0.61);
    expect(entwuerfe.single.validierungsFehler(), contains('Kalorien fehlen'));
  });

  test('Rezeptservice übernimmt Zutaten, Warnungen und gültige Client-ID', () async {
    late http.Request anfrage;
    final api = ApiClient(
      client: MockClient((request) async {
        anfrage = request;
        return http.Response(
          jsonEncode({
            'rezept': {
              'name': 'Bowl',
              'mahlzeit': 'mittag',
              'portionen': 2,
              'anleitung': null,
              'quelle': 'ki-rezept',
              'kiKonfidenz': 0.7,
              'zutaten': [
                {
                  'name': 'Reis',
                  'gramm': 200,
                  'kcal': 400,
                  'quelle': 'ki-rezept',
                  'kiKonfidenz': 0.7,
                },
              ],
            },
            'warnungen': ['Barcode nicht erreichbar'],
          }),
          200,
        );
      }),
    );
    addTearDown(api.dispose);
    api.konfiguriere(url: 'https://vrtx.test', token: 'token');
    final dienst = ErnaehrungKiDienst(api);

    final ergebnis = await dienst.rezept(
      text: 'Bowl',
      barcodes: ['12345678'],
      suchtreffer: [
        {'name': 'Joghurt', 'kcal100': 150},
      ],
    );
    final body = jsonDecode(anfrage.body) as Map<String, dynamic>;
    expect(anfrage.url.path, '/api/rezepte/generate');
    expect(body['barcodes'], ['12345678']);
    expect(body['suchtreffer'], hasLength(1));
    expect(ergebnis.warnungen, ['Barcode nicht erreichbar']);
    expect(ergebnis.rezept.clientId, matches(RegExp(r'^r-\d+$')));
    expect(ergebnis.rezept.zutaten.single.sortIndex, 0);
    expect(ergebnis.rezept.zutaten.single.kcal, 400);
  });

  test('Fehlende Listen werden als Serverfehler abgelehnt', () async {
    final api = ApiClient(
      client: MockClient((request) async => http.Response('{}', 200)),
    );
    addTearDown(api.dispose);
    api.konfiguriere(url: 'https://vrtx.test', token: 'token');
    final dienst = ErnaehrungKiDienst(api);
    expect(() => dienst.text('Test'), throwsA(isA<ApiException>()));
  });
}
