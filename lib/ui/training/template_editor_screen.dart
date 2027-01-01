import 'dart:async';

import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../common.dart';

import 'package:clock/clock.dart';

import '../../data/db.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';

class TemplateEditorScreen extends ConsumerStatefulWidget {
  final int? templateId;
  const TemplateEditorScreen({super.key, this.templateId});
  @override
  ConsumerState<TemplateEditorScreen> createState() =>
      _TemplateEditorScreenState();
}

class _TemplateExerciseEditable {
  int? id;
  int? exerciseId;
  String name;
  String muscleGroup;
  final TextEditingController sets;
  final TextEditingController repsMin;
  final TextEditingController repsMax;
  final TextEditingController weight;
  final TextEditingController rpe;
  final TextEditingController rest;
  final TextEditingController notes;

  _TemplateExerciseEditable({
    this.id,
    this.exerciseId,
    required this.name,
    this.muscleGroup = '',
    int targetSets = 3,
    int min = 8,
    int max = 12,
    double? weightKg,
    double? rpeValue,
    int restSec = 90,
    String notesText = '',
  }) : sets = TextEditingController(text: targetSets.toString()),
       repsMin = TextEditingController(text: min.toString()),
       repsMax = TextEditingController(text: max.toString()),
       weight = TextEditingController(text: weightKg?.toString() ?? ''),
       rpe = TextEditingController(text: rpeValue?.toString() ?? ''),
       rest = TextEditingController(text: restSec.toString()),
       notes = TextEditingController(text: notesText);

  factory _TemplateExerciseEditable.ausDb(TemplateExercise u) =>
      _TemplateExerciseEditable(
        id: u.id,
        exerciseId: u.exerciseId,
        name: u.name,
        muscleGroup: u.muscleGroup ?? '',
        targetSets: u.targetSets,
        min: u.repsMin,
        max: u.repsMax,
        weightKg: u.weightKg,
        rpeValue: u.rpe,
        restSec: u.restSec,
        notesText: u.notes ?? '',
      );

  void dispose() {
    sets.dispose();
    repsMin.dispose();
    repsMax.dispose();
    weight.dispose();
    rpe.dispose();
    rest.dispose();
    notes.dispose();
  }
}

class _TemplateEditorScreenState extends ConsumerState<TemplateEditorScreen> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _minutes = TextEditingController(text: '45');
  final List<_TemplateExerciseEditable> _uebungen = [];
  WorkoutTemplate? _vorlage;
  bool _laden = true;
  bool _sichern = false;
  String? _fehler;

  @override
  void initState() {
    super.initState();
    _ladenVorlage();
  }

  Future<void> _ladenVorlage() async {
    final id = widget.templateId;
    if (id == null) {
      if (mounted) setState(() => _laden = false);
      return;
    }
    final db = ref.read(dbProvider);
    final vorlage = await (db.select(
      db.workoutTemplates,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (vorlage == null) {
      if (mounted) {
        setState(() {
          _laden = false;
          _fehler = AppLocalizations.of(context).trainingVorlageNichtGefunden;
        });
      }
      return;
    }
    final rows =
        await (db.select(db.templateExercises)
              ..where((t) => t.templateId.equals(id))
              ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
            .get();
    if (!mounted) return;
    setState(() {
      _vorlage = vorlage;
      _name.text = vorlage.name;
      _description.text = vorlage.description ?? '';
      _minutes.text = vorlage.estimatedMinutes.toString();
      _uebungen.addAll(rows.map(_TemplateExerciseEditable.ausDb));
      _laden = false;
    });
  }

  Future<void> _addOrEdit({int? index}) async {
    final vorhandene = index == null ? null : _uebungen[index];
    final ergebnis = await showDialog<_TemplateExerciseEditable>(
      context: context,
      builder: (_) => _TemplateExerciseDialog(vorhanden: vorhandene),
    );
    if (ergebnis == null || !mounted) return;
    setState(() {
      if (index == null) {
        _uebungen.add(ergebnis);
      } else {
        final alt = _uebungen[index];
        ergebnis.id = alt.id;
        _uebungen[index] = ergebnis;
        alt.dispose();
      }
    });
  }

  void _move(int index, int richtung) {
    final ziel = index + richtung;
    if (ziel < 0 || ziel >= _uebungen.length) return;
    setState(() {
      final tmp = _uebungen[index];
      _uebungen[index] = _uebungen[ziel];
      _uebungen[ziel] = tmp;
    });
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim();
    if (name.isEmpty || _uebungen.isEmpty) {
      setState(() => _fehler = l10n.trainingVorlageNameFehlt);
      return;
    }
    for (final u in _uebungen) {
      final sets = int.tryParse(u.sets.text) ?? 0;
      final min = int.tryParse(u.repsMin.text) ?? 0;
      final max = int.tryParse(u.repsMax.text) ?? 0;
      if (sets < 1 || sets > 20 || min < 1 || max < min || max > 100) {
        setState(
          () => _fehler = l10n.trainingVorlageSaetzePruefen(u.name),
        );
        return;
      }
    }
    setState(() {
      _sichern = true;
      _fehler = null;
    });
    final db = ref.read(dbProvider);
    final jetzt = clock.now();
    try {
      await db.transaction(() async {
        int id;
        if (_vorlage == null) {
          id = await db
              .into(db.workoutTemplates)
              .insert(
                WorkoutTemplatesCompanion.insert(
                  clientId: 't-${jetzt.microsecondsSinceEpoch}',
                  name: name,
                  description: Value(
                    _description.text.trim().isEmpty
                        ? null
                        : _description.text.trim(),
                  ),
                  estimatedMinutes: Value(int.tryParse(_minutes.text) ?? 45),
                  updatedAt: Value(jetzt),
                ),
              );
        } else {
          id = _vorlage!.id;
          await (db.update(
            db.workoutTemplates,
          )..where((t) => t.id.equals(id))).write(
            WorkoutTemplatesCompanion(
              name: Value(name),
              description: Value(
                _description.text.trim().isEmpty
                    ? null
                    : _description.text.trim(),
              ),
              estimatedMinutes: Value(int.tryParse(_minutes.text) ?? 45),
              updatedAt: Value(jetzt),
              synced: const Value(false),
            ),
          );
          await (db.delete(
            db.templateExercises,
          )..where((t) => t.templateId.equals(id))).go();
        }
        for (var i = 0; i < _uebungen.length; i++) {
          final u = _uebungen[i];
          await db
              .into(db.templateExercises)
              .insert(
                TemplateExercisesCompanion.insert(
                  templateId: id,
                  exerciseId: Value(u.exerciseId),
                  name: u.name,
                  muscleGroup: Value(u.muscleGroup),
                  sortIndex: i,
                  targetSets: Value(int.parse(u.sets.text)),
                  repsMin: Value(int.parse(u.repsMin.text)),
                  repsMax: Value(int.parse(u.repsMax.text)),
                  weightKg: Value(
                    double.tryParse(u.weight.text.replaceAll(',', '.')),
                  ),
                  rpe: Value(double.tryParse(u.rpe.text.replaceAll(',', '.'))),
                  restSec: Value(int.tryParse(u.rest.text) ?? 90),
                  notes: Value(
                    u.notes.text.trim().isEmpty ? null : u.notes.text.trim(),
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
        setState(() => _fehler = l10n.trainingVorlageSpeichernFehler);
      }
    } finally {
      if (mounted) setState(() => _sichern = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _minutes.dispose();
    for (final u in _uebungen) {
      u.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _vorlage == null
              ? l10n.trainingNeueTrainingsvorlage
              : l10n.trainingVorlageBearbeiten,
        ),
      ),
      body: SafeArea(
        child: _laden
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
                          l10n.trainingUebungen,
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
                  const SizedBox(height: 12),
                  if (_uebungen.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          l10n.trainingNochKeineUebungenErsteHinzufuegen,
                        ),
                      ),
                    ),
                  for (var i = 0; i < _uebungen.length; i++)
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
                                    _uebungen[i].name,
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
                                  onPressed: i == _uebungen.length - 1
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
                                    final alt = _uebungen.removeAt(i);
                                    alt.dispose();
                                  }),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              ],
                            ),
                            Text(
                              l10n.trainingVorlageUebungInfoKurz(
                                _uebungen[i].sets.text,
                                _uebungen[i].repsMin.text,
                                _uebungen[i].repsMax.text,
                                _uebungen[i].rest.text,
                              ),
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_fehler != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _fehler!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _sichern ? null : _save,
                    icon: _sichern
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

class _TemplateExerciseDialog extends ConsumerStatefulWidget {
  final _TemplateExerciseEditable? vorhanden;
  const _TemplateExerciseDialog({this.vorhanden});
  @override
  ConsumerState<_TemplateExerciseDialog> createState() =>
      _TemplateExerciseDialogState();
}

class _TemplateExerciseDialogState
    extends ConsumerState<_TemplateExerciseDialog> {
  late final TextEditingController _name;
  late final TextEditingController _sets;
  late final TextEditingController _min;
  late final TextEditingController _max;
  late final TextEditingController _weight;
  late final TextEditingController _rpe;
  late final TextEditingController _rest;
  late final TextEditingController _notes;
  late int? _exerciseId;
  late String _muscle;

  @override
  void initState() {
    super.initState();
    final v = widget.vorhanden;
    _name = TextEditingController(text: v?.name ?? '');
    _sets = TextEditingController(text: v?.sets.text ?? '3');
    _min = TextEditingController(text: v?.repsMin.text ?? '8');
    _max = TextEditingController(text: v?.repsMax.text ?? '12');
    _weight = TextEditingController(text: v?.weight.text ?? '');
    _rpe = TextEditingController(text: v?.rpe.text ?? '');
    _rest = TextEditingController(text: v?.rest.text ?? '90');
    _notes = TextEditingController(text: v?.notes.text ?? '');
    _exerciseId = v?.exerciseId;
    _muscle = v?.muscleGroup ?? '';
  }

  @override
  void dispose() {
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

  void _select(Exercise? exercise) {
    if (exercise == null) return;
    setState(() {
      _exerciseId = exercise.id;
      _name.text = exercise.name;
      _muscle = exercise.muscleGroup;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final uebungen = ref.watch(uebungenProvider);
    return VrtxAlertDialog(
      title: Text(
        widget.vorhanden == null
            ? l10n.trainingUebungHinzufuegen
            : l10n.trainingUebungBearbeiten,
      ),
      content: LayoutBuilder(
        builder: (context, constraints) {
          final schmal = constraints.maxWidth < 420;
          Widget gruppe(List<Widget> felder) {
            if (!schmal) {
              return Row(
                children: [
                  for (var i = 0; i < felder.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(child: felder[i]),
                  ],
                ],
              );
            }
            final halb = (constraints.maxWidth - 8) / 2;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < felder.length; i++)
                  SizedBox(
                    width: felder.length.isOdd && i == felder.length - 1
                        ? constraints.maxWidth
                        : halb,
                    child: felder[i],
                  ),
              ],
            );
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              uebungen.when(
                data: (liste) => DropdownButtonFormField<Exercise>(
                  initialValue: null,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: l10n.trainingAusBibliothekWaehlen,
                  ),
                  items: liste
                      .map(
                        (e) => DropdownMenuItem(
                          value: e,
                          child: Text(
                            e.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: _select,
                ),
                loading: () => const LinearProgressIndicator(),
                error: (e, s) => Text(l10n.trainingBibliothekNichtVerfuegbar),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _name,
                decoration: InputDecoration(labelText: l10n.trainingUebungsname),
              ),
              const SizedBox(height: 12),
              gruppe([
                TextField(
                  controller: _sets,
                  decoration: InputDecoration(labelText: l10n.trainingSaetze),
                  keyboardType: TextInputType.number,
                ),
                TextField(
                  controller: _min,
                  decoration: InputDecoration(labelText: l10n.trainingWdhMin),
                  keyboardType: TextInputType.number,
                ),
                TextField(
                  controller: _max,
                  decoration: InputDecoration(labelText: l10n.trainingWdhMax),
                  keyboardType: TextInputType.number,
                ),
              ]),
              const SizedBox(height: 12),
              gruppe([
                TextField(
                  controller: _weight,
                  decoration: InputDecoration(
                    labelText: l10n.gesundheitGewichtLabel,
                    hintText: l10n.trainingKgOptionalText,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
                TextField(
                  controller: _rpe,
                  decoration: InputDecoration(
                    labelText: l10n.trainingRpe,
                    hintText: l10n.trainingOptional,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
                TextField(
                  controller: _rest,
                  decoration: InputDecoration(labelText: l10n.trainingPauseS),
                  keyboardType: TextInputType.number,
                ),
              ]),
              const SizedBox(height: 12),
              TextField(
                controller: _notes,
                decoration: InputDecoration(labelText: l10n.trainingHinweise),
                maxLines: 2,
              ),
            ],
          );
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.trainingAbbrechen),
        ),
        FilledButton(
          onPressed: () {
            if (_name.text.trim().isEmpty) return;
            Navigator.pop(
              context,
              _TemplateExerciseEditable(
                id: widget.vorhanden?.id,
                exerciseId: _exerciseId,
                name: _name.text.trim(),
                muscleGroup: _muscle,
                targetSets: int.tryParse(_sets.text) ?? 3,
                min: int.tryParse(_min.text) ?? 8,
                max: int.tryParse(_max.text) ?? 12,
                weightKg: double.tryParse(_weight.text.replaceAll(',', '.')),
                rpeValue: double.tryParse(_rpe.text.replaceAll(',', '.')),
                restSec: int.tryParse(_rest.text) ?? 90,
                notesText: _notes.text.trim(),
              ),
            );
          },
          child: Text(l10n.trainingUebernehmen),
        ),
      ],
    );
  }
}
