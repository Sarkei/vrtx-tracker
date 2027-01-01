import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/einkaufsliste.dart';
import 'package:vrtx_tracker/core/recipe_scaling.dart';

void main() {
  group('einkaufslisteAggregieren', () {
    test('leere Eingabe ergibt leere Liste', () {
      expect(einkaufslisteAggregieren(const []), isEmpty);
    });

    test('leere Namen werden übersprungen', () {
      final liste = einkaufslisteAggregieren(const [
        EinkaufsZutat(name: '  '),
        EinkaufsZutat(name: 'Mehl', menge: 500, einheit: 'g'),
      ]);
      expect(liste, hasLength(1));
      expect(liste.single.name, 'Mehl');
    });

    test('gleiche Zutat wird trotz Schreibweise zusammengefasst', () {
      final liste = einkaufslisteAggregieren(const [
        EinkaufsZutat(name: 'Mehl', menge: 500, einheit: 'g'),
        EinkaufsZutat(name: '  mehl ', menge: 250, einheit: 'g'),
        EinkaufsZutat(name: 'MEHL', menge: 250, einheit: 'g'),
      ]);
      expect(liste, hasLength(1));
      expect(liste.single.name, 'Mehl');
      expect(liste.single.menge, 1000);
      expect(liste.single.einheit, 'g');
      expect(liste.single.mengenText, '1000 g');
    });

    test('Einheiten-Synonyme verschmelzen, ohne Umrechnung', () {
      final liste = einkaufslisteAggregieren(const [
        EinkaufsZutat(name: 'Mehl', menge: 500, einheit: 'Gramm'),
        EinkaufsZutat(name: 'Mehl', menge: 100, einheit: 'g'),
      ]);
      expect(liste, hasLength(1));
      expect(liste.single.menge, 600);
      expect(liste.single.einheit, 'g');
    });

    test('unterschiedliche Einheiten bleiben getrennte Einträge', () {
      final liste = einkaufslisteAggregieren(const [
        EinkaufsZutat(name: 'Mehl', menge: 1, einheit: 'kg'),
        EinkaufsZutat(name: 'Mehl', menge: 500, einheit: 'g'),
        EinkaufsZutat(name: 'Milch', menge: 500, einheit: 'ml'),
        EinkaufsZutat(name: 'Milch', menge: 1, einheit: 'l'),
      ]);
      expect(liste, hasLength(4));
      final mehl = liste.where((e) => e.name == 'Mehl').toList();
      expect(mehl.map((e) => e.einheit).toSet(), {'kg', 'g'});
      expect(mehl.map((e) => e.menge).toSet(), {1.0, 500.0});
    });

    test('Einträge ohne Menge verschmelzen nur untereinander', () {
      final liste = einkaufslisteAggregieren(const [
        EinkaufsZutat(name: 'Salz'),
        EinkaufsZutat(name: 'salz'),
        EinkaufsZutat(name: 'Salz', menge: 5, einheit: 'g'),
      ]);
      expect(liste, hasLength(2));
      final ohne = liste.where((e) => e.menge == null).toList();
      expect(ohne, hasLength(1));
      final mit = liste.where((e) => e.menge != null).toList();
      expect(mit, hasLength(1));
      expect(mit.single.menge, 5);
      expect(mit.single.einheit, 'g');
    });

    test('Quellen werden ohne Duplikate gesammelt', () {
      final liste = einkaufslisteAggregieren(const [
        EinkaufsZutat(name: 'Ei', menge: 2, quelle: 'Pasta'),
        EinkaufsZutat(name: 'Ei', menge: 3, quelle: 'Kuchen'),
        EinkaufsZutat(name: 'Ei', menge: 1, quelle: 'Pasta'),
      ]);
      expect(liste.single.menge, 6);
      expect(liste.single.quellen, ['Pasta', 'Kuchen']);
    });

    test('Ergebnis ist nach Namen sortiert', () {
      final liste = einkaufslisteAggregieren(const [
        EinkaufsZutat(name: 'Zucker', menge: 100, einheit: 'g'),
        EinkaufsZutat(name: 'Butter', menge: 250, einheit: 'g'),
        EinkaufsZutat(name: 'apfel', menge: 3),
      ]);
      expect(liste.map((e) => e.name), ['apfel', 'Butter', 'Zucker']);
    });
  });

  group('einkaufslisteErweitern', () {
    test('summiert in offene Einträge, lässt erledigte in Ruhe', () {
      final bestand = [
        const EinkaufsEintrag(name: 'Mehl', menge: 500, einheit: 'g'),
        const EinkaufsEintrag(
          name: 'Milch',
          menge: 1,
          einheit: 'l',
          erledigt: true,
        ),
      ];
      final neu = einkaufslisteErweitern(bestand, const [
        EinkaufsZutat(name: 'mehl', menge: 250, einheit: 'g'),
        EinkaufsZutat(name: 'Milch', menge: 1, einheit: 'l'),
        EinkaufsZutat(name: 'Eier', menge: 6),
      ]);
      expect(neu, hasLength(4));
      expect(neu[0].menge, 750);
      expect(neu[1].erledigt, isTrue);
      // Neue Einträge werden in Aggregations-Sortierung (Name) angehängt:
      // „Eier“ vor der neuen, offenen „Milch“.
      expect(neu[2].name, 'Eier');
      expect(neu[3].name, 'Milch');
      expect(neu[3].erledigt, isFalse);
    });
  });

  group('zutatenAusRezept', () {
    const rezept = Rezept(
      clientId: 'r-1',
      name: 'Pasta',
      mahlzeit: 'mittag',
      portionen: 2,
      zutaten: [
        RezeptZutat(name: 'Nudeln', gramm: 500, kcal: 1750, sortIndex: 1),
        RezeptZutat(
          name: 'Eier',
          portionAmount: 4,
          portionUnit: 'Stück',
          kcal: 280,
          sortIndex: 0,
        ),
        RezeptZutat(name: 'Salz', kcal: 0, sortIndex: 2),
      ],
    );

    test('Gramm gewinnt, Portion als Rückfall, Reihenfolge nach sortIndex',
        () {
      final zutaten = zutatenAusRezept(rezept);
      expect(zutaten.map((z) => z.name), ['Eier', 'Nudeln', 'Salz']);
      expect(zutaten[0].menge, 4);
      expect(zutaten[0].einheit, 'Stück');
      expect(zutaten[1].menge, 500);
      expect(zutaten[1].einheit, 'g');
      expect(zutaten[2].menge, isNull);
      expect(zutaten.every((z) => z.quelle == 'Pasta'), isTrue);
    });

    test('Skalierung auf Zielportionen rechnet Mengen um', () {
      final zutaten = zutatenAusRezept(rezept, zielPortionen: 4);
      expect(zutaten[1].menge, 1000);
      expect(zutaten[0].menge, 8);
    });

    test('Aggregation über zwei Rezepte fasst Zutaten zusammen', () {
      const kuchen = Rezept(
        clientId: 'r-2',
        name: 'Kuchen',
        mahlzeit: 'mittag',
        zutaten: [
          RezeptZutat(
            name: 'eier',
            portionAmount: 2,
            portionUnit: 'Stück',
            kcal: 140,
          ),
        ],
      );
      final liste = einkaufslisteAggregieren([
        ...zutatenAusRezept(rezept),
        ...zutatenAusRezept(kuchen),
      ]);
      final eier = liste.singleWhere((e) => e.name == 'Eier');
      expect(eier.menge, 6);
      expect(eier.quellen, ['Pasta', 'Kuchen']);
    });
  });

  group('parseZutatenZeile', () {
    test('leere Eingabe ergibt null', () {
      expect(parseZutatenZeile('   '), isNull);
    });

    test('Menge und Einheit vorne', () {
      final z = parseZutatenZeile('200 g Mehl')!;
      expect(z.menge, 200);
      expect(z.einheit, 'g');
      expect(z.name, 'Mehl');
    });

    test('Menge und Einheit hinten', () {
      final z = parseZutatenZeile('Mehl 200 g')!;
      expect(z.menge, 200);
      expect(z.einheit, 'g');
      expect(z.name, 'Mehl');
    });

    test('nur Menge ohne Einheit', () {
      final z = parseZutatenZeile('2 Eier')!;
      expect(z.menge, 2);
      expect(z.einheit, isNull);
      expect(z.name, 'Eier');
    });

    test('Dezimalkomma und Bruch werden gelesen', () {
      expect(parseZutatenZeile('1,5 l Milch')!.menge, 1.5);
      final bruch = parseZutatenZeile('1/2 Zitrone')!;
      expect(bruch.menge, 0.5);
      expect(bruch.name, 'Zitrone');
    });

    test('unbekanntes Wort nach der Menge gehört zum Namen', () {
      final z = parseZutatenZeile('2 reife Bananen')!;
      expect(z.menge, 2);
      expect(z.einheit, isNull);
      expect(z.name, 'reife Bananen');
    });

    test('Bereiche werden nicht zerlegt, Zeile bleibt Name', () {
      final z = parseZutatenZeile('2-3 Eier')!;
      expect(z.menge, isNull);
      expect(z.name, '2-3 Eier');
    });

    test('nur Name bleibt Name', () {
      final z = parseZutatenZeile('Küchenpapier')!;
      expect(z.menge, isNull);
      expect(z.einheit, isNull);
      expect(z.name, 'Küchenpapier');
    });
  });

  group('JSON-Persistenz', () {
    test('Roundtrip erhält alle Felder', () {
      const original = [
        EinkaufsEintrag(
          name: 'Mehl',
          menge: 1000,
          einheit: 'g',
          erledigt: true,
          quellen: ['Pasta'],
        ),
        EinkaufsEintrag(name: 'Salz'),
      ];
      final gelesen = einkaufslisteAusJson(einkaufslisteZuJson(original));
      expect(gelesen, hasLength(2));
      expect(gelesen[0].name, 'Mehl');
      expect(gelesen[0].menge, 1000);
      expect(gelesen[0].einheit, 'g');
      expect(gelesen[0].erledigt, isTrue);
      expect(gelesen[0].quellen, ['Pasta']);
      expect(gelesen[1].menge, isNull);
      expect(gelesen[1].erledigt, isFalse);
    });

    test('defektes JSON ergibt leere Liste statt Fehler', () {
      expect(einkaufslisteAusJson(null), isEmpty);
      expect(einkaufslisteAusJson(''), isEmpty);
      expect(einkaufslisteAusJson('{kaputt'), isEmpty);
      expect(einkaufslisteAusJson('{"kein":"array"}'), isEmpty);
      expect(einkaufslisteAusJson('[{"menge":5}]'), isEmpty);
    });
  });
}
