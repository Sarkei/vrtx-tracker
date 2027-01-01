import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/fasten.dart';

void main() {
  final start = DateTime(2027, 1, 1, 20, 0);

  group('fastenStatus', () {
    test('nicht gestartet: kein Start, Fortschritt 0, volle Zieldauer offen', () {
      final status = fastenStatus(const FastenZustand(), start);
      expect(status.phase, FastenPhase.nichtGestartet);
      expect(status.start, isNull);
      expect(status.zielZeit, isNull);
      expect(status.vergangen, Duration.zero);
      expect(status.verbleibend, const Duration(hours: 16));
      expect(status.fortschritt, 0);
    });

    test('laufend: vergangen, verbleibend und Fortschritt aus Start + Ziel', () {
      final zustand = FastenZustand(start: start, zielStunden: 16);
      final status = fastenStatus(zustand, start.add(const Duration(hours: 8)));
      expect(status.phase, FastenPhase.laeuft);
      expect(status.start, start);
      expect(status.zielZeit, start.add(const Duration(hours: 16)));
      expect(status.vergangen, const Duration(hours: 8));
      expect(status.verbleibend, const Duration(hours: 8));
      expect(status.fortschritt, 0.5);
    });

    test('genau am Ziel: abgeschlossen, nichts verbleibend, Fortschritt 1', () {
      final zustand = FastenZustand(start: start, zielStunden: 18);
      final status = fastenStatus(
        zustand,
        start.add(const Duration(hours: 18)),
      );
      expect(status.phase, FastenPhase.abgeschlossen);
      expect(status.verbleibend, Duration.zero);
      expect(status.fortschritt, 1.0);
    });

    test('Ziel überschritten: Fortschritt bleibt bei 1 gekappt', () {
      final zustand = FastenZustand(start: start, zielStunden: 16);
      final status = fastenStatus(
        zustand,
        start.add(const Duration(hours: 26)),
      );
      expect(status.phase, FastenPhase.abgeschlossen);
      expect(status.vergangen, const Duration(hours: 26));
      expect(status.verbleibend, Duration.zero);
      expect(status.fortschritt, 1.0);
    });

    test('kurz vor dem Ziel: noch laufend, Fortschritt knapp unter 1', () {
      final zustand = FastenZustand(start: start, zielStunden: 20);
      final status = fastenStatus(
        zustand,
        start.add(const Duration(hours: 19, minutes: 59)),
      );
      expect(status.phase, FastenPhase.laeuft);
      expect(status.verbleibend, const Duration(minutes: 1));
      expect(status.fortschritt, lessThan(1.0));
      expect(status.fortschritt, greaterThan(0.99));
    });

    test('Start in der Zukunft zählt als gerade begonnen', () {
      final zustand = FastenZustand(start: start, zielStunden: 16);
      final status = fastenStatus(
        zustand,
        start.subtract(const Duration(hours: 1)),
      );
      expect(status.phase, FastenPhase.laeuft);
      expect(status.vergangen, Duration.zero);
      expect(status.fortschritt, 0);
      expect(status.verbleibend, const Duration(hours: 16));
    });
  });

  group('fastenZielFuerStunden', () {
    test('liefert die angebotenen Fenster mit Bezeichnung', () {
      expect(fastenZielFuerStunden(16).bezeichnung, '16:8');
      expect(fastenZielFuerStunden(18).bezeichnung, '18:6');
      expect(fastenZielFuerStunden(20).bezeichnung, '20:4');
    });

    test('unbekannte Stunden fallen auf das Standardziel zurück', () {
      expect(fastenZielFuerStunden(12).stunden, standardFastenZielStunden);
      expect(fastenZielFuerStunden(0).stunden, standardFastenZielStunden);
    });
  });

  group('FastenZustand JSON', () {
    test('Roundtrip erhält Start und Ziel', () {
      final zustand = FastenZustand(start: start, zielStunden: 20);
      final gelesen = fastenZustandAusJson(fastenZustandZuJson(zustand));
      expect(gelesen.start, start);
      expect(gelesen.zielStunden, 20);
      expect(gelesen.laeuft, isTrue);
    });

    test('Roundtrip ohne Start bleibt nicht gestartet', () {
      const zustand = FastenZustand(zielStunden: 18);
      final gelesen = fastenZustandAusJson(fastenZustandZuJson(zustand));
      expect(gelesen.start, isNull);
      expect(gelesen.zielStunden, 18);
      expect(gelesen.laeuft, isFalse);
    });

    test('leere und defekte Inhalte ergeben den Ausgangszustand', () {
      for (final roh in [null, '', '   ', 'kaputt', '[]', '{"start": 5}']) {
        final gelesen = fastenZustandAusJson(roh);
        expect(gelesen.start, isNull, reason: 'Eingabe: $roh');
        expect(
          gelesen.zielStunden,
          standardFastenZielStunden,
          reason: 'Eingabe: $roh',
        );
      }
    });

    test('unbekanntes Ziel im Bestand fällt auf das Standardziel zurück', () {
      final gelesen = fastenZustandAusJson(
        '{"start": null, "zielStunden": 99}',
      );
      expect(gelesen.zielStunden, standardFastenZielStunden);
    });

    test('unlesbarer Start im Bestand ergibt nicht gestartet', () {
      final gelesen = fastenZustandAusJson(
        '{"start": "kein-datum", "zielStunden": 18}',
      );
      expect(gelesen.start, isNull);
      expect(gelesen.zielStunden, 18);
    });
  });
}
