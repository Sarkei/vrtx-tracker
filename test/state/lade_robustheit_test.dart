import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/state/lade_robustheit.dart';

void main() {
  group('mitWiederholung', () {
    test(
      'wiederholt transiente Fehler und gibt den spaeteren Wert zurueck',
      () async {
        var aufrufe = 0;

        final ergebnis = await mitWiederholung(() async {
          aufrufe += 1;
          if (aufrufe <= 2) throw const ApiException('x', 0);
          return 42;
        }, warten: (_) async {});

        expect(ergebnis, 42);
        expect(aufrufe, 3);
      },
    );

    test('wirft einen nicht transienten Fehler sofort', () async {
      var aufrufe = 0;

      await expectLater(
        mitWiederholung<int>(() async {
          aufrufe += 1;
          throw const ApiException('x', 400);
        }, warten: (_) async {}),
        throwsA(isA<ApiException>()),
      );

      expect(aufrufe, 1);
    });

    test('wirft nach dem letzten transienten Versuch den Fehler', () async {
      var aufrufe = 0;

      await expectLater(
        mitWiederholung<int>(() async {
          aufrufe += 1;
          throw const ApiException('x', 503);
        }, warten: (_) async {}),
        throwsA(isA<ApiException>()),
      );

      expect(aufrufe, 3);
    });
  });

  test('istTransienterFehler klassifiziert Status und generische Fehler', () {
    expect(istTransienterFehler(const ApiException('x', 0)), isTrue);
    expect(istTransienterFehler(const ApiException('x', 500)), isTrue);
    expect(istTransienterFehler(const ApiException('x', 404)), isFalse);
    expect(istTransienterFehler(Exception('x')), isTrue);
  });
}
