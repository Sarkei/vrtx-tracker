import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';
import 'package:vrtx_tracker/core/health_connect.dart';
import 'package:vrtx_tracker/data/health_connect.dart';

HealthRohWert _wert(HealthWertArt art, double wert) {
  final zeit = DateTime.utc(2025);
  return HealthRohWert(art: art, wert: wert, von: zeit, bis: zeit);
}

void main() {
  group('healthWerteSammeln', () {
    test('einzelne fehlgeschlagene Typen werden übersprungen', () async {
      final schritte = _wert(HealthWertArt.schritte, 1234);
      final herzfrequenz = _wert(HealthWertArt.herzfrequenz, 120);
      final gewicht = _wert(HealthWertArt.gewicht, 80.5);

      final ergebnis = await healthWerteSammeln(
        [
          HealthDataType.STEPS,
          HealthDataType.SLEEP_SESSION,
          HealthDataType.HEART_RATE,
          HealthDataType.SLEEP_DEEP,
          HealthDataType.WEIGHT,
        ],
        (typ) async {
          switch (typ) {
            case HealthDataType.STEPS:
              return [schritte];
            case HealthDataType.HEART_RATE:
              return [herzfrequenz];
            case HealthDataType.WEIGHT:
              return [gewicht];
            default:
              throw StateError('Typ nicht lesbar');
          }
        },
      );

      expect(ergebnis.fehler, isNull);
      expect(ergebnis.werte, [schritte, herzfrequenz, gewicht]);
    });

    test('Fehler wird gemeldet, wenn alle Typen fehlschlagen', () async {
      final ergebnis = await healthWerteSammeln(
        [HealthDataType.STEPS, HealthDataType.HEART_RATE],
        (_) async => throw StateError('Typ nicht lesbar'),
      );

      expect(
        ergebnis.fehler,
        'Health-Connect-Daten konnten nicht gelesen werden.',
      );
      expect(ergebnis.werte, isEmpty);
    });

    test('leere Ergebnisse ohne Lesefehler bleiben fehlerfrei', () async {
      final ergebnis = await healthWerteSammeln(
        [HealthDataType.STEPS, HealthDataType.HEART_RATE],
        (_) async => <HealthRohWert>[],
      );

      expect(ergebnis.fehler, isNull);
      expect(ergebnis.werte, isEmpty);
    });

    test('leere Typenliste liefert ein leeres fehlerfreies Ergebnis', () async {
      final ergebnis = await healthWerteSammeln(
        <HealthDataType>[],
        (_) async => throw StateError('Darf nicht aufgerufen werden'),
      );

      expect(ergebnis.fehler, isNull);
      expect(ergebnis.werte, isEmpty);
    });
  });
}
