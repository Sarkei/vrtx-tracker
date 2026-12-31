import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/ernaehrung_entwurf.dart';
import 'package:vrtx_tracker/core/recipe_scaling.dart';

void main() {
  group('ErnaehrungEntwurf', () {
    test('KI- und Fotofelder bleiben nullable und quelle bleibt erhalten', () {
      final entwurf = ErnaehrungEntwurf.fromJson({
        'name': 'Unbekanntes Gericht',
        'menge_g': 250,
        'kcal': null,
        'eiweiss_g': 12.5,
        'quelle': 'ki-foto',
        'kiKonfidenz': 0.42,
        'kiHinweis': 'Bitte prüfen',
      });
      expect(entwurf.gramm, 250);
      expect(entwurf.kcal, isNull);
      expect(entwurf.eiweiss, 12.5);
      expect(entwurf.quelle, 'ki-foto');
      expect(entwurf.kiKonfidenz, 0.42);
      expect(entwurf.validierungsFehler(), contains('Kalorien fehlen'));
    });

    test('Pflichtwerte und Konfidenz werden validiert', () {
      const ungueltig = ErnaehrungEntwurf(
        name: '',
        gramm: 0,
        portionAmount: null,
        kcal: -1,
        kiKonfidenz: 1.2,
      );
      final fehler = ungueltig.validierungsFehler();
      expect(fehler, contains('Name fehlt'));
      expect(fehler, contains('Kalorien fehlen'));
      expect(fehler, contains('Menge fehlt'));
      expect(fehler, contains('Konfidenz außerhalb 0 bis 1'));

      const gueltig = ErnaehrungEntwurf(
        name: 'Brot',
        portionAmount: 1,
        portionUnit: 'Scheibe',
        kcal: 80,
        quelle: 'off',
      );
      expect(gueltig.validierungsFehler(), isEmpty);
    });
  });

  group('Rezept Pflichtwerte und Quellen', () {
    test('Fehlende KI-Kalorien blockieren das komplette Tracking', () {
      const rezept = Rezept(
        clientId: 'rezept-1',
        name: 'Bowl',
        mahlzeit: 'mittag',
        zutaten: [
          RezeptZutat(name: 'Reis', gramm: 200, kcal: 400),
          RezeptZutat(name: 'Unbekannt', gramm: 100, kcal: null),
        ],
      );
      expect(
        () => rezept.diaryEintraege(tagYmd: '2026-12-31'),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Kalorien für Unbekannt'),
          ),
        ),
      );
      final skaliert = rezept.skalierenAufPortionen(2);
      expect(skaliert.zutaten[1].kcal, isNull);
    });

    test('Skalierung erhält foodId, Quelle, Konfidenz und Rezeptbezug', () {
      const rezept = Rezept(
        clientId: 'rezept-42',
        name: 'Bowl',
        mahlzeit: 'mittag',
        portionen: 2,
        quelle: 'ki-rezept',
        zutaten: [
          RezeptZutat(
            foodId: 7,
            name: 'Reis',
            gramm: 200,
            kcal: 400,
            quelle: 'off',
            kiKonfidenz: 0.8,
            kiHinweis: 'Schätzung',
          ),
        ],
      );
      final eintrag = rezept
          .diaryEintraege(tagYmd: '2026-12-30', zielPortionen: 1)
          .single;
      expect(eintrag['foodId'], 7);
      expect(eintrag['gramm'], 100);
      expect(eintrag['kcal'], 200);
      expect(eintrag['quelle'], 'off');
      expect(eintrag['kiKonfidenz'], 0.8);
      expect(eintrag['rezeptClientId'], 'rezept-42');
    });
  });
}
