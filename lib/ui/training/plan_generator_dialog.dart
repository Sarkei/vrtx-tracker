import 'dart:async';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/training_engine.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';
import '../common.dart';

/// Der historische Klassenname bleibt fuer bestehende Importe erhalten.
/// Geoeffnet wird die Konfiguration jetzt als Vollbildseite mit zwei Schritten.
class PlanGeneratorDialog extends ConsumerStatefulWidget {
  const PlanGeneratorDialog({super.key});

  @override
  ConsumerState<PlanGeneratorDialog> createState() =>
      _PlanGeneratorDialogState();
}

class _PlanGeneratorDialogState extends ConsumerState<PlanGeneratorDialog> {
  static const _wochentage = [
    'Montag',
    'Dienstag',
    'Mittwoch',
    'Donnerstag',
    'Freitag',
    'Samstag',
    'Sonntag',
  ];

  PlanZiel _ziel = PlanZiel.muskelaufbau;
  Erfahrung _erfahrung = Erfahrung.einsteiger;
  int _tage = 3;
  int _minuten = 45;
  final Set<String> _equipment = {'Langhantel', 'Kurzhantel', 'Kabel', 'Gerät'};
  List<GeneriertesWorkout> _vorschau = [];
  String? _fehler;
  bool _sichern = false;
  int _schritt = 0;

  void _generate() {
    try {
      final workouts = TrainingsGenerator().erzeugen(
        GeneratorKonfiguration(
          ziel: _ziel,
          erfahrung: _erfahrung,
          tageProWoche: _tage,
          minutenProEinheit: _minuten,
          equipment: _equipment,
        ),
      );
      setState(() {
        _vorschau = workouts;
        _fehler = null;
        _schritt = 1;
      });
    } on ArgumentError catch (e) {
      setState(() => _fehler = e.message);
    }
  }

  Future<void> _save() async {
    if (_vorschau.isEmpty || _sichern) return;
    setState(() {
      _sichern = true;
      _fehler = null;
    });
    final db = ref.read(dbProvider);
    final jetzt = clock.now();
    late final int planId;
    final planName =
        'Adaptiver Plan ${jetzt.toIso8601String().substring(0, 10)}';
    try {
      await db.transaction(() async {
        planId = await db
            .into(db.workoutPlans)
            .insert(
              WorkoutPlansCompanion.insert(
                clientId: Value('p-${jetzt.microsecondsSinceEpoch}'),
                name: planName,
                notizen: const Value(
                  'Regelbasiert generiert. Nach jeder Einheit wird das Feedback für die nächste Empfehlung gespeichert.',
                ),
                ziel: Value(_ziel.name),
                adaptive: const Value(true),
                updatedAt: Value(jetzt),
              ),
            );
        final wochentage = generatorWochentage(_vorschau.length);
        for (var index = 0; index < _vorschau.length; index++) {
          final workout = _vorschau[index];
          final templateId = await db
              .into(db.workoutTemplates)
              .insert(
                WorkoutTemplatesCompanion.insert(
                  clientId: 't-${jetzt.microsecondsSinceEpoch}-$index',
                  name: workout.name,
                  description: Value(workout.fokus),
                  focus: Value(workout.fokus),
                  estimatedMinutes: Value(workout.geschaetzteMinuten),
                  updatedAt: Value(jetzt),
                ),
              );
          final dayId = await db
              .into(db.planDays)
              .insert(
                PlanDaysCompanion.insert(
                  planId: planId,
                  weekday: wochentage[index],
                  sortIndex: Value(index),
                  label: Value(workout.name),
                ),
              );
          for (var i = 0; i < workout.uebungen.length; i++) {
            final uebung = workout.uebungen[i];
            await db
                .into(db.templateExercises)
                .insert(
                  TemplateExercisesCompanion.insert(
                    templateId: templateId,
                    name: uebung.name,
                    muscleGroup: Value(uebung.muskelgruppe),
                    sortIndex: i,
                    targetSets: Value(uebung.saetze),
                    repsMin: Value(uebung.repetitionenMin),
                    repsMax: Value(uebung.repetitionenMax),
                    rpe: const Value(8),
                    restSec: Value(uebung.pauseSekunden),
                  ),
                );
            await db
                .into(db.planExercises)
                .insert(
                  PlanExercisesCompanion.insert(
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
                  ),
                );
          }
        }
      });
      if (!mounted) return;
      unawaited(pushUngesichert(ref));
      Navigator.pop(context, (planId, planName));
    } catch (_) {
      if (mounted) {
        setState(() {
          _sichern = false;
          _fehler = 'Plan und Vorlagen konnten nicht gespeichert werden. Bitte versuche es erneut.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('plan_generator_page'),
      appBar: AppBar(
        title: const Text('Trainingsplan erzeugen'),
        leading: IconButton(
          tooltip: 'Zurück',
          onPressed: _sichern
              ? null
              : () => _schritt == 1
                    ? setState(() => _schritt = 0)
                    : Navigator.maybePop(context),
          icon: Icon(_schritt == 1 ? Icons.arrow_back : Icons.close),
        ),
      ),
      body: SafeArea(
        child: VrtxPage(
          maxBreite: 800,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            VrtxFortschritt(
              schritt: _schritt + 1,
              gesamt: 2,
              name: _schritt == 0 ? 'Konfiguration' : 'Vorschau und Speichern',
            ),
            const SizedBox(height: 20),
            if (_schritt == 0)
              ..._konfiguration(context)
            else
              ..._vorschauWidgets(context),
          ],
        ),
      ),
    );
  }

  List<Widget> _konfiguration(BuildContext context) {
    return [
      const VrtxSeitenKopf(
        titel: 'Deine Woche konfigurieren',
        beschreibung: 'Die Vorschau erscheint erst nach einem eigenen Schritt. Trainingstage werden mit Ruhetagen verteilt.',
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<PlanZiel>(
                initialValue: _ziel,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Hauptziel'),
                items: const [
                  DropdownMenuItem(
                    value: PlanZiel.allgemein,
                    child: Text('Allgemeine Fitness'),
                  ),
                  DropdownMenuItem(
                    value: PlanZiel.muskelaufbau,
                    child: Text('Muskelaufbau'),
                  ),
                  DropdownMenuItem(value: PlanZiel.kraft, child: Text('Kraft')),
                  DropdownMenuItem(
                    value: PlanZiel.ausdauer,
                    child: Text('Kraftausdauer'),
                  ),
                ],
                onChanged: (v) => setState(() => _ziel = v ?? _ziel),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<Erfahrung>(
                initialValue: _erfahrung,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Erfahrung'),
                items: const [
                  DropdownMenuItem(
                    value: Erfahrung.einsteiger,
                    child: Text('Einsteiger'),
                  ),
                  DropdownMenuItem(
                    value: Erfahrung.fortgeschritten,
                    child: Text('Fortgeschritten'),
                  ),
                  DropdownMenuItem(
                    value: Erfahrung.erfahren,
                    child: Text('Erfahren'),
                  ),
                ],
                onChanged: (v) => setState(() => _erfahrung = v ?? _erfahrung),
              ),
              const SizedBox(height: 20),
              Text('Trainingstage: $_tage'),
              Slider(
                value: _tage.toDouble(),
                min: 2,
                max: 6,
                divisions: 4,
                label: _tage.toString(),
                onChanged: (v) => setState(() => _tage = v.round()),
              ),
              Text(
                _wochentageText(_tage),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Text('Zeit pro Einheit: $_minuten Minuten'),
              Slider(
                value: _minuten.toDouble(),
                min: 20,
                max: 120,
                divisions: 20,
                label: _minuten.toString(),
                onChanged: (v) => setState(() => _minuten = v.round()),
              ),
              const SizedBox(height: 12),
              Text(
                'Verfügbare Equipment',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ['Langhantel', 'Kurzhantel', 'Kabel', 'Gerät'].map((
                  name,
                ) {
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
              const SizedBox(height: 12),
              const Text(
                'Eigengewicht ist immer verfügbar. Du prüfst die Vorschau vor dem Speichern.',
              ),
            ],
          ),
        ),
      ),
      if (_fehler != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: VrtxStatusBand(art: VrtxStatusArt.fehler, text: _fehler!),
        ),
      const SizedBox(height: 20),
      FilledButton.icon(
        onPressed: _generate,
        icon: const Icon(Icons.visibility_outlined),
        label: const Text('Vorschau erzeugen'),
      ),
    ];
  }

  List<Widget> _vorschauWidgets(BuildContext context) {
    final wochentage = generatorWochentage(_vorschau.length);
    return [
      const VrtxSeitenKopf(
        titel: 'Vorschau prüfen',
        beschreibung: 'Jede Karte zeigt einen Trainingstag. Ruhetage bleiben frei. Erst Speichern legt Plan und Vorlagen an.',
      ),
      for (var index = 0; index < _vorschau.length; index++) ...[
        Card(
          key: Key('generator_tag_$index'),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _wochentage[wochentage[index] - 1],
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: Theme.of(context).colorScheme.primary),
                ),
                const SizedBox(height: 4),
                Text(
                  _vorschau[index].name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  '${_vorschau[index].fokus}  |  ca. ${_vorschau[index].geschaetzteMinuten} min',
                ),
                const SizedBox(height: 12),
                for (final uebung in _vorschau[index].uebungen)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      '${uebung.name}: ${uebung.saetze} × ${uebung.repetitionenMin}–${uebung.repetitionenMax}',
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (_fehler != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: VrtxStatusBand(art: VrtxStatusArt.fehler, text: _fehler!),
        ),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          OutlinedButton.icon(
            onPressed: _sichern ? null : () => setState(() => _schritt = 0),
            icon: const Icon(Icons.tune),
            label: const Text('Konfiguration ändern'),
          ),
          FilledButton.icon(
            onPressed: _sichern ? null : _save,
            icon: _sichern
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(_sichern ? 'Speichert …' : 'Plan speichern und öffnen'),
          ),
        ],
      ),
    ];
  }

  static String _wochentageText(int tage) {
    final wochentage = generatorWochentage(tage);
    const namen = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
    return 'Training: ${wochentage.map((tag) => namen[tag - 1]).join(', ')}. Alle anderen Tage sind Ruhetage.';
  }
}
