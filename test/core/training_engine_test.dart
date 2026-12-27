import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/training_engine.dart';

void main() {
  group('Trainingsgenerator', () {
    test('zwei Ganzkörpereinheiten enthalten echte Übungen', () {
      final workouts = TrainingsGenerator().erzeugen(const GeneratorKonfiguration(
        ziel: PlanZiel.allgemein,
        erfahrung: Erfahrung.einsteiger,
        tageProWoche: 2,
        minutenProEinheit: 45,
        equipment: {'Langhantel', 'Kurzhantel', 'Gerät', 'Kabel'},
      ));
      expect(workouts, hasLength(2));
      for (final workout in workouts) {
        expect(workout.uebungen, isNotEmpty);
        expect(workout.geschaetzteMinuten, greaterThan(0));
        for (final uebung in workout.uebungen) {
          expect(uebung.saetze, greaterThanOrEqualTo(2));
          expect(uebung.repetitionenMax, greaterThan(uebung.repetitionenMin));
        }
      }
    });

    test('Equipmentfilter lässt nicht verfügbares Gerät nicht zu', () {
      final workouts = TrainingsGenerator().erzeugen(const GeneratorKonfiguration(
        ziel: PlanZiel.muskelaufbau,
        erfahrung: Erfahrung.fortgeschritten,
        tageProWoche: 3,
        minutenProEinheit: 60,
        equipment: {'Eigengewicht'},
      ));
      final namen = workouts.expand((w) => w.uebungen).map((u) => u.name).toSet();
      expect(namen.contains('Kniebeuge'), isFalse);
      expect(namen.contains('Bankdrücken'), isFalse);
      expect(namen.contains('Liegestütz'), isTrue);
    });

    test('ungültige Zeit und Wochenumfang werden abgelehnt', () {
      expect(
        () => TrainingsGenerator().erzeugen(const GeneratorKonfiguration(
          ziel: PlanZiel.kraft,
          erfahrung: Erfahrung.erfahren,
          tageProWoche: 7,
          minutenProEinheit: 10,
          equipment: {},
        )),
        throwsArgumentError,
      );
    });
  });

  group('Adaptive Trainingssteuerung', () {
    test('starke Schmerzen stoppen die Belastung', () {
      final empfehlung = adaptiveEmpfehlung(const TrainingsFeedback(schmerzen: 8));
      expect(empfehlung.pauseEmpfohlen, isTrue);
      expect(empfehlung.volumenFaktor, 0);
    });

    test('wenig Schlaf und hoher Muskelkater reduzieren das Volumen', () {
      final empfehlung = adaptiveEmpfehlung(const TrainingsFeedback(
        schlafStunden: 4.5,
        muskelkater: 8,
        readiness: 35,
      ));
      expect(empfehlung.deload, isTrue);
      expect(empfehlung.volumenFaktor, lessThanOrEqualTo(0.6));
    });

    test('gute Erholung erlaubt den Plan', () {
      final empfehlung = adaptiveEmpfehlung(const TrainingsFeedback(
        schlafStunden: 8,
        muskelkater: 1,
        readiness: 82,
      ));
      expect(empfehlung.volumenFaktor, 1);
      expect(empfehlung.deload, isFalse);
    });
  });

  group('Progressive Overload', () {
    test('oberes Wiederholungsende mit moderatem RPE steigert die Last', () {
      final ergebnis = progressiveOverload(
        aktuellesGewicht: 60,
        erreichteWiederholungen: 10,
        zielWiederholungen: 10,
        rpe: 7.5,
        unterkoerper: false,
        empfehlung: adaptiveEmpfehlung(const TrainingsFeedback(readiness: 80)),
      );
      expect(ergebnis.gesteigert, isTrue);
      expect(ergebnis.gewichtKg, greaterThan(60));
      expect(ergebnis.repetitionen, lessThan(10));
    });

    test('Deload verhindert eine Laststeigerung', () {
      final ergebnis = progressiveOverload(
        aktuellesGewicht: 60,
        erreichteWiederholungen: 10,
        zielWiederholungen: 10,
        rpe: 7,
        unterkoerper: false,
        empfehlung: adaptiveEmpfehlung(const TrainingsFeedback(schlafStunden: 4)),
      );
      expect(ergebnis.gesteigert, isFalse);
      expect(ergebnis.gewichtKg, 60);
    });
  });
}
