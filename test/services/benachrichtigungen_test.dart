import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/erinnerungsplan.dart';
import 'package:vrtx_tracker/services/benachrichtigungen.dart';

class FakeErinnerungsAdapter implements ErinnerungsAdapter {
  final List<int> abgebrochen = [];
  final List<GeplanteErinnerung> geplant = [];
  final List<String> angezeigt = [];

  @override
  Future<void> initialisieren() async {}

  @override
  Future<void> abbrechen(int id) async {
    abgebrochen.add(id);
  }

  @override
  Future<void> planen(GeplanteErinnerung erinnerung) async {
    geplant.add(erinnerung);
  }

  @override
  Future<void> zeigen(String titel, String text) async {
    angezeigt.add('$titel: $text');
  }
}

void main() {
  test(
    'Android löscht nur eigene IDs und plant Wasser im echten 2-Stunden-Raster',
    () async {
      final adapter = FakeErinnerungsAdapter();
      final dienst = BenachrichtigungsDienst(
        androidAdapter: adapter,
        windowsFuerTest: false,
      );
      final start = DateTime(2026, 12, 31, 10);
      await withClock(Clock.fixed(start), () async {
        await dienst.konfiguriere(
          trainingsErinnerung: true,
          trainingsZeit: '18:00',
          wasserErinnerung: true,
        );
      });

      expect(adapter.abgebrochen, [
        trainingsErinnerungId,
        ...List.generate(
          wasserErinnerungAnzahl,
          (i) => wasserErinnerungIdStart + i,
        ),
      ]);
      expect(adapter.geplant, hasLength(1 + wasserErinnerungAnzahl));
      final training = adapter.geplant.first;
      expect(training.id, trainingsErinnerungId);
      expect(training.termin, DateTime(2026, 12, 31, 18));
      expect(training.taeglich, isTrue);
      final wasser = adapter.geplant.skip(1).toList();
      expect(wasser.first.termin, start.add(const Duration(hours: 2)));
      expect(wasser.last.termin, start.add(const Duration(hours: 24)));
      for (var index = 0; index < wasser.length; index += 1) {
        expect(wasser[index].id, wasserErinnerungIdStart + index);
        expect(wasser[index].taeglich, isTrue);
        if (index > 0) {
          expect(
            wasser[index].termin.difference(wasser[index - 1].termin),
            const Duration(hours: 2),
          );
        }
      }

      await withClock(
        Clock.fixed(start.add(const Duration(hours: 1))),
        () async {
          await dienst.konfiguriere(
            trainingsErinnerung: false,
            trainingsZeit: '18:00',
            wasserErinnerung: false,
          );
        },
      );
      expect(adapter.geplant, hasLength(13));
      expect(adapter.abgebrochen.length, 26);
      dienst.beenden();
    },
  );

  test(
    'Windows löst weder sofort noch doppelt aus und wartet zwei Stunden',
    () async {
      final adapter = FakeErinnerungsAdapter();
      final dienst = BenachrichtigungsDienst(
        windowsAdapter: adapter,
        windowsFuerTest: true,
      );
      final start = DateTime(2026, 12, 31, 10);
      await withClock(Clock.fixed(start), () async {
        await dienst.konfiguriere(
          trainingsErinnerung: false,
          trainingsZeit: '18:00',
          wasserErinnerung: true,
        );
        dienst.pruefeWindowsErinnerungen();
      });
      expect(adapter.angezeigt, isEmpty);

      await withClock(
        Clock.fixed(start.add(const Duration(hours: 1, minutes: 59))),
        () async {
          dienst.pruefeWindowsErinnerungen();
        },
      );
      expect(adapter.angezeigt, isEmpty);

      await withClock(
        Clock.fixed(start.add(const Duration(hours: 2))),
        () async {
          dienst.pruefeWindowsErinnerungen();
          dienst.pruefeWindowsErinnerungen();
        },
      );
      expect(adapter.angezeigt, hasLength(1));

      await withClock(
        Clock.fixed(start.add(const Duration(hours: 4))),
        () async {
          dienst.pruefeWindowsErinnerungen();
        },
      );
      expect(adapter.angezeigt, hasLength(2));
      dienst.beenden();
    },
  );
}
