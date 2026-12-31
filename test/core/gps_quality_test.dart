import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/gps_quality.dart';

void main() {
  final start = DateTime.utc(2026, 12, 30, 12);

  GpsPunkt punkt(
    double lat,
    double lon,
    int sekunden, {
    double? accuracy,
    double? speed,
  }) => GpsPunkt(
    latitude: lat,
    longitude: lon,
    timestamp: start.add(Duration(seconds: sekunden)),
    accuracyM: accuracy,
    speedMps: speed,
  );

  group('GPS-Qualität', () {
    test('Plausible Punkte werden akzeptiert und summiert', () {
      final result = filterGpsPunkte([
        punkt(48.0, 11.0, 0, accuracy: 8),
        punkt(48.0001, 11.0, 10, accuracy: 8),
        punkt(48.0002, 11.0, 20, accuracy: 8),
      ]);
      expect(result.punkte.length, 3);
      expect(result.distanzM, greaterThan(20));
      expect(result.verworfenGesamt, 0);
    });

    test('Ungenaue Punkte und Duplikate werden verworfen', () {
      final result = filterGpsPunkte([
        punkt(48.0, 11.0, 0),
        punkt(48.0, 11.0, 1),
        punkt(48.0001, 11.0, 10, accuracy: 100),
      ]);
      expect(result.punkte.length, 1);
      expect(result.verworfenDuplikat, 1);
      expect(result.verworfenGenauigkeit, 1);
    });

    test('Ein unplausibler Sprung erzeugt keine Distanz', () {
      final result = filterGpsPunkte([
        punkt(48.0, 11.0, 0),
        punkt(48.01, 11.0, 10),
      ]);
      expect(result.punkte.length, 1);
      expect(result.verworfenSprung, 1);
      expect(result.distanzM, 0);
    });

    test('Unplausibles gemeldetes Tempo wird verworfen', () {
      final result = filterGpsPunkte([
        punkt(48.0, 11.0, 0),
        punkt(48.0001, 11.0, 10, speed: 50),
      ]);
      expect(result.verworfenTempo, 1);
      expect(result.punkte.length, 1);
    });

    test('Fehlende Geschwindigkeit bleibt null', () {
      expect(currentSpeedKmh(null), null);
      expect(currentSpeedKmh(punkt(48, 11, 0)), null);
      expect(currentSpeedKmh(punkt(48, 11, 0, speed: 2.5)), 9);
    });
  });
}
