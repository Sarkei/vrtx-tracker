import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/recipe_scaling.dart';

void main() {
  const rezept = Rezept(
    clientId: 'r1',
    name: 'Bowl',
    mahlzeit: 'mittag',
    portionen: 2,
    quelle: 'ki',
    kiKonfidenz: 0.8,
    zutaten: [
      RezeptZutat(
        name: 'Reis',
        gramm: 200,
        kcal: 400,
        eiweiss: 8,
        sortIndex: 1,
      ),
      RezeptZutat(
        name: 'Gemüse',
        portionAmount: 1,
        portionUnit: 'Portion',
        kcal: 100,
        sortIndex: 0,
      ),
    ],
  );

  group('Rezeptskalierung', () {
    test('Portionen skalieren Mengen und Nährwerte, null bleibt null', () {
      final halb = rezept.skalierenAufPortionen(1);
      expect(halb.zutaten[0].gramm, 100);
      expect(halb.zutaten[0].kcal, 200);
      expect(halb.zutaten[0].fett, null);
      expect(halb.zutaten[1].portionAmount, 0.5);
      expect(halb.portionen, 1);
    });

    test(
      'Komplett-Tracking erzeugt sortierte Einträge für einen vergangenen Tag',
      () {
        final eintraege = rezept.diaryEintraege(
          tagYmd: '2026-12-29',
          zielPortionen: 4,
        );
        expect(eintraege.length, 2);
        expect(eintraege[0]['name'], 'Gemüse');
        expect(eintraege[0]['tagYmd'], '2026-12-29');
        expect(eintraege[1]['gramm'], 400);
        expect(eintraege[1]['kcal'], 800);
        expect(eintraege[1]['rezeptClientId'], 'r1');
      },
    );

    test('Ungültiges Datum und ungültige Portionen werden abgelehnt', () {
      expect(
        () => rezept.diaryEintraege(tagYmd: '30.12.2026'),
        throwsArgumentError,
      );
      expect(() => rezept.skalierenAufPortionen(0), throwsArgumentError);
    });
  });
}
