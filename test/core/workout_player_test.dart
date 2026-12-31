import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/workout_player.dart';
import 'package:vrtx_tracker/core/workout_structure.dart';

WorkoutUebung uebung(
  String id, {
  String? blockId,
  TrainingsBlockTyp typ = TrainingsBlockTyp.einzeln,
  int position = 0,
  int saetze = 2,
  int pause = 30,
  int? workSec,
  int? intervalSec,
  int? rounds,
  double? durationMin,
}) => WorkoutUebung(
  clientId: id,
  name: 'Übung $id',
  blockClientId: blockId,
  blockTyp: typ,
  blockPosition: position,
  targetSets: saetze,
  restSec: pause,
  workSec: workSec,
  intervalSec: intervalSec,
  rounds: rounds,
  durationMin: durationMin,
);

void main() {
  group('Workout-Player', () {
    test('Normaler Satz wechselt über eine messbare Pause', () {
      final player = WorkoutPlayer([uebung('a')]);
      expect(player.steps.length, 2);
      player.completeCurrent();
      expect(player.phase, WorkoutPlayerPhase.pause);
      expect(player.remainingSec, 30);
      player.tick(const Duration(seconds: 29));
      expect(player.phase, WorkoutPlayerPhase.pause);
      player.tick(const Duration(seconds: 1));
      expect(player.index, 1);
      expect(player.phase, WorkoutPlayerPhase.arbeit);
      player.completeCurrent();
      expect(player.isDone, true);
      expect(player.completed, 2);
    });

    test('Supersatz wechselt pro Runde die Übung', () {
      final player = WorkoutPlayer([
        uebung('a', blockId: 's', typ: TrainingsBlockTyp.supersatz, pause: 0),
        uebung(
          'b',
          blockId: 's',
          typ: TrainingsBlockTyp.supersatz,
          position: 1,
          pause: 0,
        ),
      ]);
      expect(player.steps.map((s) => s.exerciseClientId).toList(), [
        'a',
        'b',
        'a',
        'b',
      ]);
      expect(player.steps.map((s) => s.round).toList(), [1, 1, 2, 2]);
    });

    test('EMOM arbeitet mit Arbeits- und Restintervall', () {
      final player = WorkoutPlayer([
        uebung(
          'a',
          blockId: 'e',
          typ: TrainingsBlockTyp.emom,
          workSec: 40,
          intervalSec: 60,
          rounds: 2,
          saetze: 2,
        ),
      ]);
      expect(player.remainingSec, 40);
      player.tick(const Duration(seconds: 40));
      expect(player.phase, WorkoutPlayerPhase.pause);
      expect(player.remainingSec, 20);
      player.tick(const Duration(seconds: 20));
      expect(player.index, 1);
      expect(player.remainingSec, 40);
      player.tick(const Duration(seconds: 40));
      expect(player.isDone, true);
    });

    test('AMRAP zählt Runden und beendet sich bei Zeitablauf', () {
      final player = WorkoutPlayer([
        uebung('a', blockId: 'a', typ: TrainingsBlockTyp.amrap, durationMin: 2),
        uebung(
          'b',
          blockId: 'a',
          typ: TrainingsBlockTyp.amrap,
          position: 1,
          durationMin: 2,
        ),
      ]);
      expect(player.amrapRemainingSec, 120);
      player.completeCurrent();
      expect(player.index, 1);
      expect(player.amrapRound, 1);
      player.completeCurrent();
      expect(player.index, 0);
      expect(player.amrapRound, 2);
      player.tick(const Duration(seconds: 120));
      expect(player.isDone, true);
    });

    test('AMRAP-Zeitablauf beendet nur den aktuellen Block', () {
      final player = WorkoutPlayer([
        uebung(
          'a',
          blockId: 'amrap-a',
          typ: TrainingsBlockTyp.amrap,
          durationMin: 1 / 60,
          pause: 0,
        ),
        uebung(
          'b',
          blockId: 'amrap-b',
          typ: TrainingsBlockTyp.amrap,
          durationMin: 1 / 60,
          pause: 0,
        ),
      ]);
      expect(player.currentStep?.exerciseClientId, 'a');
      player.tick(const Duration(seconds: 1));
      expect(player.isDone, isFalse);
      expect(player.index, 1);
      expect(player.currentStep?.exerciseClientId, 'b');
      expect(player.amrapRound, 1);
      expect(player.remainingSec, 1);
      player.tick(const Duration(seconds: 1));
      expect(player.isDone, isTrue);
    });

    test('Überspringen zählt nicht als abgeschlossener Satz', () {
      final player = WorkoutPlayer([uebung('a', pause: 0)]);
      player.skipCurrent();
      expect(player.completed, 0);
      expect(player.index, 1);
    });

    test('Leeres Workout ist sicher abgeschlossen', () {
      final player = WorkoutPlayer(const []);
      expect(player.isDone, true);
      expect(player.currentStep, null);
    });
  });
}
