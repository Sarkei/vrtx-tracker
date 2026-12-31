import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/route_models.dart';

void main() {
  group('Routenmodell', () {
    test('Standard-Polyline mit Präzision 5 wird korrekt dekodiert', () {
      const encoded = '_p~iF~ps|U_ulLnnqC_mqNvxq`@';
      final punkte = decodeValhallaShape(encoded, precision: 5);
      expect(punkte.length, 3);
      expect(punkte[0].latitude, closeTo(38.5, 0.000001));
      expect(punkte[0].longitude, closeTo(-120.2, 0.000001));
      expect(punkte[1].latitude, closeTo(40.7, 0.000001));
      expect(punkte[2].longitude, closeTo(-126.453, 0.000001));
    });

    test('Unvollständige Polyline wird abgelehnt', () {
      expect(() => decodeValhallaShape('_p~iF'), throwsFormatException);
    });

    test('Route bleibt mit Shape und Manövern offline nutzbar', () {
      final route = CardioRoute(
        clientId: 'r1',
        name: 'Testroute',
        profil: RouteProfil.gravel,
        zielDistanzM: 10000,
        tatsaechlicheDistanzM: 10500,
        dauerS: 1800,
        encodedShape: 'stored',
        shape: const [RoutePunkt(48, 11), RoutePunkt(48.01, 11.01)],
        manoever: const [
          RouteManaver(instruction: 'Rechts abbiegen', distanzM: 100),
        ],
        erstelltAm: DateTime.utc(2026, 12, 30),
      );
      expect(route.istOfflineNutzbar, true);
      expect(route.distanzAbweichungM, 500);
      final kopie = CardioRoute.fromJson(route.toJson());
      expect(kopie.shape.length, 2);
      expect(kopie.manoever.first.instruction, 'Rechts abbiegen');
      expect(kopie.profil, RouteProfil.gravel);
    });
  });
}
