import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/workout_player.dart';
import 'package:vrtx_tracker/core/workout_session_structure.dart';
import 'package:vrtx_tracker/core/workout_structure.dart';

WorkoutUebung _uebung(
  String id, {
  TrainingsBlockTyp typ = TrainingsBlockTyp.einzeln,
  String? blockId,
  int position = 0,
  int saetze = 1,
  int pause = 0,
  int? workSec,
  int? intervallSec,
  int? runden,
  double? dauerMin,
}) => WorkoutUebung(
  clientId: id,
  name: 'Übung $id',
  targetSets: saetze,
  repsMin: 8,
  repsMax: 10,
  weightKg: 42.5,
  restSec: pause,
  blockTyp: typ,
  blockClientId: blockId,
  blockPosition: position,
  workSec: workSec,
  intervalSec: intervallSec,
  rounds: runden,
  durationMin: dauerMin,
);

void main() {
  group('WorkoutPlayer Snapshot', () {
    test('Pause und nächster Schritt werden verlustfrei wiederhergestellt', () {
      final player = WorkoutPlayer([
        _uebung('a', saetze: 2, pause: 30),
        _uebung('b'),
      ]);
      player.completeCurrent();
      player.tick(const Duration(seconds: 12));
      final snapshot = Map<String, dynamic>.from(player.toJson());

      final resumed = WorkoutPlayer([
        _uebung('a', saetze: 2, pause: 30),
        _uebung('b'),
      ])..restoreJson(snapshot);

      expect(resumed.index, player.index);
      expect(resumed.phase, WorkoutPlayerPhase.pause);
      expect(resumed.remainingSec, 18);
      expect(resumed.completed, 1);
      expect(resumed.toJson(), snapshot);
      resumed.tick(const Duration(seconds: 18));
      expect(resumed.currentStep?.exerciseClientId, 'a');
      expect(resumed.currentStep?.setNr, 2);
    });

    test('AMRAP-Runde und Restzeit überstehen den Neustart', () {
      final uebungen = [
        _uebung(
          'a',
          typ: TrainingsBlockTyp.amrap,
          blockId: 'block',
          dauerMin: 10,
        ),
        _uebung(
          'b',
          typ: TrainingsBlockTyp.amrap,
          blockId: 'block',
          position: 1,
          dauerMin: 10,
        ),
      ];
      final player = WorkoutPlayer(uebungen);
      player.completeCurrent();
      player.completeCurrent();
      player.tick(const Duration(seconds: 61));
      final resumed = WorkoutPlayer(uebungen)
        ..restoreJson(Map<String, dynamic>.from(player.toJson()));
      expect(resumed.amrapRound, 2);
      expect(resumed.currentStep?.exerciseClientId, 'a');
      expect(resumed.remainingSec, 539);
      expect(resumed.toJson(), player.toJson());
    });

    test('Abgeschlossener und ungültiger Stand werden unterschieden', () {
      final uebungen = [_uebung('a')];
      final player = WorkoutPlayer(uebungen)..completeCurrent();
      final resumed = WorkoutPlayer(uebungen)
        ..restoreJson(Map<String, dynamic>.from(player.toJson()));
      expect(resumed.isDone, isTrue);

      final ungueltig = Map<String, dynamic>.from(player.toJson())
        ..['index'] = 99;
      expect(
        () => WorkoutPlayer(uebungen).restoreJson(ungueltig),
        throwsFormatException,
      );
    });
  });

  group('GuidedWorkoutState', () {
    test(
      'Struktur, Player und Satzentwürfe werden versioniert gespeichert',
      () {
        final player = WorkoutPlayer([_uebung('a', pause: 20, saetze: 2)])
          ..completeCurrent();
        final state = GuidedWorkoutState(
          uebungen: [_uebung('a', pause: 20, saetze: 2)],
          player: player.toJson(),
          drafts: {
            '0': {'reps': '9', 'weight': '42,5', 'rpe': '8'},
          },
        );
        final decoded = GuidedWorkoutState.decode(state.encode());
        expect(decoded.uebungen.single.clientId, 'a');
        expect(decoded.uebungen.single.weightKg, 42.5);
        expect(decoded.player['phase'], 'pause');
        expect(decoded.drafts['0']?['reps'], '9');
        expect(decoded.encode(), state.encode());
      },
    );

    test('Fehlende Block-ID und unbekannte Version werden abgelehnt', () {
      expect(
        () => GuidedWorkoutState.decode('{"version":2}'),
        throwsFormatException,
      );
      final ungueltig = GuidedWorkoutState(
        uebungen: [
          _uebung('a', typ: TrainingsBlockTyp.supersatz),
          _uebung('b', typ: TrainingsBlockTyp.supersatz, position: 1),
        ],
        player: const {},
      ).toJson();
      expect(
        () => GuidedWorkoutState.fromJson(ungueltig),
        throwsFormatException,
      );
    });
  });
}
