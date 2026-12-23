import 'dart:async';

import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/util.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';

/// Satz-Player: führt Übung für Übung durch den Plan, zeichnet jeden Satz
/// auf, pausiert mit sichtbarem Countdown und haptischem Dreifachimpuls am
/// Pausenende (mit Auto-Weiter). Wischen wechselt zwischen Übungen.
class SessionScreen extends ConsumerStatefulWidget {
  final int planId;
  final PlanDay tag;

  const SessionScreen({super.key, required this.planId, required this.tag});

  @override
  ConsumerState<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends ConsumerState<SessionScreen> {
  int? _sessionId;
  DateTime _gestartet = DateTime.now();
  final _seitenController = PageController();
  Timer? _pauseTimer;
  int _pauseRest = 0;
  String _pauseNachricht = '';
  bool _beendet = false;

  @override
  void initState() {
    super.initState();
    _gestartet = DateTime.now();
    _start();
  }

  Future<void> _start() async {
    final db = ref.read(dbProvider);
    final name = '${widget.tag.label ?? 'Training'} · ${wochentage[_tagIndex]}';
    _sessionId = await db.into(db.workoutSessions).insert(
          WorkoutSessionsCompanion.insert(
            clientId:
                's-${DateTime.now().millisecondsSinceEpoch}-${_gestartet.microsecondsSinceEpoch % 100000}',
            name: name,
            planId: Value(widget.planId),
            planTag: Value(widget.tag.label ?? wochentage[_tagIndex]),
            startedAt: _gestartet,
          ),
        );
    setState(() {});
  }

  int get _tagIndex => widget.tag.weekday - 1;

  @override
  void dispose() {
    _pauseTimer?.cancel();
    _seitenController.dispose();
    if (!_beendet) {
      /* Abbruch ohne Beenden-Button: Einheit trotzdem sauber abschließen. */
      final db = ref.read(dbProvider);
      final id = _sessionId;
      if (id != null) {
        (db.update(db.workoutSessions)..where((t) => t.id.equals(id)))
            .write(WorkoutSessionsCompanion(endedAt: Value(DateTime.now())))
            .then((_) => pushUngesichert(ref));
      }
    }
    super.dispose();
  }

  Future<void> _impuls() async {
    HapticFeedback.heavyImpact();
    await Future<void>.delayed(const Duration(milliseconds: 220));
    HapticFeedback.mediumImpact();
    await Future<void>.delayed(const Duration(milliseconds: 220));
    HapticFeedback.lightImpact();
  }

  void _pauseStarten(int sekunden, String nachricht) {
    _pauseTimer?.cancel();
    setState(() {
      _pauseRest = sekunden;
      _pauseNachricht = nachricht;
    });
    const tick = Duration(seconds: 1);
    _pauseTimer = Timer.periodic(tick, (t) {
      setState(() => _pauseRest -= 1);
      if (_pauseRest == 3) {
        _impuls();
      }
      if (_pauseRest <= 0) {
        t.cancel();
        HapticFeedback.vibrate();
      }
    });
  }

  Future<void> _satzAbschliessen(PlanExercise uebung, int satzNr,
      TextEditingController wdhs, TextEditingController gewicht) async {
    final db = ref.read(dbProvider);
    final id = _sessionId;
    if (id == null) return;
    await db.into(db.sessionSets).insert(SessionSetsCompanion.insert(
      sessionId: id,
      exercise: uebung.name,
      setNr: satzNr,
      reps: Value(int.tryParse(wdhs.text)),
      weightKg: Value(double.tryParse(gewicht.text.replaceFirst(',', '.'))),
      done: const Value(true),
    ));
    _pauseStarten(uebung.restSec, '${uebung.name}: Satz $satzNr erledigt');
  }

  Future<void> _beenden() async {
    _beendet = true;
    _pauseTimer?.cancel();
    final db = ref.read(dbProvider);
    final id = _sessionId;
    if (id != null) {
      await (db.update(db.workoutSessions)..where((t) => t.id.equals(id)))
          .write(WorkoutSessionsCompanion(endedAt: Value(DateTime.now())));
      await pushUngesichert(ref);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final uebungen = ref.watch(_uebungenProvider(widget.tag.id));
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.tag.label ?? 'Training'),
        actions: [
          IconButton(
            tooltip: 'Einheit beenden',
            icon: const Icon(Icons.check_circle_outline),
            onPressed: _beenden,
          ),
        ],
      ),
      body: uebungen.when(
        data: (liste) {
          if (liste.isEmpty) {
            return const Center(child: Text('Für diesen Tag sind keine Übungen hinterlegt.'));
          }
          return Column(
            children: [
              if (_pauseRest > 0)
                Material(
                  color: VrtxFarben.akzent,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.timer, color: Colors.white),
                        const SizedBox(width: 8),
                        Text('$_pauseRest s Pause · $_pauseNachricht',
                            style: const TextStyle(color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: PageView.builder(
                  controller: _seitenController,
                  itemCount: liste.length,
                  itemBuilder: (context, index) {
                    final uebung = liste[index];
                    return _UebungsSeite(
                      uebung: uebung,
                      nummer: index + 1,
                      gesamt: liste.length,
                      onSatz: (satzNr, wdhs, gewicht) =>
                          _satzAbschliessen(uebung, satzNr, wdhs, gewicht),
                    );
                  },
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Fehler: $e')),
      ),
    );
  }
}

class _UebungsSeite extends StatefulWidget {
  final PlanExercise uebung;
  final int nummer;
  final int gesamt;
  final void Function(int satzNr, TextEditingController wdhs, TextEditingController gewicht) onSatz;

  const _UebungsSeite({
    required this.uebung,
    required this.nummer,
    required this.gesamt,
    required this.onSatz,
  });

  @override
  State<_UebungsSeite> createState() => _UebungsSeiteState();
}

class _UebungsSeiteState extends State<_UebungsSeite> {
  final _wdhs = <TextEditingController>[];
  final _gewicht = <TextEditingController>[];
  int _erledigt = 0;

  @override
  void dispose() {
    for (final c in _wdhs) {
      c.dispose();
    }
    for (final c in _gewicht) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    while (_wdhs.length < widget.uebung.sets) {
      _wdhs.add(TextEditingController(text: '${widget.uebung.reps}'));
      _gewicht.add(TextEditingController(
          text: widget.uebung.weightKg?.toStringAsFixed(1) ?? ''));
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Übung ${widget.nummer} von ${widget.gesamt}',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 4),
        Text(
          widget.uebung.name,
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text('Ziel: ${widget.uebung.sets} Sätze · ${widget.uebung.reps} Wdh. · ${widget.uebung.restSec}s Pause',
            style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 16),
        for (var satz = 0; satz < widget.uebung.sets; satz++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: satz < _erledigt ? VrtxFarben.akzent : null,
                      child: Text('${satz + 1}',
                          style: TextStyle(
                              color: satz < _erledigt ? Colors.white : null)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _wdhs[satz],
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Wdh.'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _gewicht[satz],
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'kg'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: satz < _erledigt
                          ? null
                          : () {
                              widget.onSatz(satz + 1, _wdhs[satz], _gewicht[satz]);
                              setState(() => _erledigt = satz + 1);
                            },
                      icon: const Icon(Icons.check),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        if (widget.nummer < widget.gesamt)
          Text('Nach rechts wischen für die nächste Übung.',
              style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 64),
      ],
    );
  }
}

final _uebungenProvider =
    StreamProvider.family.autoDispose<List<PlanExercise>, int>((ref, dayId) {
  final db = ref.watch(dbProvider);
  return (db.select(db.planExercises)
        ..where((t) => t.dayId.equals(dayId))
        ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
      .watch();
});
