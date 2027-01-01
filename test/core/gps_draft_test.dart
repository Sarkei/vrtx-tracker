import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/gps_draft.dart';

void main() {
  group('GPS-Draft-Serialisierung (F8a)', () {
    test('Punkte-Roundtrip erhält Lat/Lng/Höhe', () {
      const punkte = [
        [47.1, 11.1, 500.0],
        [47.2, 11.2, 510.5],
        [47.3, 11.3, 0.0],
      ];
      final json = gpsPunkteJson(punkte);
      expect(gpsPunkteParsen(json), punkte);
    });

    test('Punkte ohne Höhe bekommen 0, kaputte Einträge fallen weg', () {
      final punkte = gpsPunkteParsen(
        '[[47.1, 11.1], ["x", 11.2], [47.3], null, [47.4, 11.4, 600]]',
      );
      expect(punkte, [
        [47.1, 11.1, 0.0],
        [47.4, 11.4, 600.0],
      ]);
    });

    test('kaputter Text ergibt leere Punkte und Standard-Segmente', () {
      expect(gpsPunkteParsen('{kein json'), isEmpty);
      expect(gpsPunkteParsen(null), isEmpty);
      expect(gpsSegmentStartsParsen('{kein json'), [0]);
      expect(gpsSegmentStartsParsen(null), [0]);
    });

    test('Segment-Starts werden sortiert und 0 ist immer enthalten', () {
      expect(gpsSegmentStartsParsen('[25, 5]'), [0, 5, 25]);
      expect(gpsSegmentStartsJson([25, 0, 5]), '[0,5,25]');
    });
  });
}
