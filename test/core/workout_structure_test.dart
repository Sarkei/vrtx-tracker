import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/workout_structure.dart';

WorkoutUebung uebung(
  String id, {
  String? blockId,
  TrainingsBlockTyp typ = TrainingsBlockTyp.einzeln,
  int position = 0,
  int saetze = 3,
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
  workSec: workSec,
  intervalSec: intervalSec,
  rounds: rounds,
  durationMin: durationMin,
);

void main() {
  group('Workout-Struktur', () {
    test('Bestehende Einzelübungen bleiben ohne neue Felder gültig', () {
      expect(validateWorkoutStructure([uebung('a')]), isEmpty);
    });

    test('Supersatz mit zwei Übungen ist gültig', () {
      final fehler = validateWorkoutStructure([
        uebung('a', blockId: 's', typ: TrainingsBlockTyp.supersatz, saetze: 2),
        uebung(
          'b',
          blockId: 's',
          typ: TrainingsBlockTyp.supersatz,
          position: 1,
          saetze: 2,
        ),
      ]);
      expect(fehler, isEmpty);
    });

    test('Supersatz ohne zweite Übung wird abgelehnt', () {
      final fehler = validateWorkoutStructure([
        uebung('a', blockId: 's', typ: TrainingsBlockTyp.supersatz),
      ]);
      expect(fehler.join(), contains('mindestens zwei Übungen'));
    });

    test('EMOM Arbeitszeit darf Intervall nicht überschreiten', () {
      final fehler = validateWorkoutStructure([
        uebung(
          'a',
          blockId: 'e',
          typ: TrainingsBlockTyp.emom,
          workSec: 70,
          intervalSec: 60,
          rounds: 4,
        ),
        uebung(
          'b',
          blockId: 'e',
          typ: TrainingsBlockTyp.emom,
          position: 1,
          workSec: 30,
          intervalSec: 60,
          rounds: 4,
        ),
      ]);
      expect(fehler.join(), contains('Arbeitszeit'));
    });

    test('AMRAP benötigt eine gemeinsame positive Dauer', () {
      final fehler = validateWorkoutStructure([
        uebung(
          'a',
          blockId: 'a',
          typ: TrainingsBlockTyp.amrap,
          durationMin: 10,
        ),
        uebung(
          'b',
          blockId: 'a',
          typ: TrainingsBlockTyp.amrap,
          position: 1,
          durationMin: 12,
        ),
      ]);
      expect(fehler.join(), contains('dieselbe Dauer'));
    });

    test('JSON-Rundreise erhält Block und Satztyp', () {
      final original = uebung(
        'a',
        blockId: 's',
        typ: TrainingsBlockTyp.zirkel,
        rounds: 4,
      ).copyWith(satzTyp: SatzTyp.drop);
      final kopie = WorkoutUebung.fromJson(original.toJson());
      expect(kopie.blockTyp, TrainingsBlockTyp.zirkel);
      expect(kopie.satzTyp, SatzTyp.drop);
      expect(kopie.rounds, 4);
    });

    test('Sortierung verändert Einzelreihenfolge nicht und ordnet Blöcke', () {
      final sortiert = sortWorkoutStructure([
        uebung('single-1'),
        uebung(
          'b',
          blockId: 's',
          typ: TrainingsBlockTyp.supersatz,
          position: 1,
        ),
        uebung('single-2'),
        uebung(
          'a',
          blockId: 's',
          typ: TrainingsBlockTyp.supersatz,
          position: 0,
        ),
      ]);
      expect(sortiert.map((e) => e.clientId).toList(), [
        'single-1',
        'a',
        'b',
        'single-2',
      ]);
    });
  });
}
