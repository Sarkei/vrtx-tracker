import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/readiness.dart';

void main() {
  final jetzt = DateTime.utc(2026, 12, 30, 12);

  group('Readiness', () {
    test(
      'Ohne Daten gibt es keinen Score und keine automatische Anpassung',
      () {
        final result = evaluateReadiness(ReadinessInput(jetzt: jetzt));
        expect(result.score, null);
        expect(result.empfehlung, ReadinessEmpfehlung.keineDaten);
        expect(result.bestaetigungErforderlich, false);
      },
    );

    test('Gute Werte empfehlen den Plan', () {
      final result = evaluateReadiness(
        ReadinessInput(
          jetzt: jetzt,
          schlafDauer: const Duration(hours: 8),
          schlafQualitaet: 5,
          stress: 1,
          muskelkater: 1,
          garminReadiness: 90,
          datenStand: jetzt,
          garminDatenStand: jetzt,
        ),
      );
      expect(result.empfehlung, ReadinessEmpfehlung.normal);
      expect(result.score, 100);
    });

    test(
      'Schlechter Schlaf führt zu einer bestätigungspflichtigen Reduktion',
      () {
        final result = evaluateReadiness(
          ReadinessInput(
            jetzt: jetzt,
            schlafDauer: const Duration(hours: 5, minutes: 30),
            schlafQualitaet: 3,
            datenStand: jetzt,
          ),
        );
        expect(result.empfehlung, ReadinessEmpfehlung.reduzieren);
        expect(result.bestaetigungErforderlich, true);
      },
    );

    test('Warnsymptome führen zu Pause und medizinischem Hinweis', () {
      final result = evaluateReadiness(
        ReadinessInput(jetzt: jetzt, symptome: const {'fieber'}),
      );
      expect(result.empfehlung, ReadinessEmpfehlung.pause);
      expect(result.gruende.join(), contains('medizinisch abklären'));
    });

    test('Veraltete Garmin-Daten werden nicht als aktuell gewertet', () {
      final result = evaluateReadiness(
        ReadinessInput(
          jetzt: jetzt,
          garminReadiness: 95,
          garminDatenStand: jetzt.subtract(const Duration(hours: 25)),
        ),
      );
      expect(result.datenVeraltet, true);
      expect(result.empfehlung, ReadinessEmpfehlung.keineDaten);
      expect(result.gruende.join(), contains('älter als 24 Stunden'));
    });

    test(
      'Aktuelle manuelle Angaben bleiben trotz altem Garmin-Stand nutzbar',
      () {
        final result = evaluateReadiness(
          ReadinessInput(
            jetzt: jetzt,
            schlafDauer: const Duration(hours: 8),
            garminReadiness: 95,
            datenStand: jetzt,
            garminDatenStand: jetzt.subtract(const Duration(hours: 25)),
          ),
        );
        expect(result.datenVeraltet, true);
        expect(result.empfehlung, ReadinessEmpfehlung.normal);
      },
    );

    test(
      'Garmin-Schlaf wird nicht als manuelle Angabe gespeichert oder gewertet',
      () {
        final result = evaluateReadiness(
          ReadinessInput(
            jetzt: jetzt,
            garminReadiness: 95,
            datenStand: jetzt.subtract(const Duration(hours: 25)),
            garminDatenStand: jetzt,
          ),
        );
        expect(result.empfehlung, ReadinessEmpfehlung.normal);
        expect(result.datenVeraltet, false);
      },
    );

    test('Planvorschlag reduziert, verschiebt oder pausiert ausdrücklich', () {
      const reduzierung = ReadinessPlanVorschlag(
        dauerFaktor: 0.75,
        distanzFaktor: 0.75,
        verschiebenUmTage: 0,
        pause: false,
      );
      expect(reduzierung.dauerFaktor, 0.75);
      final result = evaluateReadiness(
        ReadinessInput(jetzt: jetzt, symptome: const {'husten'}),
      );
      final vorschlag = proposeCardioAdjustment(
        readiness: result,
        geplanteDauer: const Duration(minutes: 60),
        geplanteDistanzM: 10000,
      );
      expect(vorschlag.verschiebenUmTage, 1);
    });
  });
}
