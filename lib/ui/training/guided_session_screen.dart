import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/training_engine.dart';
import '../../core/workout_player.dart';
import '../../core/workout_session_structure.dart';
import '../../core/workout_structure.dart';
import '../../data/db.dart';
import '../../data/workout_mapping.dart';
import '../../services/sprachausgabe.dart';
import '../../state/app_state.dart';
import '../../state/sprachausgabe_provider.dart';
import '../common.dart';
import '../../l10n/app_localizations.dart';
import 'scheiben_dialog.dart';
import 'session_screen.dart';

/// Geführter Player für Trainingsvorlagen inklusive Resume, Satzerfassung und
/// deutscher Sprachausgabe. Freie Workouts und Wochenpläne nutzen weiterhin
/// den klassischen SessionScreen.
class GuidedSessionScreen extends ConsumerStatefulWidget {
  final int? templateId;
  final int? sessionId;

  const GuidedSessionScreen({super.key, this.templateId, this.sessionId})
    : assert(templateId != null || sessionId != null);

  @override
  ConsumerState<GuidedSessionScreen> createState() =>
      _GuidedSessionScreenState();
}

class _GuidedSessionScreenState extends ConsumerState<GuidedSessionScreen>
    with WidgetsBindingObserver {
  late final Sprachausgabe _speech;
  AppDb? _db;
  WorkoutSession? _session;
  List<WorkoutUebung> _exercises = const [];
  WorkoutPlayer? _player;
  Map<String, dynamic> _drafts = {};
  final _reps = TextEditingController();
  final _weight = TextEditingController();
  final _rpe = TextEditingController();
  Timer? _ticker;
  Timer? _draftTimer;
  Future<void> _writeQueue = Future<void>.value();
  bool _loading = true;
  bool _busy = false;
  bool _timerRunning = true;
  bool _ttsEnabled = true;
  int _tickCount = 0;
  String? _error;
  String? _ttsError;

  @override
  void initState() {
    super.initState();
    _speech = ref.read(sprachausgabeProvider);
    WidgetsBinding.instance.addObserver(this);
    _load();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_timerRunning && !_loading && !_busy) unawaited(_tick());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_persistState());
    }
  }

  Future<void> _load() async {
    final db = ref.read(dbProvider);
    _db = db;
    try {
      if (widget.sessionId != null) {
        final session = await (db.select(
          db.workoutSessions,
        )..where((row) => row.id.equals(widget.sessionId!))).getSingleOrNull();
        if (session == null) {
          throw StateError('Die Trainingseinheit wurde nicht gefunden.');
        }
        final encoded = session.strukturJson;
        if (encoded == null) {
          throw StateError('Diese Einheit besitzt keine geführte Struktur.');
        }
        final state = GuidedWorkoutState.decode(encoded);
        _session = session;
        _exercises = state.uebungen;
        _drafts = Map<String, dynamic>.from(state.drafts);
        _player = WorkoutPlayer(_exercises)
          ..restoreJson(Map<String, dynamic>.from(state.player));
      } else {
        final templateId = widget.templateId!;
        final template = await (db.select(
          db.workoutTemplates,
        )..where((row) => row.id.equals(templateId))).getSingleOrNull();
        if (template == null) {
          throw StateError('Die Trainingsvorlage wurde nicht gefunden.');
        }
        final rows =
            await (db.select(db.templateExercises)
                  ..where((row) => row.templateId.equals(templateId))
                  ..orderBy([(row) => OrderingTerm.asc(row.sortIndex)]))
                .get();
        _exercises = workoutStructureFromTemplates(rows);
        final errors = validateWorkoutStructure(_exercises);
        if (errors.isNotEmpty) {
          throw StateError(errors.join(' '));
        }
        _player = WorkoutPlayer(_exercises);
        final now = clock.now();
        final state = GuidedWorkoutState(
          uebungen: _exercises,
          player: _player!.toJson(),
        );
        final id = await db
            .into(db.workoutSessions)
            .insert(
              WorkoutSessionsCompanion.insert(
                clientId: 's-${now.microsecondsSinceEpoch}',
                name: template.name,
                templateId: Value(templateId),
                startedAt: now,
                updatedAt: Value(now),
                strukturJson: Value(state.encode()),
              ),
            );
        _session = await (db.select(
          db.workoutSessions,
        )..where((row) => row.id.equals(id))).getSingle();
      }
      _loadDraft();
    } catch (error) {
      _error = error is StateError
          ? error.message
          : 'Die geführte Einheit konnte nicht geladen werden.';
    }
    if (!mounted) return;
    setState(() => _loading = false);
    if (_session?.endedAt == null && _player?.currentStep != null) {
      unawaited(_announceCurrent());
    }
  }

  WorkoutUebung? _exerciseFor(WorkoutStep step) {
    for (final exercise in _exercises) {
      if (exercise.clientId == step.exerciseClientId) return exercise;
    }
    return null;
  }

  void _loadDraft() {
    final player = _player;
    final step = player?.currentStep;
    if (player == null || step == null) {
      _reps.clear();
      _weight.clear();
      _rpe.clear();
      return;
    }
    final exercise = _exerciseFor(step);
    final draft = _drafts[player.index.toString()];
    String draftValue(String key) {
      if (draft is Map) return draft[key]?.toString() ?? '';
      return '';
    }

    final reps = draftValue('reps');
    final weight = draftValue('weight');
    final rpe = draftValue('rpe');
    _reps.text = reps.isEmpty ? (exercise?.repsMin.toString() ?? '') : reps;
    _weight.text = weight.isEmpty ? (step.weightKg?.toString() ?? '') : weight;
    _rpe.text = rpe;
  }

  void _draftChanged() {
    final player = _player;
    if (player?.currentStep == null) return;
    _drafts[player!.index.toString()] = {
      'reps': _reps.text,
      'weight': _weight.text,
      'rpe': _rpe.text,
    };
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 500), () {
      unawaited(_persistState());
    });
  }

  Future<void> _enqueueWrite(Future<void> Function() action) {
    final result = _writeQueue.then((_) => action());
    _writeQueue = result.catchError((Object _) {
      if (mounted) {
        setState(
          () => _error = 'Der letzte Stand konnte nicht gespeichert werden.',
        );
      }
    });
    return result;
  }

  Future<void> _persistState() {
    final db = _db;
    final session = _session;
    final player = _player;
    if (db == null || session == null || player == null) {
      return Future<void>.value();
    }
    if (session.endedAt != null) return Future<void>.value();
    final state = GuidedWorkoutState(
      uebungen: _exercises,
      player: player.toJson(),
      drafts: _drafts,
    ).encode();
    return _enqueueWrite(() async {
      await (db.update(
        db.workoutSessions,
      )..where((row) => row.id.equals(session.id))).write(
        WorkoutSessionsCompanion(
          strukturJson: Value(state),
          updatedAt: Value(clock.now()),
          synced: const Value(false),
        ),
      );
    }).catchError((Object _) {
      // Der Queue-Fehler ist bereits sichtbar. Dieser Future wird auch aus
      // unawaited-Lebenszyklusaufrufen genutzt und darf deshalb nicht erneut
      // ungefangenen Fehler werfen.
    });
  }

  int? _int(String text) => int.tryParse(text.trim());
  double? _double(String text) {
    final normalized = text.trim().replaceAll(',', '.');
    return normalized.isEmpty ? null : double.tryParse(normalized);
  }

  Future<void> _recordStep(
    WorkoutStep step, {
    required bool done,
    bool skipped = false,
  }) async {
    final db = _db;
    final session = _session;
    if (db == null || session == null) return;
    final exercise = _exerciseFor(step);
    final now = clock.now();
    final reps = _int(_reps.text);
    final weight = _double(_weight.text);
    final rpe = _double(_rpe.text);
    if (weight != null && (weight < 0 || weight > 1000)) {
      throw const FormatException('Das Gewicht ist nicht plausibel.');
    }
    if (rpe != null && (rpe < 0 || rpe > 10)) {
      throw const FormatException('RPE muss zwischen 0 und 10 liegen.');
    }
    await _enqueueWrite(() async {
      await db
          .into(db.sessionSets)
          .insert(
            SessionSetsCompanion.insert(
              sessionId: session.id,
              clientId: Value(
                'ss-${session.clientId}-${now.microsecondsSinceEpoch}',
              ),
              templateExerciseId: Value(
                templateExerciseIdFromClientId(step.exerciseClientId),
              ),
              exercise: step.exerciseName,
              setNr: step.setNr,
              reps: Value(done && !skipped ? reps : null),
              weightKg: Value(done && !skipped ? weight : null),
              rpe: Value(done && !skipped ? rpe : null),
              durationS: Value(done && !skipped ? step.workSec : null),
              restSec: Value(step.restSec),
              notes: Value(skipped ? 'Übersprungen' : step.coachText),
              done: Value(done && !skipped),
              updatedAt: Value(now),
              blockClientId: Value(step.blockClientId),
              blockTyp: Value(step.blockTyp.storageValue),
              runde: Value(
                step.isAmrap ? _player?.amrapRound ?? step.round : step.round,
              ),
              gruppeKey: Value(exercise?.gruppeKey),
              satzTyp: Value(step.satzTyp.name),
              completedAt: Value(done && !skipped ? now : null),
            ),
          );
    });
  }

  Future<void> _tick() async {
    final player = _player;
    final session = _session;
    if (player == null || session?.endedAt != null || player.isDone) return;
    _busy = true;
    final oldStep = player.currentStep;
    final oldIndex = player.index;
    final oldPhase = player.phase;
    final oldCompleted = player.completed;
    final previousPlayer = player.toJson();
    try {
      player.tick(const Duration(seconds: 1));
      _tickCount++;
      if (player.completed > oldCompleted && oldStep != null) {
        try {
          await _recordStep(oldStep, done: true);
        } catch (_) {
          player.restoreJson(previousPlayer);
          _loadDraft();
          rethrow;
        }
      }
      if (player.index != oldIndex || player.phase != oldPhase) {
        _loadDraft();
      }
      if (_tickCount % 5 == 0) await _persistState();
      if (mounted) setState(() {});
      if (player.index != oldIndex ||
          player.phase != oldPhase ||
          player.isDone) {
        unawaited(_announceCurrent());
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Der automatische Schritt konnte nicht gespeichert werden.',
        );
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _completeCurrent() async {
    final player = _player;
    final step = player?.currentStep;
    if (player == null || step == null || _busy) return;
    final reps = _int(_reps.text);
    if ((reps == null || reps <= 0) && step.workSec == null) {
      setState(
        () => _error = 'Trage Wiederholungen ein oder nutze ein Zeitintervall.',
      );
      return;
    }
    _busy = true;
    setState(() => _error = null);
    final oldIndex = player.index;
    final oldPhase = player.phase;
    try {
      await _recordStep(step, done: true);
      player.completeCurrent();
      if (player.index != oldIndex || player.phase != oldPhase) _loadDraft();
      await _persistState();
      if (mounted) setState(() {});
      unawaited(_announceCurrent());
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error is FormatException
              ? error.message
              : 'Der Satz konnte nicht gespeichert werden.';
        });
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _skipCurrent() async {
    final player = _player;
    final step = player?.currentStep;
    if (player == null || step == null || _busy) return;
    _busy = true;
    final oldIndex = player.index;
    final oldPhase = player.phase;
    try {
      await _recordStep(step, done: false, skipped: true);
      player.skipCurrent();
      if (player.index != oldIndex || player.phase != oldPhase) _loadDraft();
      await _persistState();
      if (mounted) setState(() {});
      unawaited(_announceCurrent());
    } finally {
      _busy = false;
    }
  }

  Future<void> _skipPause() async {
    final player = _player;
    if (player == null || player.phase != WorkoutPlayerPhase.pause || _busy) {
      return;
    }
    _busy = true;
    final oldIndex = player.index;
    try {
      player.tick(Duration(seconds: player.remainingSec));
      _loadDraft();
      await _persistState();
      if (mounted) setState(() {});
      if (player.index != oldIndex) unawaited(_announceCurrent());
    } finally {
      _busy = false;
    }
  }

  Future<void> _announceCurrent() async {
    if (!_ttsEnabled || !mounted) return;
    final player = _player;
    if (player == null) return;
    final service = _speech;
    if (!service.initialisiert) await service.initialisieren();
    final step = player.currentStep;
    String text;
    if (player.isDone || step == null) {
      text = 'Training abgeschlossen. Bitte schließe die Einheit ab.';
    } else if (player.phase == WorkoutPlayerPhase.pause) {
      final next = player.nextStep;
      text =
          'Pause. Noch ${player.remainingSec} Sekunden. '
          '${next == null ? 'Danach ist das Training abgeschlossen.' : 'Danach: ${next.ansageText}'}';
    } else {
      final next = player.nextStep;
      text =
          'Jetzt: ${step.ansageText}. '
          '${next == null ? 'Das ist der letzte Schritt.' : 'Danach: ${next.ansageText}'}';
    }
    final success = await service.ansagen(text);
    if (!mounted || !_ttsEnabled) return;
    setState(() => _ttsError = success ? null : service.letzterFehler);
  }

  Future<void> _repeatTts() async {
    final success = await _speech.wiederholen();
    if (!mounted || !_ttsEnabled) return;
    setState(() => _ttsError = success ? null : _speech.letzterFehler);
  }

  Future<void> _toggleTts() async {
    final service = _speech;
    setState(() {
      _ttsEnabled = !_ttsEnabled;
      _ttsError = null;
    });
    if (!_ttsEnabled) {
      await service.stoppen();
    } else {
      unawaited(_announceCurrent());
    }
  }

  Future<void> _finish() async {
    final player = _player;
    final session = _session;
    final db = _db;
    if (player == null || session == null || db == null || _busy) return;
    if (!player.isDone) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => VrtxAlertDialog(
          title: Text(
            AppLocalizations.of(context).trainingEinheitVorzeitigTitel,
          ),
          content: Text(
            AppLocalizations.of(context).trainingEinheitVorzeitigText,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(
                AppLocalizations.of(context).trainingWeiterTrainieren,
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                AppLocalizations.of(context).trainingVorzeitigAbschliessen,
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    _draftTimer?.cancel();
    await _persistState();
    await _writeQueue;
    final sets =
        await (db.select(db.sessionSets)..where(
              (row) => row.sessionId.equals(session.id) & row.done.equals(true),
            ))
            .get();
    final valid = sets.any(
      (set) => (set.reps ?? 0) > 0 || (set.durationS ?? 0) > 0,
    );
    if (!mounted) return;
    if (!valid) {
      setState(
        () => _error =
            'Erfasse mindestens einen Satz mit Wiederholungen oder Dauer.',
      );
      return;
    }
    final feedback = await showDialog<TrainingsFeedback>(
      context: context,
      builder: (_) => const _GuidedFeedbackDialog(),
    );
    if (feedback == null || !mounted) return;
    final now = clock.now();
    final recommendation = adaptiveEmpfehlung(feedback);
    final feedbackJson = jsonEncode({
      'schlafStunden': feedback.schlafStunden,
      'readiness': feedback.readiness,
      'muskelkater': feedback.muskelkater,
      'schmerzen': feedback.schmerzen,
      'empfehlung': recommendation.titel,
    });
    await (db.update(
      db.workoutSessions,
    )..where((row) => row.id.equals(session.id))).write(
      WorkoutSessionsCompanion(
        endedAt: Value(now),
        updatedAt: Value(now),
        feedbackJson: Value(feedbackJson),
        synced: const Value(false),
      ),
    );
    unawaited(pushUngesichert(ref));
    await _speech.stoppen();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => VrtxAlertDialog(
        title: Text(recommendation.titel),
        content: Text(recommendation.begruendung),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.of(context).trainingVerstanden),
          ),
        ],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _discard() async {
    final session = _session;
    final db = _db;
    if (session == null || db == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => VrtxAlertDialog(
        title: Text(AppLocalizations.of(context).trainingEinheitVerwerfenTitel),
        content: Text(
          AppLocalizations.of(context).trainingEinheitVerwerfenTextGefuehrt,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.of(context).trainingAbbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(AppLocalizations.of(context).trainingVerwerfen),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final now = clock.now();
    await (db.update(
      db.workoutSessions,
    )..where((row) => row.id.equals(session.id))).write(
      WorkoutSessionsCompanion(
        endedAt: Value(now),
        deletedAt: Value(now),
        updatedAt: Value(now),
        synced: const Value(false),
      ),
    );
    await db.tombstone('session', session.clientId);
    unawaited(pushUngesichert(ref));
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _draftTimer?.cancel();
    unawaited(_persistState());
    unawaited(_speech.stoppen());
    _reps.dispose();
    _weight.dispose();
    _rpe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final session = _session;
    final player = _player;
    if (session == null || player == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.trainingGefuehrtesTraining)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error ?? l10n.trainingEinheitNichtVerfuegbar),
                const SizedBox(height: 16),
                if (widget.sessionId != null)
                  FilledButton(
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) =>
                            SessionScreen(sessionId: widget.sessionId),
                      ),
                    ),
                    child: Text(l10n.trainingKlassischenPlayerOeffnen),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    final step = player.currentStep;
    final next = player.nextStep;
    final duration = (session.endedAt ?? clock.now()).difference(
      session.startedAt,
    );
    final exercise = step == null ? null : _exerciseFor(step);
    return Scaffold(
      appBar: AppBar(
        title: Text(session.name),
        actions: [
          IconButton(
            key: const Key('guided-tts-repeat'),
            tooltip: l10n.trainingLetzteAnsageWiederholen,
            onPressed: _ttsEnabled ? _repeatTts : null,
            icon: const Icon(Icons.replay_outlined),
          ),
          IconButton(
            key: const Key('guided-tts'),
            tooltip: _ttsEnabled
                ? l10n.trainingSprachausgabeAus
                : l10n.trainingSprachausgabeEin,
            onPressed: _toggleTts,
            icon: Icon(_ttsEnabled ? Icons.volume_up : Icons.volume_off),
          ),
          IconButton(
            tooltip: l10n.trainingEinheitVerwerfenTooltip,
            onPressed: session.endedAt == null ? _discard : null,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: SizedBox.expand(
              child: Column(
                children: [
                  Card(
                    margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${session.endedAt == null ? l10n.trainingAktiv : l10n.trainingAbgeschlossenStatus} · ${_durationText(duration)}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                              ),
                              Text(
                                l10n.trainingSchritteAnzahl(player.completed),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          LinearProgressIndicator(value: player.progress),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  player.phase == WorkoutPlayerPhase.pause
                                      ? l10n.trainingPauseRest(
                                          player.remainingSec,
                                        )
                                      : step?.isAmrap == true
                                      ? l10n.trainingAmrapRest(
                                          player.remainingSec,
                                          player.amrapRound,
                                        )
                                      : step?.blockTyp == TrainingsBlockTyp.emom
                                      ? l10n.trainingIntervallRest(
                                          player.remainingSec,
                                        )
                                      : l10n.trainingSatzSelbstBestaetigen,
                                ),
                              ),
                              if (session.endedAt == null && !player.isDone)
                                TextButton(
                                  onPressed: () => setState(
                                    () => _timerRunning = !_timerRunning,
                                  ),
                                  child: Text(
                                    _timerRunning
                                        ? l10n.trainingTimerPausieren
                                        : l10n.trainingTimerFortsetzen,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: [
                        if (_error != null)
                          VrtxStatusBand(
                            art: VrtxStatusArt.fehler,
                            text: _error!,
                          ),
                        if (_ttsError != null)
                          VrtxStatusBand(
                            art: VrtxStatusArt.info,
                            text: _ttsError!,
                          ),
                        if (player.isDone || step == null)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(l10n.trainingAlleSchritteBearbeitet),
                            ),
                          )
                        else if (player.phase == WorkoutPlayerPhase.pause)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.trainingPause,
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium,
                                  ),
                                  Text(
                                    l10n.trainingSekundenWert(
                                      player.remainingSec,
                                    ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .displaySmall,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    next == null
                                        ? l10n.trainingDanachAbgeschlossen
                                        : l10n.trainingDanachNaechster(
                                            next.ansageText,
                                          ),
                                  ),
                                  const SizedBox(height: 12),
                                  FilledButton.tonal(
                                    onPressed: _skipPause,
                                    child: Text(
                                      l10n.trainingPauseUeberspringen,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    step.blockTyp == TrainingsBlockTyp.einzeln
                                        ? step.satzTyp.label
                                        : '${step.blockTyp.label} · ${step.satzTyp.label}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    step.exerciseName,
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    step.isAmrap
                                        ? l10n.trainingRundeReps(
                                            player.amrapRound,
                                            step.repsLabel,
                                          )
                                        : l10n.trainingTitelRundeReps(
                                            step.titel,
                                            step.round,
                                            step.repsLabel,
                                          ),
                                  ),
                                  if (step.weightKg != null)
                                    Text(
                                      l10n.trainingGewichtKg(
                                        _number(step.weightKg!),
                                      ),
                                    ),
                                  if (step.workSec != null)
                                    Text(
                                      l10n.trainingArbeitszeit(step.workSec!),
                                    ),
                                  if ((exercise?.coachText ?? '').isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(exercise!.coachText!),
                                    ),
                                  const SizedBox(height: 16),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          key: const Key('guided-reps'),
                                          controller: _reps,
                                          decoration: InputDecoration(
                                            labelText: l10n.trainingWdh,
                                          ),
                                          keyboardType: TextInputType.number,
                                          onChanged: (_) => _draftChanged(),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: TextField(
                                          key: const Key('guided-weight'),
                                          controller: _weight,
                                          decoration: const InputDecoration(
                                            labelText: 'kg',
                                          ),
                                          keyboardType:
                                              const TextInputType.numberWithOptions(
                                                decimal: true,
                                              ),
                                          onChanged: (_) => _draftChanged(),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: TextField(
                                          key: const Key('guided-rpe'),
                                          controller: _rpe,
                                          decoration: const InputDecoration(
                                            labelText: 'RPE',
                                          ),
                                          keyboardType:
                                              const TextInputType.numberWithOptions(
                                                decimal: true,
                                              ),
                                          onChanged: (_) => _draftChanged(),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton.icon(
                                      key: const Key('guided-scheiben'),
                                      onPressed: () => scheibenRechnerAnzeigen(
                                        context,
                                        zielKg:
                                            _double(_weight.text) ??
                                            step.weightKg,
                                      ),
                                      icon: const Icon(
                                        Icons.calculate_outlined,
                                        size: 18,
                                      ),
                                      label: Text(l10n.trainingScheiben),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  FilledButton.icon(
                                    key: const Key('guided-complete'),
                                    onPressed: _busy ? null : _completeCurrent,
                                    icon: const Icon(Icons.check),
                                    label: Text(
                                      step.isAmrap
                                          ? l10n.trainingRundeErledigt
                                          : step.blockTyp ==
                                                TrainingsBlockTyp.emom
                                          ? l10n.trainingIntervallErledigt
                                          : l10n.trainingSatzErledigt,
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: _busy ? null : _skipCurrent,
                                    child: Text(
                                      l10n.trainingSchrittUeberspringen,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (next != null &&
                            player.phase != WorkoutPlayerPhase.pause)
                          Card(
                            child: ListTile(
                              leading: const Icon(Icons.upcoming_outlined),
                              title: Text(l10n.trainingDanach),
                              subtitle: Text(next.ansageText),
                            ),
                          ),
                        OutlinedButton.icon(
                          onPressed: _announceCurrent,
                          icon: const Icon(Icons.record_voice_over_outlined),
                          label: Text(l10n.trainingAnsageWiederholen),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.trainingAnsageHinweis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: session.endedAt == null ? _finish : null,
                        icon: const Icon(Icons.flag_outlined),
                        label: Text(
                          player.isDone
                              ? l10n.trainingEinheitAbschliessen
                              : l10n.trainingVorzeitigAbschliessen,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _number(double value) {
    final text = value.toStringAsFixed(2);
    return text.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }

  String _durationText(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }
}

class _GuidedFeedbackDialog extends StatefulWidget {
  const _GuidedFeedbackDialog();

  @override
  State<_GuidedFeedbackDialog> createState() => _GuidedFeedbackDialogState();
}

class _GuidedFeedbackDialogState extends State<_GuidedFeedbackDialog> {
  final _sleep = TextEditingController(text: '7');
  final _readiness = TextEditingController();
  double _soreness = 2;
  double _pain = 0;

  @override
  void dispose() {
    _sleep.dispose();
    _readiness.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return VrtxAlertDialog(
      title: Text(l10n.trainingWieWarEinheit),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _sleep,
              decoration: InputDecoration(
                labelText: l10n.trainingSchlafStunden,
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            TextField(
              controller: _readiness,
              decoration: InputDecoration(
                labelText: l10n.trainingReadinessOptionalKurz,
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            Text(l10n.trainingMuskelkaterWert(_soreness.round())),
            Slider(
              value: _soreness,
              min: 0,
              max: 10,
              divisions: 10,
              onChanged: (value) => setState(() => _soreness = value),
            ),
            Text(l10n.trainingSchmerzenWert(_pain.round())),
            Slider(
              value: _pain,
              min: 0,
              max: 10,
              divisions: 10,
              onChanged: (value) => setState(() => _pain = value),
            ),
            Text(l10n.trainingEmpfehlungHinweis),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.trainingAbbrechen),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            TrainingsFeedback(
              schlafStunden: double.tryParse(_sleep.text.replaceAll(',', '.')),
              readiness: int.tryParse(_readiness.text),
              muskelkater: _soreness.round(),
              schmerzen: _pain.round(),
            ),
          ),
          child: Text(l10n.trainingAuswerten),
        ),
      ],
    );
  }
}
