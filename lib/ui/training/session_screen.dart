import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../common.dart';
import '../../l10n/app_localizations.dart';

import 'package:clock/clock.dart';

import '../../core/training_engine.dart';
import '../../core/util.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';
import 'scheiben_dialog.dart';

/// Persistenter Satz-Player für freie Workouts, Vorlagen, Pläne und Resume.
class SessionScreen extends ConsumerStatefulWidget {
  final int? planId;
  final PlanDay? tag;
  final int? sessionId;
  final int? templateId;
  final String? freeName;

  const SessionScreen({
    super.key,
    this.planId,
    this.tag,
    this.sessionId,
    this.templateId,
    this.freeName,
  });

  @override
  ConsumerState<SessionScreen> createState() => _SessionScreenState();
}

class _PlanUebung {
  final String name;
  final String muskelgruppe;
  int saetze;
  int repsMin;
  int repsMax;
  double? gewicht;
  double? rpe;
  int pause;
  final int? templateExerciseId;

  _PlanUebung({
    required this.name,
    this.muskelgruppe = '',
    this.saetze = 3,
    this.repsMin = 8,
    this.repsMax = 12,
    this.gewicht,
    this.rpe,
    this.pause = 90,
    this.templateExerciseId,
  });
}

class _SatzEditable {
  int? id;
  String? clientId;
  final int? templateExerciseId;
  final String exercise;
  final int setNr;
  int restSec;
  int? durationS;
  String? notes;
  bool done;
  final TextEditingController reps;
  final TextEditingController weight;
  final TextEditingController rpe;

  _SatzEditable({
    this.id,
    this.clientId,
    this.templateExerciseId,
    required this.exercise,
    required this.setNr,
    this.restSec = 90,
    this.durationS,
    this.notes,
    this.done = false,
    String repsText = '',
    String weightText = '',
    String rpeText = '',
  }) : reps = TextEditingController(text: repsText),
       weight = TextEditingController(text: weightText),
       rpe = TextEditingController(text: rpeText);

  factory _SatzEditable.ausDb(SessionSet s) => _SatzEditable(
    id: s.id,
    clientId: s.clientId,
    templateExerciseId: s.templateExerciseId,
    exercise: s.exercise,
    setNr: s.setNr,
    restSec: s.restSec,
    durationS: s.durationS,
    notes: s.notes,
    done: s.done,
    repsText: s.reps?.toString() ?? '',
    weightText: s.weightKg?.toString() ?? '',
    rpeText: s.rpe?.toString() ?? '',
  );

  void dispose() {
    reps.dispose();
    weight.dispose();
    rpe.dispose();
  }
}

class _SessionScreenState extends ConsumerState<SessionScreen> {
  AppDb? _db;
  WorkoutSession? _session;
  final List<_SatzEditable> _saetze = [];
  bool _laden = true;
  bool _dirty = false;
  String? _fehler;
  Timer? _saveTimer;
  Timer? _pauseTimer;
  Timer? _uhrTimer;
  Future<void> _saveQueue = Future<void>.value();
  int _pauseRest = 0;
  int _pauseGesamt = 0;
  String? _adaptationsText;
  String? _verletzungsText;
  String? _geladenerName;

  @override
  void initState() {
    super.initState();
    _ladenOderStarten();
    _uhrTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _session?.endedAt == null) setState(() {});
    });
  }

  Future<void> _ladenOderStarten() async {
    final db = ref.read(dbProvider);
    _db = db;
    try {
      if (widget.sessionId != null) {
        final session = await (db.select(
          db.workoutSessions,
        )..where((t) => t.id.equals(widget.sessionId!))).getSingleOrNull();
        if (session == null) {
          throw StateError('Die Trainingseinheit wurde nicht gefunden.');
        }
        _session = session;
        final rows =
            await (db.select(db.sessionSets)
                  ..where((t) => t.sessionId.equals(session.id))
                  ..orderBy([(t) => OrderingTerm.asc(t.id)]))
                .get();
        _saetze.addAll(rows.map(_SatzEditable.ausDb));
      } else {
        var plan = await _planungLaden(db);
        final aktiveVerletzungen = await (db.select(
          db.verletzungen,
        )..where((t) => t.deletedAt.isNull())).get();
        if (aktiveVerletzungen.isNotEmpty) {
          final heute = ymd(clock.now());
          final gefiltert = plan
              .where(
                (u) => !verletzt(aktiveVerletzungen, u.muskelgruppe, heute),
              )
              .toList();
          if (gefiltert.length != plan.length) {
            _verletzungsText =
                'Verletzungsschutz: ${plan.length - gefiltert.length} Übung(en) wegen aktiver Verletzung ausgeblendet.';
          }
          plan = gefiltert;
        }
        if (plan.isEmpty &&
            (widget.templateId != null || widget.planId != null)) {
          throw StateError(
            'Diese Vorlage enthält keine Übungen. Bitte bearbeite sie zuerst.',
          );
        }
        final jetzt = clock.now();
        final name = widget.freeName ?? _geladenerName ?? _planName();
        final id = await db
            .into(db.workoutSessions)
            .insert(
              WorkoutSessionsCompanion.insert(
                clientId: 's-${jetzt.microsecondsSinceEpoch}',
                name: name,
                planId: Value(widget.planId),
                planDayId: Value(widget.tag?.id),
                templateId: Value(widget.templateId),
                planTag: Value(widget.tag?.label),
                startedAt: jetzt,
                updatedAt: Value(jetzt),
              ),
            );
        _session = await (db.select(
          db.workoutSessions,
        )..where((t) => t.id.equals(id))).getSingle();
        for (final uebung in plan) {
          for (var nr = 1; nr <= uebung.saetze; nr++) {
            final satz = _SatzEditable(
              clientId:
                  'ss-${jetzt.microsecondsSinceEpoch}-$nr-${_saetze.length}',
              templateExerciseId: uebung.templateExerciseId,
              exercise: uebung.name,
              setNr: nr,
              restSec: uebung.pause,
              repsText: uebung.repsMin.toString(),
              weightText: uebung.gewicht?.toString() ?? '',
              rpeText: uebung.rpe?.toString() ?? '',
            );
            satz.id = await db
                .into(db.sessionSets)
                .insert(_insertCompanion(satz));
            _saetze.add(satz);
          }
        }
      }
    } catch (e) {
      _fehler = e is StateError
          ? e.message
          : 'Die Trainingseinheit konnte nicht geladen werden.';
    }
    if (mounted) setState(() => _laden = false);
  }

  String _planName() {
    if (widget.tag != null) {
      const tage = [
        'Montag',
        'Dienstag',
        'Mittwoch',
        'Donnerstag',
        'Freitag',
        'Samstag',
        'Sonntag',
      ];
      final index = (widget.tag!.weekday - 1).clamp(0, 6);
      return widget.tag!.label ?? tage[index];
    }
    if (widget.templateId != null) return 'Training nach Vorlage';
    return 'Freies Workout';
  }

  Future<List<_PlanUebung>> _planungLaden(AppDb db) async {
    if (widget.templateId != null) {
      final template = await (db.select(
        db.workoutTemplates,
      )..where((t) => t.id.equals(widget.templateId!))).getSingleOrNull();
      if (template == null) {
        throw StateError('Die Trainingsvorlage wurde nicht gefunden.');
      }
      _geladenerName = template.name;
      final rows =
          await (db.select(db.templateExercises)
                ..where((t) => t.templateId.equals(template.id))
                ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
              .get();
      final plan = rows
          .map(
            (u) => _PlanUebung(
              name: u.name,
              muskelgruppe: u.muscleGroup ?? '',
              saetze: u.targetSets,
              repsMin: u.repsMin,
              repsMax: u.repsMax,
              gewicht: u.weightKg,
              rpe: u.rpe,
              pause: u.restSec,
              templateExerciseId: u.id,
            ),
          )
          .toList();
      await _adaptivAnpassen(db, plan, templateId: template.id);
      return plan;
    }
    if (widget.planId != null && widget.tag != null) {
      final planRow = await (db.select(
        db.workoutPlans,
      )..where((t) => t.id.equals(widget.planId!))).getSingleOrNull();
      if (planRow == null) {
        throw StateError('Der Trainingsplan wurde nicht gefunden.');
      }
      _geladenerName = planRow.name;
      final rows =
          await (db.select(db.planExercises)
                ..where((t) => t.dayId.equals(widget.tag!.id))
                ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]))
              .get();
      final plan = rows
          .map(
            (u) => _PlanUebung(
              name: u.name,
              saetze: u.sets,
              repsMin: u.repsMin ?? u.reps,
              repsMax: u.repsMax ?? u.reps,
              gewicht: u.weightKg,
              rpe: u.rpe,
              pause: u.restSec,
            ),
          )
          .toList();
      if (planRow.adaptive) {
        await _adaptivAnpassen(db, plan, planId: planRow.id);
      }
      return plan;
    }
    return [];
  }

  Future<void> _adaptivAnpassen(
    AppDb db,
    List<_PlanUebung> plan, {
    int? templateId,
    int? planId,
  }) async {
    if (plan.isEmpty) return;
    final query = db.select(db.workoutSessions)
      ..where((t) {
        final abgeschlossen = t.endedAt.isNotNull() & t.deletedAt.isNull();
        return templateId != null
            ? abgeschlossen & t.templateId.equals(templateId)
            : abgeschlossen & t.planId.equals(planId!);
      })
      ..orderBy([(t) => OrderingTerm.desc(t.endedAt)])
      ..limit(1);
    final vorherige = await query.getSingleOrNull();
    final heute = await (db.select(
      db.healthDays,
    )..where((t) => t.tagYmd.equals(ymd(clock.now())))).getSingleOrNull();

    var schlafStunden = heute?.schlafDauerS == null
        ? null
        : heute!.schlafDauerS! / 3600;
    var readiness = heute?.readiness;
    var muskelkater = 0;
    var schmerzen = 0;
    if (vorherige?.feedbackJson != null) {
      try {
        final daten =
            jsonDecode(vorherige!.feedbackJson!) as Map<String, dynamic>;
        schlafStunden ??= (daten['schlafStunden'] as num?)?.toDouble();
        readiness ??= (daten['readiness'] as num?)?.toInt();
        muskelkater = (daten['muskelkater'] as num?)?.toInt() ?? 0;
        schmerzen = (daten['schmerzen'] as num?)?.toInt() ?? 0;
      } catch (_) {
        // Ungültige alte Feedbackdaten werden nicht als Trainingsvorgabe verwendet.
      }
    }
    if (vorherige == null && heute == null) return;
    final empfehlung = adaptiveEmpfehlung(
      TrainingsFeedback(
        schlafStunden: schlafStunden,
        readiness: readiness,
        muskelkater: muskelkater,
        schmerzen: schmerzen,
      ),
    );
    if (empfehlung.volumenFaktor == 0) {
      throw StateError('${empfehlung.titel}: ${empfehlung.begruendung}');
    }

    List<SessionSet> alteSaetze = const [];
    if (vorherige != null) {
      alteSaetze =
          await (db.select(db.sessionSets)..where(
                (t) => t.sessionId.equals(vorherige.id) & t.done.equals(true),
              ))
              .get();
    }
    var progressionen = 0;
    for (final uebung in plan) {
      final passende = alteSaetze
          .where((s) => s.exercise == uebung.name)
          .toList();
      if (passende.isNotEmpty) {
        final letzter = passende.last;
        final aktuell = letzter.weightKg ?? uebung.gewicht;
        if (aktuell != null && letzter.reps != null) {
          final overload = progressiveOverload(
            aktuellesGewicht: aktuell,
            erreichteWiederholungen: letzter.reps!,
            zielWiederholungen: uebung.repsMax,
            rpe: letzter.rpe ?? uebung.rpe ?? 7,
            unterkoerper: _istUnterkoerper(uebung),
            empfehlung: empfehlung,
          );
          uebung.gewicht = overload.gewichtKg;
          uebung.repsMin = math.max(1, overload.repetitionen - 2);
          uebung.repsMax = math.max(uebung.repsMin, overload.repetitionen + 2);
          if (overload.gesteigert) progressionen += 1;
        }
      }
      uebung.saetze = math.max(
        1,
        (uebung.saetze * empfehlung.volumenFaktor).round(),
      );
      if (empfehlung.deload && uebung.gewicht != null) {
        uebung.gewicht = (uebung.gewicht! * 0.9 * 2).round() / 2;
      }
      uebung.pause = math.max(uebung.pause, empfehlung.pauseSekunden);
    }
    _adaptationsText =
        '${empfehlung.titel} · ${progressionen > 0 ? '$progressionen Laststeigerung(en) aus der letzten Einheit übernommen.' : 'Umfang, Pausen und Wiederholungsbereiche wurden an die vorhandenen Erholungsdaten angepasst.'}';
  }

  bool _istUnterkoerper(_PlanUebung uebung) {
    final text = ('${uebung.name} ${uebung.muskelgruppe}').toLowerCase();
    return text.contains('bein') ||
        text.contains('quad') ||
        text.contains('kniebeug') ||
        text.contains('kreuzhebe') ||
        text.contains('ausfall') ||
        text.contains('gesäß') ||
        text.contains('glute');
  }

  SessionSetsCompanion _insertCompanion(_SatzEditable s) {
    return SessionSetsCompanion.insert(
      sessionId: _session!.id,
      exercise: s.exercise,
      setNr: s.setNr,
      clientId: Value(s.clientId),
      templateExerciseId: Value(s.templateExerciseId),
      reps: Value(_int(s.reps.text)),
      weightKg: Value(_double(s.weight.text)),
      rpe: Value(_double(s.rpe.text)),
      durationS: Value(s.durationS),
      restSec: Value(s.restSec),
      notes: Value(s.notes),
      done: Value(s.done),
      updatedAt: Value(clock.now()),
    );
  }

  int? _int(String text) => int.tryParse(text.trim());
  double? _double(String text) {
    final wert = text.trim().replaceAll(',', '.');
    return wert.isEmpty ? null : double.tryParse(wert);
  }

  void _scheduleSave() {
    _dirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 550), _queueSave);
  }

  Future<void> _queueSave() {
    _saveQueue = _saveQueue.then((_) => _saveAllNow()).catchError((Object e) {
      if (mounted) {
        setState(
          () => _fehler = 'Bitte prüfe die Zahlenfelder. Der letzte Stand bleibt lokal erhalten.',
        );
      }
    });
    return _saveQueue;
  }

  Future<void> _saveAllNow() async {
    final db = _db;
    final session = _session;
    if (db == null || session == null) return;
    await db.transaction(() async {
      for (final s in _saetze) {
        final rpe = _double(s.rpe.text);
        if (rpe != null && (rpe < 0 || rpe > 10)) {
          throw const FormatException('RPE muss zwischen 0 und 10 liegen.');
        }
        if (s.id == null) {
          s.id = await db.into(db.sessionSets).insert(_insertCompanion(s));
        } else {
          await (db.update(
            db.sessionSets,
          )..where((t) => t.id.equals(s.id!))).write(
            SessionSetsCompanion(
              reps: Value(_int(s.reps.text)),
              weightKg: Value(_double(s.weight.text)),
              rpe: Value(rpe),
              durationS: Value(s.durationS),
              restSec: Value(s.restSec),
              notes: Value(s.notes),
              done: Value(s.done),
              updatedAt: Value(clock.now()),
            ),
          );
        }
      }
      await (db.update(
        db.workoutSessions,
      )..where((t) => t.id.equals(session.id))).write(
        WorkoutSessionsCompanion(
          updatedAt: Value(clock.now()),
          synced: const Value(false),
        ),
      );
    });
    _dirty = false;
  }

  Future<void> _addExercise() async {
    final plan = await showDialog<_PlanUebung>(
      context: context,
      builder: (_) => const _UebungDialog(),
    );
    if (plan == null || !mounted) return;
    setState(() {
      for (var nr = 1; nr <= plan.saetze; nr++) {
        _saetze.add(
          _SatzEditable(
            clientId:
                'ss-${clock.now().microsecondsSinceEpoch}-${_saetze.length}',
            templateExerciseId: plan.templateExerciseId,
            exercise: plan.name,
            setNr: nr,
            restSec: plan.pause,
            repsText: plan.repsMin.toString(),
            weightText: plan.gewicht?.toString() ?? '',
            rpeText: plan.rpe?.toString() ?? '',
          ),
        );
      }
    });
    _scheduleSave();
  }

  void _addSet(String exercise) {
    final vorhandene = _saetze.where((s) => s.exercise == exercise).toList();
    final letzte = vorhandene.isEmpty ? null : vorhandene.last;
    setState(() {
      _saetze.add(
        _SatzEditable(
          clientId:
              'ss-${clock.now().microsecondsSinceEpoch}-${_saetze.length}',
          templateExerciseId: letzte?.templateExerciseId,
          exercise: exercise,
          setNr: vorhandene.length + 1,
          restSec: letzte?.restSec ?? 90,
          repsText: letzte?.reps.text ?? '',
          weightText: letzte?.weight.text ?? '',
          rpeText: letzte?.rpe.text ?? '',
        ),
      );
    });
    _scheduleSave();
  }

  Future<void> _removeSet(_SatzEditable satz) async {
    final db = _db;
    final id = satz.id;
    if (db != null && id != null) {
      await (db.delete(db.sessionSets)..where((t) => t.id.equals(id))).go();
    }
    if (!mounted) return;
    setState(() {
      _saetze.remove(satz);
      satz.dispose();
    });
    _scheduleSave();
  }

  Future<void> _removeExercise(String exercise) async {
    final zuLoeschen = _saetze.where((s) => s.exercise == exercise).toList();
    final db = _db;
    if (db != null) {
      for (final satz in zuLoeschen) {
        final id = satz.id;
        if (id != null) {
          await (db.delete(db.sessionSets)..where((t) => t.id.equals(id))).go();
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _saetze.removeWhere((s) => s.exercise == exercise);
      for (final satz in zuLoeschen) {
        satz.dispose();
      }
    });
    _scheduleSave();
  }

  /// Scheibenrechner (C6) für die Übung, vorbelegt mit dem ersten
  /// eingetragenen Gewicht ihrer Sätze.
  void _scheibenAnzeigen(String exercise) {
    double? ziel;
    for (final satz in _saetze.where((s) => s.exercise == exercise)) {
      ziel = _double(satz.weight.text);
      if (ziel != null && ziel > 0) break;
    }
    scheibenRechnerAnzeigen(context, zielKg: ziel);
  }

  Future<void> _details(_SatzEditable satz) async {
    final ergebnis = await showDialog<_SatzDetails>(
      context: context,
      builder: (_) => _SatzDetailsDialog(satz: satz),
    );
    if (ergebnis == null || !mounted) return;
    setState(() {
      satz.durationS = ergebnis.durationS;
      satz.restSec = ergebnis.restSec;
      satz.notes = ergebnis.notes;
    });
    _scheduleSave();
  }

  void _startPause(int sekunden) {
    _pauseTimer?.cancel();
    setState(() {
      _pauseRest = sekunden;
      _pauseGesamt = sekunden;
    });
    if (sekunden <= 0) return;
    _pauseTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _pauseRest -= 1);
      if (_pauseRest <= 0) {
        timer.cancel();
        HapticFeedback.mediumImpact();
      }
    });
  }

  Future<void> _finish() async {
    _saveTimer?.cancel();
    try {
      await _saveQueue;
      await _saveAllNow();
    } catch (_) {
      if (mounted) {
        setState(
          () => _fehler = 'Bitte prüfe die Zahlenfelder. Die Einheit wurde nicht abgeschlossen.',
        );
      }
      return;
    }
    if (!mounted) return;
    final erledigt = _saetze.where((s) => s.done).toList();
    final gueltig = erledigt.any((s) {
      return (_int(s.reps.text) ?? 0) > 0 || (s.durationS ?? 0) > 0;
    });
    if (!gueltig) {
      setState(
        () => _fehler = 'Markiere mindestens einen Satz mit Wiederholungen oder Dauer als erledigt.',
      );
      return;
    }
    final feedback = await showDialog<TrainingsFeedback>(
      context: context,
      builder: (_) => const _FeedbackDialog(),
    );
    if (feedback == null || !mounted) return;
    final db = _db!;
    final session = _session!;
    final jetzt = clock.now();
    final feedbackJson = jsonEncode({
      'schlafStunden': feedback.schlafStunden,
      'readiness': feedback.readiness,
      'muskelkater': feedback.muskelkater,
      'schmerzen': feedback.schmerzen,
      'empfehlung': adaptiveEmpfehlung(feedback).titel,
      'adaptation': _adaptationsText,
    });
    await (db.update(
      db.workoutSessions,
    )..where((t) => t.id.equals(session.id))).write(
      WorkoutSessionsCompanion(
        endedAt: Value(jetzt),
        updatedAt: Value(jetzt),
        feedbackJson: Value(feedbackJson),
        synced: const Value(false),
      ),
    );
    final empfehlung = adaptiveEmpfehlung(feedback);
    unawaited(pushUngesichert(ref));
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => VrtxAlertDialog(
        title: Text(empfehlung.titel),
        content: Text(empfehlung.begruendung),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLocalizations.of(ctx).trainingVerstanden),
          ),
        ],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _zeitSparAnwenden() async {
    final db = _db;
    if (db == null || _session == null || _session!.endedAt != null) return;
    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (ctx) => VrtxAlertDialog(
        title: Text(AppLocalizations.of(ctx).trainingZeitsparmodusTitel),
        content: Text(AppLocalizations.of(ctx).trainingZeitsparmodusText),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(AppLocalizations.of(ctx).trainingAbbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(AppLocalizations.of(ctx).trainingVerkuerzen),
          ),
        ],
      ),
    );
    if (bestaetigt != true) return;
    final ersteJeUebung = <String>{};
    final behalten = <_SatzEditable>[];
    for (final satz in _saetze) {
      if (satz.done || !ersteJeUebung.contains(satz.exercise)) {
        ersteJeUebung.add(satz.exercise);
        behalten.add(satz);
      }
    }
    final entfernen = _saetze.where((s) => !behalten.contains(s)).toList();
    for (final satz in entfernen) {
      if (satz.id != null) {
        await (db.delete(
          db.sessionSets,
        )..where((t) => t.id.equals(satz.id!))).go();
      }
    }
    for (final satz in behalten) {
      satz.restSec = math.min(satz.restSec, 60);
      if (satz.id != null) {
        await (db.update(db.sessionSets)..where((t) => t.id.equals(satz.id!)))
            .write(SessionSetsCompanion(restSec: Value(satz.restSec)));
      }
    }
    _saetze.clear();
    _saetze.addAll(behalten);
    if (mounted) setState(() {});
  }

  Future<void> _discard() async {
    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (ctx) => VrtxAlertDialog(
        title: Text(AppLocalizations.of(ctx).trainingEinheitVerwerfenTitel),
        content: Text(AppLocalizations.of(ctx).trainingEinheitVerwerfenText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(ctx).trainingAbbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(ctx).trainingVerwerfen),
          ),
        ],
      ),
    );
    if (bestaetigt != true || !mounted) return;
    final db = _db!;
    final session = _session!;
    final jetzt = clock.now();
    await (db.update(
      db.workoutSessions,
    )..where((t) => t.id.equals(session.id))).write(
      WorkoutSessionsCompanion(
        endedAt: Value(jetzt),
        deletedAt: Value(jetzt),
        updatedAt: Value(jetzt),
        synced: const Value(false),
      ),
    );
    await db.tombstone('session', session.clientId);
    unawaited(pushUngesichert(ref));
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _pauseTimer?.cancel();
    _uhrTimer?.cancel();
    final pending = _dirty ? _saveQueue.then((_) => _saveAllNow()) : _saveQueue;
    pending.catchError((_) {}).whenComplete(() {
      for (final satz in _saetze) {
        satz.dispose();
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_laden) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_session == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.navTraining)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(_fehler ?? l10n.trainingEinheitNichtVerfuegbar),
          ),
        ),
      );
    }
    final session = _session!;
    final done = _saetze.where((s) => s.done).length;
    final dauer = (session.endedAt ?? clock.now()).difference(
      session.startedAt,
    );
    final gruppen = <String, List<_SatzEditable>>{};
    for (final satz in _saetze) {
      gruppen.putIfAbsent(satz.exercise, () => []).add(satz);
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(session.name),
        actions: [
          IconButton(
            tooltip: l10n.trainingZeitsparmodusTooltip,
            onPressed: session.endedAt == null && _saetze.length > 1
                ? _zeitSparAnwenden
                : null,
            icon: const Icon(Icons.timer_outlined),
          ),
          IconButton(
            tooltip: l10n.trainingEinheitVerwerfenTooltip,
            onPressed: session.endedAt == null ? _discard : null,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${session.endedAt == null ? l10n.trainingAktiv : l10n.trainingAbgeschlossenStatus}  ·  ${_dauerText(dauer)}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Text(l10n.trainingSaetzeAnzahl(done, _saetze.length)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: _saetze.isEmpty ? 0 : done / _saetze.length,
                  ),
                  if (_adaptationsText != null) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _adaptationsText!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                  if (_verletzungsText != null) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _verletzungsText!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                  if (_fehler != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _fehler!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  if (_pauseRest > 0) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(l10n.trainingPauseRest(_pauseRest)),
                        ),
                        TextButton(
                          onPressed: () => setState(() => _pauseRest = 0),
                          child: Text(l10n.trainingUeberspringen),
                        ),
                      ],
                    ),
                    LinearProgressIndicator(
                      value: _pauseGesamt == 0 ? 0 : _pauseRest / _pauseGesamt,
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  if (gruppen.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            Text(l10n.trainingFreiesWorkoutLeer),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: _addExercise,
                              icon: const Icon(Icons.add),
                              label: Text(l10n.trainingErsteUebungHinzufuegen),
                            ),
                          ],
                        ),
                      ),
                    ),
                  for (final entry in gruppen.entries)
                    Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    entry.key,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => _scheibenAnzeigen(entry.key),
                                  child: Text(l10n.trainingScheiben),
                                ),
                                PopupMenuButton<String>(
                                  onSelected: (value) {
                                    if (value == 'add') _addSet(entry.key);
                                    if (value == 'remove') {
                                      _removeExercise(entry.key);
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    PopupMenuItem(
                                      value: 'add',
                                      child: Text(l10n.trainingSatzHinzufuegen),
                                    ),
                                    PopupMenuItem(
                                      value: 'remove',
                                      child: Text(l10n.trainingUebungEntfernen),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            for (final satz in entry.value) _satzZeile(satz),
                          ],
                        ),
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: _addExercise,
                    icon: const Icon(Icons.add),
                    label: Text(l10n.trainingUebungHinzufuegen),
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
                  icon: const Icon(Icons.check),
                  label: Text(
                    session.endedAt == null
                        ? l10n.trainingEinheitAbschliessen
                        : l10n.trainingEinheitAbgeschlossen,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _satzZeile(_SatzEditable satz) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 48,
                child: Checkbox(
                  value: satz.done,
                  onChanged: (value) {
                    setState(() => satz.done = value ?? false);
                    _scheduleSave();
                    if (satz.done) _startPause(satz.restSec);
                  },
                ),
              ),
              SizedBox(width: 28, child: Text(satz.setNr.toString())),
              Expanded(
                child: TextField(
                  controller: satz.reps,
                  decoration: InputDecoration(
                    labelText: l10n.trainingWdh,
                    isDense: true,
                  ),
                  keyboardType: TextInputType.number,
                  onChanged: (_) => _scheduleSave(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: satz.weight,
                  decoration: const InputDecoration(
                    labelText: 'kg',
                    isDense: true,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => _scheduleSave(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: satz.rpe,
                  decoration: const InputDecoration(
                    labelText: 'RPE',
                    isDense: true,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => _scheduleSave(),
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (satz.durationS != null)
                Text(l10n.trainingSatzDauer(satz.durationS!)),
              TextButton(
                onPressed: () => _details(satz),
                child: Text(l10n.trainingDetails),
              ),
              IconButton(
                tooltip: l10n.trainingSatzLoeschen,
                onPressed: () => _removeSet(satz),
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _dauerText(Duration d) {
    final stunden = d.inHours.toString().padLeft(2, '0');
    final minuten = (d.inMinutes % 60).toString().padLeft(2, '0');
    final sekunden = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$stunden:$minuten:$sekunden';
  }
}

class _SatzDetails {
  final int? durationS;
  final int restSec;
  final String? notes;
  const _SatzDetails(this.durationS, this.restSec, this.notes);
}

class _SatzDetailsDialog extends StatefulWidget {
  final _SatzEditable satz;
  const _SatzDetailsDialog({required this.satz});
  @override
  State<_SatzDetailsDialog> createState() => _SatzDetailsDialogState();
}

class _SatzDetailsDialogState extends State<_SatzDetailsDialog> {
  late final TextEditingController _dauer = TextEditingController(
    text: widget.satz.durationS?.toString() ?? '',
  );
  late final TextEditingController _pause = TextEditingController(
    text: widget.satz.restSec.toString(),
  );
  late final TextEditingController _notiz = TextEditingController(
    text: widget.satz.notes ?? '',
  );
  @override
  void dispose() {
    _dauer.dispose();
    _pause.dispose();
    _notiz.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return VrtxAlertDialog(
      title: Text(l10n.trainingSatzdetails),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _dauer,
            decoration: InputDecoration(
              labelText: l10n.trainingDauerSekundenOptional,
            ),
            keyboardType: TextInputType.number,
          ),
          TextField(
            controller: _pause,
            decoration: InputDecoration(labelText: l10n.trainingPauseSekunden),
            keyboardType: TextInputType.number,
          ),
          TextField(
            controller: _notiz,
            decoration: InputDecoration(labelText: l10n.trainingNotiz),
            maxLines: 2,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.trainingAbbrechen),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            _SatzDetails(
              int.tryParse(_dauer.text),
              int.tryParse(_pause.text) ?? 90,
              _notiz.text.trim().isEmpty ? null : _notiz.text.trim(),
            ),
          ),
          child: Text(l10n.trainingSpeichern),
        ),
      ],
    );
  }
}

class _UebungDialog extends StatefulWidget {
  const _UebungDialog();
  @override
  State<_UebungDialog> createState() => _UebungDialogState();
}

class _UebungDialogState extends State<_UebungDialog> {
  final _name = TextEditingController();
  final _saetze = TextEditingController(text: '3');
  final _reps = TextEditingController(text: '10');
  final _pause = TextEditingController(text: '90');
  @override
  void dispose() {
    _name.dispose();
    _saetze.dispose();
    _reps.dispose();
    _pause.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return VrtxAlertDialog(
      title: Text(l10n.trainingUebungHinzufuegen),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            decoration: InputDecoration(labelText: l10n.trainingUebungsname),
            autofocus: true,
          ),
          TextField(
            controller: _saetze,
            decoration: InputDecoration(labelText: l10n.trainingZielSaetze),
            keyboardType: TextInputType.number,
          ),
          TextField(
            controller: _reps,
            decoration: InputDecoration(
              labelText: l10n.trainingZielWiederholungen,
            ),
            keyboardType: TextInputType.number,
          ),
          TextField(
            controller: _pause,
            decoration: InputDecoration(labelText: l10n.trainingPauseSekunden),
            keyboardType: TextInputType.number,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.trainingAbbrechen),
        ),
        FilledButton(
          onPressed: () {
            final name = _name.text.trim();
            final saetze = int.tryParse(_saetze.text) ?? 0;
            final reps = int.tryParse(_reps.text) ?? 0;
            if (name.isEmpty || saetze < 1 || saetze > 20 || reps < 1) return;
            Navigator.pop(
              context,
              _PlanUebung(
                name: name,
                saetze: saetze,
                repsMin: reps,
                repsMax: reps,
                pause: int.tryParse(_pause.text) ?? 90,
              ),
            );
          },
          child: Text(l10n.trainingHinzufuegen),
        ),
      ],
    );
  }
}

class _FeedbackDialog extends StatefulWidget {
  const _FeedbackDialog();
  @override
  State<_FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<_FeedbackDialog> {
  final _schlaf = TextEditingController(text: '7');
  final _readiness = TextEditingController();
  double _muskelkater = 2;
  double _schmerzen = 0;
  @override
  void dispose() {
    _schlaf.dispose();
    _readiness.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return VrtxAlertDialog(
      title: Text(l10n.trainingWieWarEinheit),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _schlaf,
            decoration: InputDecoration(labelText: l10n.trainingSchlafStunden),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          TextField(
            controller: _readiness,
            decoration: InputDecoration(
              labelText: l10n.trainingReadinessOptional,
            ),
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 16),
          Text(l10n.trainingMuskelkaterWert(_muskelkater.round())),
          Slider(
            value: _muskelkater,
            min: 0,
            max: 10,
            divisions: 10,
            onChanged: (v) => setState(() => _muskelkater = v),
          ),
          Text(l10n.trainingSchmerzenWert(_schmerzen.round())),
          Slider(
            value: _schmerzen,
            min: 0,
            max: 10,
            divisions: 10,
            onChanged: (v) => setState(() => _schmerzen = v),
          ),
          Text(l10n.trainingEmpfehlungHinweis),
        ],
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
              schlafStunden: double.tryParse(_schlaf.text.replaceAll(',', '.')),
              readiness: int.tryParse(_readiness.text),
              muskelkater: _muskelkater.round(),
              schmerzen: _schmerzen.round(),
            ),
          ),
          child: Text(l10n.trainingAuswerten),
        ),
      ],
    );
  }
}
