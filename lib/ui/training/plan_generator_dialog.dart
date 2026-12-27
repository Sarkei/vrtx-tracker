import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:clock/clock.dart';
import '../../core/training_engine.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';

class PlanGeneratorDialog extends ConsumerStatefulWidget {
  const PlanGeneratorDialog({super.key});
  @override
  ConsumerState<PlanGeneratorDialog> createState() =>
      _PlanGeneratorDialogState();
}

class _PlanGeneratorDialogState extends ConsumerState<PlanGeneratorDialog> {
  PlanZiel _ziel = PlanZiel.muskelaufbau;
  Erfahrung _erfahrung = Erfahrung.einsteiger;
  int _tage = 3;
  int _minuten = 45;
  final Set<String> _equipment = {'Langhantel', 'Kurzhantel', 'Kabel', 'Gerät'};
  List<GeneriertesWorkout> _vorschau = [];
  String? _fehler;
  bool _sichern = false;

  void _generate() {
    try {
      final workouts = TrainingsGenerator().erzeugen(GeneratorKonfiguration(
        ziel: _ziel,
        erfahrung: _erfahrung,
        tageProWoche: _tage,
        minutenProEinheit: _minuten,
        equipment: _equipment,
      ));
      setState(() {
        _vorschau = workouts;
        _fehler = null;
      });
    } on ArgumentError catch (e) {
      setState(() => _fehler = e.message);
    }
  }

  Future<void> _save() async {
    if (_vorschau.isEmpty) return;
    setState(() => _sichern = true);
    final db = ref.read(dbProvider);
    final jetzt = clock.now();
    try {
      await db.transaction(() async {
        final planId =
            await db.into(db.workoutPlans).insert(WorkoutPlansCompanion.insert(
                  clientId: Value('p-${jetzt.microsecondsSinceEpoch}'),
                  name:
                      'Adaptiver Plan ${jetzt.toIso8601String().substring(0, 10)}',
                  notizen: const Value(
                      'Regelbasiert generiert. Nach jeder Einheit wird das Feedback für die nächste Empfehlung gespeichert.'),
                  ziel: Value(_ziel.name),
                  adaptive: const Value(true),
                  updatedAt: Value(jetzt),
                ));
        for (var index = 0; index < _vorschau.length; index++) {
          final workout = _vorschau[index];
          final templateId = await db
              .into(db.workoutTemplates)
              .insert(WorkoutTemplatesCompanion.insert(
                clientId: 't-${jetzt.microsecondsSinceEpoch}-$index',
                name: workout.name,
                description: Value(workout.fokus),
                focus: Value(workout.fokus),
                estimatedMinutes: Value(workout.geschaetzteMinuten),
                updatedAt: Value(jetzt),
              ));
          final dayId =
              await db.into(db.planDays).insert(PlanDaysCompanion.insert(
                    planId: planId,
                    weekday: index + 1,
                    sortIndex: Value(index),
                    label: Value(workout.name),
                  ));
          for (var i = 0; i < workout.uebungen.length; i++) {
            final uebung = workout.uebungen[i];
            await db
                .into(db.templateExercises)
                .insert(TemplateExercisesCompanion.insert(
                  templateId: templateId,
                  name: uebung.name,
                  muscleGroup: Value(uebung.muskelgruppe),
                  sortIndex: i,
                  targetSets: Value(uebung.saetze),
                  repsMin: Value(uebung.repetitionenMin),
                  repsMax: Value(uebung.repetitionenMax),
                  rpe: const Value(8),
                  restSec: Value(uebung.pauseSekunden),
                ));
            await db
                .into(db.planExercises)
                .insert(PlanExercisesCompanion.insert(
                  dayId: dayId,
                  name: uebung.name,
                  sortIndex: i,
                  sets: Value(uebung.saetze),
                  reps: Value(uebung.repetitionenMin),
                  repsMin: Value(uebung.repetitionenMin),
                  repsMax: Value(uebung.repetitionenMax),
                  rpe: const Value(8),
                  restSec: Value(uebung.pauseSekunden),
                  alternativeGruppe: Value(uebung.muskelgruppe),
                ));
          }
        }
      });
      if (!mounted) return;
      unawaited(pushUngesichert(ref));
      Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _sichern = false;
          _fehler = 'Plan und Vorlagen konnten nicht gespeichert werden.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Adaptiven Trainingsplan erzeugen'),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<PlanZiel>(
                initialValue: _ziel,
                decoration: const InputDecoration(labelText: 'Hauptziel'),
                items: const [
                  DropdownMenuItem(
                      value: PlanZiel.allgemein,
                      child: Text('Allgemeine Fitness')),
                  DropdownMenuItem(
                      value: PlanZiel.muskelaufbau,
                      child: Text('Muskelaufbau')),
                  DropdownMenuItem(value: PlanZiel.kraft, child: Text('Kraft')),
                  DropdownMenuItem(
                      value: PlanZiel.ausdauer, child: Text('Kraftausdauer')),
                ],
                onChanged: (v) => setState(() => _ziel = v ?? _ziel),
              ),
              DropdownButtonFormField<Erfahrung>(
                initialValue: _erfahrung,
                decoration: const InputDecoration(labelText: 'Erfahrung'),
                items: const [
                  DropdownMenuItem(
                      value: Erfahrung.einsteiger, child: Text('Einsteiger')),
                  DropdownMenuItem(
                      value: Erfahrung.fortgeschritten,
                      child: Text('Fortgeschritten')),
                  DropdownMenuItem(
                      value: Erfahrung.erfahren, child: Text('Erfahren')),
                ],
                onChanged: (v) => setState(() => _erfahrung = v ?? _erfahrung),
              ),
              const SizedBox(height: 16),
              Text('Trainingstage: $_tage'),
              Slider(
                  value: _tage.toDouble(),
                  min: 2,
                  max: 6,
                  divisions: 4,
                  label: _tage.toString(),
                  onChanged: (v) => setState(() => _tage = v.round())),
              Text('Zeit pro Einheit: $_minuten Minuten'),
              Slider(
                  value: _minuten.toDouble(),
                  min: 20,
                  max: 120,
                  divisions: 20,
                  label: _minuten.toString(),
                  onChanged: (v) => setState(() => _minuten = v.round())),
              const SizedBox(height: 8),
              Text('Verfügbare Equipment',
                  style: Theme.of(context).textTheme.titleMedium),
              Wrap(
                spacing: 8,
                children:
                    ['Langhantel', 'Kurzhantel', 'Kabel', 'Gerät'].map((name) {
                  return FilterChip(
                    label: Text(name),
                    selected: _equipment.contains(name),
                    onSelected: (selected) => setState(() {
                      if (selected) {
                        _equipment.add(name);
                      } else {
                        _equipment.remove(name);
                      }
                    }),
                  );
                }).toList(),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                    'Eigengewicht ist immer verfügbar. Die Vorschau kann vor dem Speichern geprüft werden.'),
              ),
              if (_fehler != null)
                Text(_fehler!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              if (_vorschau.isNotEmpty)
                for (final workout in _vorschau)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(
                          color: Theme.of(context).colorScheme.outlineVariant),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(workout.name,
                            style: Theme.of(context).textTheme.titleMedium),
                        Text(
                            '${workout.fokus}  ·  ca. ${workout.geschaetzteMinuten} min'),
                        const SizedBox(height: 8),
                        for (final u in workout.uebungen)
                          Text(
                              '${u.name}: ${u.saetze} × ${u.repetitionenMin}–${u.repetitionenMax}'),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen')),
        TextButton(
            onPressed: _generate, child: const Text('Vorschau erzeugen')),
        FilledButton(
          onPressed: _vorschau.isEmpty || _sichern ? null : _save,
          child: Text(_sichern ? 'Speichert …' : 'Plan und Vorlagen speichern'),
        ),
      ],
    );
  }
}
