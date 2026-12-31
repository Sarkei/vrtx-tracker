import '../core/workout_structure.dart';
import 'db.dart';

/// Stabile ID innerhalb einer gespeicherten Session. Sie zeigt auf die
/// TemplateExercise-Zeile, ohne deren Datenbank-ID im Kernmodell zu verlangen.
String templateExerciseClientId(int id) => 'te-$id';

WorkoutUebung workoutUebungFromTemplate(TemplateExercise row) => WorkoutUebung(
  clientId: templateExerciseClientId(row.id),
  name: row.name,
  targetSets: row.targetSets,
  repsMin: row.repsMin,
  repsMax: row.repsMax,
  weightKg: row.weightKg,
  restSec: row.restSec,
  blockClientId: row.blockClientId,
  blockTyp: TrainingsBlockTyp.fromStorage(row.blockTyp),
  blockPosition: row.blockPosition,
  gruppeKey: row.gruppeKey,
  satzTyp: SatzTyp.fromStorage(row.satzTyp),
  workSec: row.workSec,
  intervalSec: row.intervalSec,
  rounds: row.rounds,
  durationMin: row.durationMin,
  coachText: row.coachText,
);

List<WorkoutUebung> workoutStructureFromTemplates(
  List<TemplateExercise> rows,
) => List.unmodifiable(rows.map(workoutUebungFromTemplate));

int? templateExerciseIdFromClientId(String clientId) {
  final match = RegExp(r'^te-([1-9][0-9]*)$').firstMatch(clientId);
  return match == null ? null : int.tryParse(match.group(1)!);
}
