import 'dart:async';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/workout_structure.dart';
import '../../data/db.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../common.dart';

class StructuredTemplateEditorScreen extends ConsumerStatefulWidget {
  final int? templateId;

  const StructuredTemplateEditorScreen({super.key, this.templateId});

  @override
  ConsumerState<StructuredTemplateEditorScreen> createState() =>
      _StructuredTemplateEditorScreenState();
}

class _EditableExercise {
  int? id;
  int? exerciseId;
  final TextEditingController name;
  final TextEditingController muscleGroup;
  final TextEditingController sets;
  final TextEditingController repsMin;
  final TextEditingController repsMax;
  final TextEditingController weight;
  final TextEditingController rpe;
  final TextEditingController rest;
  final TextEditingController notes;
  final TextEditingController blockId;
  final TextEditingController blockPosition;
  final TextEditingController groupKey;
  final TextEditingController workSec;
  final TextEditingController intervalSec;
  final TextEditingController rounds;
  final TextEditingController durationMin;
  final TextEditingController coachText;
  TrainingsBlockTyp blockTyp;
  SatzTyp satzTyp;

  _EditableExercise({
    this.id,
    this.exerciseId,
    String nameText = '',
    String muscleGroupText = '',
    int targetSets = 3,
    int min = 8,
    int max = 12,
    double? weightKg,
    double? rpeValue,
    int restSec = 90,
    String notesText = '',
    String? blockClientId,
    this.blockTyp = TrainingsBlockTyp.einzeln,
    int position = 0,
    String groupKeyText = '',
    this.satzTyp = SatzTyp.normal,
    int? work,
    int? interval,
    int? roundCount,
    double? duration,
    String coach = '',
  }) : name = TextEditingController(text: nameText),
       muscleGroup = TextEditingController(text: muscleGroupText),
       sets = TextEditingController(text: targetSets.toString()),
       repsMin = TextEditingController(text: min.toString()),
       repsMax = TextEditingController(text: max.toString()),
       weight = TextEditingController(text: weightKg?.toString() ?? ''),
       rpe = TextEditingController(text: rpeValue?.toString() ?? ''),
       rest = TextEditingController(text: restSec.toString()),
       notes = TextEditingController(text: notesText),
       blockId = TextEditingController(text: blockClientId ?? ''),
       blockPosition = TextEditingController(text: position.toString()),
       groupKey = TextEditingController(text: groupKeyText),
       workSec = TextEditingController(text: work?.toString() ?? ''),
       intervalSec = TextEditingController(text: interval?.toString() ?? ''),
       rounds = TextEditingController(text: roundCount?.toString() ?? ''),
       durationMin = TextEditingController(text: duration?.toString() ?? ''),
       coachText = TextEditingController(text: coach);

  factory _EditableExercise.fromDb(TemplateExercise row) => _EditableExercise(
    id: row.id,
    exerciseId: row.exerciseId,
    nameText: row.name,
    muscleGroupText: row.muscleGroup ?? '',
    targetSets: row.targetSets,
    min: row.repsMin,
    max: row.repsMax,
    weightKg: row.weightKg,
    rpeValue: row.rpe,
    restSec: row.restSec,
    notesText: row.notes ?? '',
    blockClientId: row.blockClientId,
    blockTyp: TrainingsBlockTyp.fromStorage(row.blockTyp),
    position: row.blockPosition,
    groupKeyText: row.gruppeKey ?? '',
    satzTyp: SatzTyp.fromStorage(row.satzTyp),
    work: row.workSec,
    interval: row.intervalSec,
    roundCount: row.rounds,
    duration: row.durationMin,
    coach: row.coachText ?? '',
  );

  WorkoutUebung toWorkout(int index) => WorkoutUebung(
    clientId: id == null ? 'neu-$index' : 'te-$id',
    name: name.text.trim(),
    targetSets: int.tryParse(sets.text) ?? 0,
    repsMin: int.tryParse(repsMin.text) ?? 0,
    repsMax: int.tryParse(repsMax.text) ?? 0,
    weightKg: _double(weight.text),
    restSec: int.tryParse(rest.text) ?? -1,
    blockClientId: blockId.text.trim().isEmpty ? null : blockId.text.trim(),
    blockTyp: blockTyp,
    blockPosition: int.tryParse(blockPosition.text) ?? -1,
    gruppeKey: groupKey.text.trim().isEmpty ? null : groupKey.text.trim(),
    satzTyp: satzTyp,
    workSec: int.tryParse(workSec.text),
    intervalSec: int.tryParse(intervalSec.text),
    rounds: int.tryParse(rounds.text),
    durationMin: _double(durationMin.text),
    coachText: coachText.text.trim().isEmpty ? null : coachText.text.trim(),
  );

  void dispose() {
    for (final controller in [
      name,
      muscleGroup,
      sets,
      repsMin,
      repsMax,
      weight,
      rpe,
      rest,
      notes,
      blockId,
      blockPosition,
      groupKey,
      workSec,
      intervalSec,
      rounds,
      durationMin,
      coachText,
    ]) {
      controller.dispose();
    }
  }
}

double? _double(String text) {
  final normalized = text.trim().replaceAll(',', '.');
  return normalized.isEmpty ? null : double.tryParse(normalized);
}

class _BlockInfo {
  final TrainingsBlockTyp typ;
  final int nextPosition;
  const _BlockInfo(this.typ, this.nextPosition);
}

class _StructuredTemplateEditorScreenState
    extends ConsumerState<StructuredTemplateEditorScreen> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _minutes = TextEditingController(text: '45');
  final List<_EditableExercise> _exercises = [];
  WorkoutTemplate? _template;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = widget.templateId;
    if (id == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final db = ref.read(dbProvider);
    final template = await (db.select(
      db.workoutTemplates,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (template == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = AppLocalizations.of(context).trainingVorlageNichtGefunden;
        });
      }
      return;
    }
    final rows =
        await (db.select(db.templateExercises)
              ..where((row) => row.templateId.equals(id))
              ..orderBy([(row) => OrderingTerm.asc(row.sortIndex)]))
            .get();
    if (!mounted) return;
    setState(() {
      _template = template;
      _name.text = template.name;
      _description.text = template.description ?? '';
      _minutes.text = template.estimatedMinutes.toString();
      _exercises.addAll(rows.map(_EditableExercise.fromDb));
      _loading = false;
    });
  }

  Map<String, _BlockInfo> get _knownBlocks {
    final result = <String, _BlockInfo>{};
    for (final exercise in _exercises) {
      final id = exercise.blockId.text.trim();
      if (id.isEmpty || exercise.blockTyp == TrainingsBlockTyp.einzeln) {
        continue;
      }
      final current = result[id];
      final position = int.tryParse(exercise.blockPosition.text) ?? 0;
      final nextPosition = position + 1;
      result[id] = _BlockInfo(
        exercise.blockTyp,
        current == null || nextPosition > current.nextPosition
            ? nextPosition
            : current.nextPosition,
      );
    }
    return result;
  }

  Future<void> _addOrEdit({int? index}) async {
    final existing = index == null ? null : _exercises[index];
    final result = await showDialog<_EditableExercise>(
      context: context,
      builder: (_) =>
          _ExerciseEditorDialog(existing: existing, knownBlocks: _knownBlocks),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (index == null) {
        _exercises.add(result);
      } else {
        final old = _exercises[index];
        result.id = old.id;
        result.exerciseId = old.exerciseId;
        _exercises[index] = result;
        old.dispose();
      }
    });
  }

  void _move(int index, int direction) {
    final target = index + direction;
    if (target < 0 || target >= _exercises.length) return;
    setState(() {
      final temporary = _exercises[index];
      _exercises[index] = _exercises[target];
      _exercises[target] = temporary;
    });
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim();
    if (name.isEmpty || _exercises.isEmpty) {
      setState(() => _error = l10n.trainingVorlageNameFehlt);
      return;
    }
    for (final exercise in _exercises) {
      final sets = int.tryParse(exercise.sets.text) ?? 0;
      final min = int.tryParse(exercise.repsMin.text) ?? 0;
      final max = int.tryParse(exercise.repsMax.text) ?? 0;
      if (sets < 1 || sets > 20 || min < 1 || max < min || max > 100) {
        setState(
          () => _error = l10n.trainingVorlageSaetzePruefen(exercise.name.text),
        );
        return;
      }
    }
    final structure = [
      for (var i = 0; i < _exercises.length; i++) _exercises[i].toWorkout(i),
    ];
    final validationErrors = validateWorkoutStructure(structure);
    if (validationErrors.isNotEmpty) {
      setState(() => _error = validationErrors.take(4).join('\n'));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final db = ref.read(dbProvider);
    final now = clock.now();
    try {
      await db.transaction(() async {
        int id;
        if (_template == null) {
          id = await db
              .into(db.workoutTemplates)
              .insert(
                WorkoutTemplatesCompanion.insert(
                  clientId: 't-${now.microsecondsSinceEpoch}',
                  name: name,
                  description: Value(
                    _description.text.trim().isEmpty
                        ? null
                        : _description.text.trim(),
                  ),
                  estimatedMinutes: Value(int.tryParse(_minutes.text) ?? 45),
                  updatedAt: Value(now),
                ),
              );
        } else {
          id = _template!.id;
          await (db.update(
            db.workoutTemplates,
          )..where((row) => row.id.equals(id))).write(
            WorkoutTemplatesCompanion(
              name: Value(name),
              description: Value(
                _description.text.trim().isEmpty
                    ? null
                    : _description.text.trim(),
              ),
              estimatedMinutes: Value(int.tryParse(_minutes.text) ?? 45),
              updatedAt: Value(now),
              synced: const Value(false),
            ),
          );
          await (db.delete(
            db.templateExercises,
          )..where((row) => row.templateId.equals(id))).go();
        }
        for (var i = 0; i < _exercises.length; i++) {
          final exercise = _exercises[i];
          await db
              .into(db.templateExercises)
              .insert(
                TemplateExercisesCompanion.insert(
                  templateId: id,
                  exerciseId: Value(exercise.exerciseId),
                  name: exercise.name.text.trim(),
                  muscleGroup: Value(
                    exercise.muscleGroup.text.trim().isEmpty
                        ? null
                        : exercise.muscleGroup.text.trim(),
                  ),
                  sortIndex: i,
                  targetSets: Value(int.parse(exercise.sets.text)),
                  repsMin: Value(int.parse(exercise.repsMin.text)),
                  repsMax: Value(int.parse(exercise.repsMax.text)),
                  weightKg: Value(_double(exercise.weight.text)),
                  rpe: Value(_double(exercise.rpe.text)),
                  restSec: Value(int.tryParse(exercise.rest.text) ?? 90),
                  notes: Value(
                    exercise.notes.text.trim().isEmpty
                        ? null
                        : exercise.notes.text.trim(),
                  ),
                  blockClientId: Value(
                    exercise.blockId.text.trim().isEmpty
                        ? null
                        : exercise.blockId.text.trim(),
                  ),
                  blockTyp: Value(exercise.blockTyp.storageValue),
                  blockPosition: Value(
                    int.tryParse(exercise.blockPosition.text) ?? 0,
                  ),
                  gruppeKey: Value(
                    exercise.groupKey.text.trim().isEmpty
                        ? null
                        : exercise.groupKey.text.trim(),
                  ),
                  satzTyp: Value(exercise.satzTyp.name),
                  workSec: Value(int.tryParse(exercise.workSec.text)),
                  intervalSec: Value(int.tryParse(exercise.intervalSec.text)),
                  rounds: Value(int.tryParse(exercise.rounds.text)),
                  durationMin: Value(_double(exercise.durationMin.text)),
                  coachText: Value(
                    exercise.coachText.text.trim().isEmpty
                        ? null
                        : exercise.coachText.text.trim(),
                  ),
                ),
              );
        }
      });
      if (!mounted) return;
      unawaited(pushUngesichert(ref));
      Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() => _error = l10n.trainingVorlageSpeichernFehler);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _minutes.dispose();
    for (final exercise in _exercises) {
      exercise.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _template == null
              ? l10n.trainingNeueTrainingsvorlage
              : l10n.trainingVorlageBearbeiten,
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextField(
                    controller: _name,
                    decoration: InputDecoration(
                      labelText: l10n.ernaehrungNameDerVorlage,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _description,
                    decoration: InputDecoration(
                      labelText: l10n.trainingBeschreibungOptional,
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _minutes,
                    decoration: InputDecoration(
                      labelText: l10n.trainingGeschaetzteMinuten,
                    ),
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.trainingUebungenUndBloecke,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => _addOrEdit(),
                        icon: const Icon(Icons.add),
                        label: Text(l10n.trainingUebung),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.trainingBlockHinweisText),
                  const SizedBox(height: 12),
                  if (_exercises.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(l10n.trainingNochKeineUebungenVorhanden),
                      ),
                    ),
                  for (var i = 0; i < _exercises.length; i++)
                    Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _exercises[i].name.text,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                ),
                                IconButton(
                                  tooltip: l10n.trainingNachOben,
                                  onPressed: i == 0 ? null : () => _move(i, -1),
                                  icon: const Icon(Icons.arrow_upward),
                                ),
                                IconButton(
                                  tooltip: l10n.trainingNachUnten,
                                  onPressed: i == _exercises.length - 1
                                      ? null
                                      : () => _move(i, 1),
                                  icon: const Icon(Icons.arrow_downward),
                                ),
                                IconButton(
                                  tooltip: l10n.trainingBearbeiten,
                                  onPressed: () => _addOrEdit(index: i),
                                  icon: const Icon(Icons.edit_outlined),
                                ),
                                IconButton(
                                  tooltip: l10n.cardioLoeschen,
                                  onPressed: () => setState(() {
                                    _exercises.removeAt(i).dispose();
                                  }),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              ],
                            ),
                            Text(
                              l10n.trainingVorlageUebungInfo(
                                _exercises[i].sets.text,
                                _exercises[i].repsMin.text,
                                _exercises[i].repsMax.text,
                                _exercises[i].rest.text,
                                _exercises[i].satzTyp.label,
                              ),
                            ),
                            if (_exercises[i].blockTyp !=
                                TrainingsBlockTyp.einzeln)
                              Text(
                                l10n.trainingBlockZeile(
                                  _exercises[i].blockTyp.label,
                                  _exercises[i].blockPosition.text,
                                  _exercises[i].groupKey.text.isEmpty
                                      ? ''
                                      : ' · ${_exercises[i].groupKey.text}',
                                ),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(l10n.trainingVorlageSpeichern),
                  ),
                ],
              ),
      ),
    );
  }
}

class _ExerciseEditorDialog extends ConsumerStatefulWidget {
  final _EditableExercise? existing;
  final Map<String, _BlockInfo> knownBlocks;

  const _ExerciseEditorDialog({this.existing, required this.knownBlocks});

  @override
  ConsumerState<_ExerciseEditorDialog> createState() =>
      _ExerciseEditorDialogState();
}

class _ExerciseEditorDialogState extends ConsumerState<_ExerciseEditorDialog> {
  late final _EditableExercise _exercise;
  late final TextEditingController _name;
  late final TextEditingController _sets;
  late final TextEditingController _min;
  late final TextEditingController _max;
  late final TextEditingController _weight;
  late final TextEditingController _rpe;
  late final TextEditingController _rest;
  late final TextEditingController _notes;
  late TrainingsBlockTyp _blockTyp;
  late SatzTyp _satzTyp;
  int? _exerciseId;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _exercise = existing ?? _EditableExercise();
    _name = TextEditingController(text: existing?.name.text ?? '');
    _sets = TextEditingController(text: existing?.sets.text ?? '3');
    _min = TextEditingController(text: existing?.repsMin.text ?? '8');
    _max = TextEditingController(text: existing?.repsMax.text ?? '12');
    _weight = TextEditingController(text: existing?.weight.text ?? '');
    _rpe = TextEditingController(text: existing?.rpe.text ?? '');
    _rest = TextEditingController(text: existing?.rest.text ?? '90');
    _notes = TextEditingController(text: existing?.notes.text ?? '');
    _blockTyp = existing?.blockTyp ?? TrainingsBlockTyp.einzeln;
    _satzTyp = existing?.satzTyp ?? SatzTyp.normal;
    _exerciseId = existing?.exerciseId;
  }

  @override
  void dispose() {
    if (widget.existing == null) _exercise.dispose();
    _name.dispose();
    _sets.dispose();
    _min.dispose();
    _max.dispose();
    _weight.dispose();
    _rpe.dispose();
    _rest.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _selectExercise(Exercise? exercise) {
    if (exercise == null) return;
    setState(() {
      _exerciseId = exercise.id;
      _name.text = exercise.name;
      _exercise.muscleGroup.text = exercise.muscleGroup;
    });
  }

  void _selectBlockType(TrainingsBlockTyp? typ) {
    if (typ == null) return;
    setState(() {
      _blockTyp = typ;
      if (typ == TrainingsBlockTyp.einzeln) {
        _exercise.blockId.clear();
      } else if (_exercise.blockId.text.isEmpty) {
        _exercise.blockId.text = 'block-${clock.now().microsecondsSinceEpoch}';
        _exercise.blockPosition.text = '0';
      }
    });
  }

  void _useKnownBlock(String? id) {
    if (id == null) return;
    final info = widget.knownBlocks[id]!;
    setState(() {
      _exercise.blockId.text = id;
      _exercise.blockPosition.text = info.nextPosition.toString();
      _blockTyp = info.typ;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final exercises = ref.watch(uebungenProvider);
    return VrtxAlertDialog(
      title: Text(
        widget.existing == null
            ? l10n.trainingUebungHinzufuegen
            : l10n.trainingUebungBearbeiten,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            exercises.when(
              data: (list) => DropdownButtonFormField<Exercise>(
                initialValue: null,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: l10n.trainingAusBibliothekWaehlen,
                ),
                items: list
                    .map(
                      (exercise) => DropdownMenuItem(
                        value: exercise,
                        child: Text(
                          exercise.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _selectExercise,
              ),
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => Text(l10n.trainingBibliothekNichtVerfuegbar),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              decoration: InputDecoration(labelText: l10n.trainingUebungsname),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _sets,
                    decoration: InputDecoration(
                      labelText: l10n.trainingSaetzeRunden,
                    ),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _min,
                    decoration: InputDecoration(labelText: l10n.trainingWdhMin),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _max,
                    decoration: InputDecoration(labelText: l10n.trainingWdhMax),
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _weight,
                    decoration: InputDecoration(labelText: l10n.trainingGewichtKgLabel),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _rpe,
                    decoration: InputDecoration(
                      labelText: l10n.trainingRpeOptional,
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _rest,
                    decoration: InputDecoration(labelText: l10n.trainingPauseS),
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<SatzTyp>(
              initialValue: _satzTyp,
              decoration: InputDecoration(labelText: l10n.trainingSatztyp),
              items: SatzTyp.values
                  .map(
                    (typ) =>
                        DropdownMenuItem(value: typ, child: Text(typ.label)),
                  )
                  .toList(),
              onChanged: (typ) =>
                  setState(() => _satzTyp = typ ?? SatzTyp.normal),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<TrainingsBlockTyp>(
              initialValue: _blockTyp,
              decoration: InputDecoration(labelText: l10n.trainingTrainingsblock),
              items: TrainingsBlockTyp.values
                  .map(
                    (typ) =>
                        DropdownMenuItem(value: typ, child: Text(typ.label)),
                  )
                  .toList(),
              onChanged: _selectBlockType,
            ),
            if (widget.knownBlocks.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: null,
                decoration: InputDecoration(
                  labelText: l10n.trainingVorhandenenBlockUebernehmen,
                ),
                items: widget.knownBlocks.entries
                    .map(
                      (entry) => DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value.typ.label),
                      ),
                    )
                    .toList(),
                onChanged: _useKnownBlock,
              ),
            ],
            if (_blockTyp != TrainingsBlockTyp.einzeln) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _exercise.groupKey,
                decoration: InputDecoration(
                  labelText: l10n.trainingBlocknameLabel,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _exercise.blockPosition,
                decoration: InputDecoration(
                  labelText: l10n.trainingPositionImBlock,
                ),
                keyboardType: TextInputType.number,
              ),
            ],
            if (_blockTyp == TrainingsBlockTyp.emom) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _exercise.intervalSec,
                decoration: InputDecoration(
                  labelText: l10n.trainingIntervallSekunden,
                ),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: _exercise.workSec,
                decoration: InputDecoration(
                  labelText: l10n.trainingArbeitszeitSekunden,
                ),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: _exercise.rounds,
                decoration: InputDecoration(
                  labelText: l10n.trainingRundenOptionalBeiDauer,
                ),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: _exercise.durationMin,
                decoration: InputDecoration(
                  labelText: l10n.trainingDauerMinutenOptional,
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
            ],
            if (_blockTyp == TrainingsBlockTyp.amrap) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _exercise.durationMin,
                decoration: InputDecoration(
                  labelText: l10n.trainingAmrapDauerMinuten,
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _exercise.coachText,
              decoration: InputDecoration(
                labelText: l10n.trainingCoachHinweisLabel,
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              decoration: InputDecoration(labelText: l10n.trainingNotizen),
              maxLines: 2,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.trainingAbbrechen),
        ),
        FilledButton(
          onPressed: () {
            if (_name.text.trim().isEmpty) return;
            final result = _EditableExercise(
              id: widget.existing?.id,
              exerciseId: _exerciseId,
              nameText: _name.text.trim(),
              muscleGroupText: _exercise.muscleGroup.text.trim(),
              targetSets: int.tryParse(_sets.text) ?? 3,
              min: int.tryParse(_min.text) ?? 8,
              max: int.tryParse(_max.text) ?? 12,
              weightKg: _double(_weight.text),
              rpeValue: _double(_rpe.text),
              restSec: int.tryParse(_rest.text) ?? 90,
              notesText: _notes.text.trim(),
              blockClientId: _blockTyp == TrainingsBlockTyp.einzeln
                  ? null
                  : _exercise.blockId.text.trim(),
              blockTyp: _blockTyp,
              position: int.tryParse(_exercise.blockPosition.text) ?? 0,
              groupKeyText: _exercise.groupKey.text.trim(),
              satzTyp: _satzTyp,
              work: int.tryParse(_exercise.workSec.text),
              interval: int.tryParse(_exercise.intervalSec.text),
              roundCount: int.tryParse(_exercise.rounds.text),
              duration: _double(_exercise.durationMin.text),
              coach: _exercise.coachText.text.trim(),
            );
            Navigator.pop(context, result);
          },
          child: Text(l10n.trainingUebernehmen),
        ),
      ],
    );
  }
}
