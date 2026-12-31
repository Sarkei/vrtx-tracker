import 'dart:math' as math;

import 'workout_structure.dart';

enum WorkoutPlayerPhase { arbeit, pause, abgeschlossen }

class WorkoutStep {
  final String exerciseClientId;
  final String exerciseName;
  final int setNr;
  final int round;
  final TrainingsBlockTyp blockTyp;
  final String? blockClientId;
  final SatzTyp satzTyp;
  final double? weightKg;
  final String repsLabel;
  final int? workSec;
  final int restSec;
  final int? amrapDurationSec;
  final String? coachText;
  final bool isAmrap;

  const WorkoutStep({
    required this.exerciseClientId,
    required this.exerciseName,
    required this.setNr,
    required this.round,
    required this.blockTyp,
    required this.blockClientId,
    required this.satzTyp,
    required this.weightKg,
    required this.repsLabel,
    required this.workSec,
    required this.restSec,
    required this.coachText,
    this.amrapDurationSec,
    this.isAmrap = false,
  });

  String get titel {
    final satz = blockTyp == TrainingsBlockTyp.emom || isAmrap
        ? 'Runde $round'
        : 'Satz $setNr';
    return '$exerciseName, $satz';
  }

  String get ansageText {
    final gewicht = weightKg == null ? '' : ', ${_zahl(weightKg!)} Kilogramm';
    final block = blockTyp == TrainingsBlockTyp.einzeln
        ? ''
        : ', ${blockTyp.label}';
    final coach = coachText == null || coachText!.trim().isEmpty
        ? ''
        : '. $coachText';
    return '$exerciseName$block. $repsLabel$gewicht. Satz $setNr, Runde $round.$coach';
  }
}

String _zahl(double wert) {
  final text = wert.toStringAsFixed(2);
  return text.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
}

List<WorkoutStep> buildWorkoutSteps(List<WorkoutUebung> input) {
  final uebungen = sortWorkoutStructure(input);
  final steps = <WorkoutStep>[];
  var index = 0;
  while (index < uebungen.length) {
    final first = uebungen[index];
    if (first.blockTyp == TrainingsBlockTyp.einzeln) {
      steps.addAll(_stepsFuerEinzeluebung(first));
      index++;
      continue;
    }
    final block = <WorkoutUebung>[];
    final blockId = first.blockClientId;
    while (index < uebungen.length &&
        uebungen[index].blockClientId == blockId &&
        uebungen[index].blockTyp == first.blockTyp) {
      block.add(uebungen[index]);
      index++;
    }
    block.sort((a, b) => a.blockPosition.compareTo(b.blockPosition));
    switch (first.blockTyp) {
      case TrainingsBlockTyp.einzeln:
        break;
      case TrainingsBlockTyp.supersatz:
      case TrainingsBlockTyp.zirkel:
        for (var runde = 1; runde <= first.targetSets; runde++) {
          for (final uebung in block) {
            steps.add(_step(uebung, setNr: runde, round: runde));
          }
        }
        break;
      case TrainingsBlockTyp.emom:
        final runden = block
            .map((uebung) => uebung.rounds ?? (uebung.durationMin ?? 1).round())
            .fold<int>(1, math.max);
        for (var runde = 1; runde <= runden; runde++) {
          for (final uebung in block) {
            final intervall = uebung.intervalSec ?? 60;
            final arbeit = math.max(
              1,
              math.min(uebung.workSec ?? intervall, intervall),
            );
            steps.add(
              _step(
                uebung,
                setNr: runde,
                round: runde,
                workSec: arbeit,
                restSec: intervall - arbeit,
                repsLabel:
                    '${uebung.repsMin}-${uebung.repsMax} Wdh. im ${intervall}-Sekunden-Intervall',
              ),
            );
          }
        }
        break;
      case TrainingsBlockTyp.amrap:
        for (final uebung in block) {
          steps.add(
            _step(
              uebung,
              setNr: 1,
              round: 1,
              workSec: null,
              restSec: 0,
              repsLabel: 'So viele saubere Runden wie möglich',
              isAmrap: true,
              amrapDurationSec: ((uebung.durationMin ?? 0) * 60).round(),
            ),
          );
        }
        break;
    }
  }
  return steps;
}

List<WorkoutStep> _stepsFuerEinzeluebung(WorkoutUebung uebung) {
  return [
    for (var satz = 1; satz <= uebung.targetSets; satz++)
      _step(uebung, setNr: satz, round: 1),
  ];
}

WorkoutStep _step(
  WorkoutUebung uebung, {
  required int setNr,
  required int round,
  int? workSec,
  int? restSec,
  String? repsLabel,
  bool isAmrap = false,
  int? amrapDurationSec,
}) {
  return WorkoutStep(
    exerciseClientId: uebung.clientId,
    exerciseName: uebung.name,
    setNr: setNr,
    round: round,
    blockTyp: uebung.blockTyp,
    blockClientId: uebung.blockClientId,
    satzTyp: uebung.satzTyp,
    weightKg: uebung.weightKg,
    repsLabel:
        repsLabel ??
        (uebung.repsMin == uebung.repsMax
            ? '${uebung.repsMin} Wdh.'
            : '${uebung.repsMin}-${uebung.repsMax} Wdh.'),
    workSec: workSec,
    restSec: restSec ?? uebung.restSec,
    coachText: uebung.coachText,
    isAmrap: isAmrap,
    amrapDurationSec: amrapDurationSec,
  );
}

/// Deterministischer Player. Die Oberfläche füttert ihn mit einem Sekundentimer;
/// alle Zustandsübergänge bleiben ohne Flutter testbar.
class WorkoutPlayer {
  final List<WorkoutStep> steps;
  int _index = 0;
  WorkoutPlayerPhase _phase = WorkoutPlayerPhase.arbeit;
  int _remainingSec = 0;
  int _completed = 0;
  int _amrapRound = 1;
  int? _amrapRemainingSec;
  String? _amrapBlockId;

  WorkoutPlayer(List<WorkoutUebung> uebungen)
    : steps = List.unmodifiable(buildWorkoutSteps(uebungen)) {
    if (steps.isEmpty) {
      _finish();
    } else {
      _enterCurrentStep();
    }
  }

  WorkoutPlayerPhase get phase => _phase;
  int get index => _index;
  int get completed => _completed;
  int get remainingSec => _remainingSec;
  int get amrapRound => _amrapRound;
  int? get amrapRemainingSec => _amrapRemainingSec;
  bool get isDone => _phase == WorkoutPlayerPhase.abgeschlossen;
  WorkoutStep? get currentStep =>
      isDone || _index >= steps.length ? null : steps[_index];
  WorkoutStep? get nextStep =>
      _index + 1 < steps.length ? steps[_index + 1] : null;
  double get progress {
    if (steps.isEmpty) return 1;
    if (currentStep?.isAmrap ?? false) return 0;
    return (_completed / steps.length).clamp(0.0, 1.0).toDouble();
  }

  void completeCurrent() {
    final step = currentStep;
    if (step == null) return;
    _completed++;
    if (step.isAmrap) {
      _advanceAmrap();
      return;
    }
    if (_index >= steps.length - 1) {
      _finish();
      return;
    }
    if (step.restSec > 0) {
      _phase = WorkoutPlayerPhase.pause;
      _remainingSec = step.restSec;
    } else {
      _index++;
      _enterCurrentStep();
    }
  }

  void skipCurrent() {
    final step = currentStep;
    if (step == null) return;
    if (step.isAmrap) {
      _advanceAmrap();
      return;
    }
    if (_index >= steps.length - 1) {
      _finish();
      return;
    }
    _index++;
    _enterCurrentStep();
  }

  void previous() {
    if (currentStep?.isAmrap ?? false) return;
    if (_index == 0 && _phase == WorkoutPlayerPhase.arbeit) return;
    if (_phase == WorkoutPlayerPhase.pause) {
      _phase = WorkoutPlayerPhase.arbeit;
      _enterCurrentStep();
      return;
    }
    if (_index > 0) {
      _index--;
      _completed = math.max(0, _completed - 1);
      _enterCurrentStep();
    }
  }

  void tick(Duration duration) {
    var sekunden = duration.inSeconds;
    if (sekunden <= 0 || isDone) return;
    while (sekunden > 0 && !isDone) {
      final step = currentStep;
      if (step == null) break;
      if (step.isAmrap) {
        final rest = (_amrapRemainingSec ?? 0) - 1;
        _amrapRemainingSec = rest;
        _remainingSec = math.max(0, rest);
        sekunden--;
        if (rest <= 0) _finishAmrapBlock();
        continue;
      }
      if (_phase == WorkoutPlayerPhase.pause) {
        _remainingSec--;
        sekunden--;
        if (_remainingSec <= 0) {
          _index++;
          _enterCurrentStep();
        }
        continue;
      }
      if (step.blockTyp == TrainingsBlockTyp.emom) {
        _remainingSec--;
        sekunden--;
        if (_remainingSec <= 0) completeCurrent();
        continue;
      }
      break;
    }
  }

  /// Serialisiert den vollständigen Player-Stand für ein Resume nach einem
  /// App-Neustart. Die Übungen selbst werden separat in der Session gespeichert.
  Map<String, dynamic> toJson() => {
    'version': 1,
    'index': _index,
    'phase': _phase.name,
    'remainingSec': _remainingSec,
    'completed': _completed,
    'amrapRound': _amrapRound,
    'amrapRemainingSec': _amrapRemainingSec,
    'amrapBlockId': _amrapBlockId,
  };

  /// Stellt einen zuvor serialisierten Stand wieder her, ohne Timer oder
  /// Ansagen auszulösen. Ungültige oder fremde Stände werden abgelehnt.
  void restoreJson(Map<String, dynamic> json) {
    if (json['version'] != 1) {
      throw const FormatException('Unbekannte Version des Player-Stands.');
    }
    final index = (json['index'] as num?)?.toInt() ?? -1;
    final completed = (json['completed'] as num?)?.toInt() ?? -1;
    final remaining = (json['remainingSec'] as num?)?.toInt() ?? -1;
    final amrapRound = (json['amrapRound'] as num?)?.toInt() ?? 0;
    final amrapRemaining = (json['amrapRemainingSec'] as num?)?.toInt();
    final phase = WorkoutPlayerPhase.values.asNameMap()[json['phase']];
    final amrapBlockId = json['amrapBlockId'] as String?;
    if (index < 0 ||
        index > steps.length ||
        completed < 0 ||
        remaining < 0 ||
        amrapRound < 1 ||
        phase == null ||
        (amrapRemaining != null && amrapRemaining < 0)) {
      throw const FormatException('Der Player-Stand ist ungültig.');
    }
    if (phase == WorkoutPlayerPhase.abgeschlossen) {
      final ungueltigerIndex = steps.isEmpty
          ? index != 0
          : index >= steps.length;
      if (ungueltigerIndex) {
        throw const FormatException(
          'Abgeschlossener Player-Stand ist inkonsistent.',
        );
      }
      _finish();
      _index = index;
      _completed = completed;
      _amrapRound = amrapRound;
      _amrapRemainingSec = amrapRemaining;
      _amrapBlockId = amrapBlockId;
      return;
    }
    if (index >= steps.length) {
      throw const FormatException(
        'Der Player-Stand verweist auf keinen Schritt.',
      );
    }
    final step = steps[index];
    if (phase == WorkoutPlayerPhase.pause && step.isAmrap) {
      throw const FormatException('Ein AMRAP-Schritt besitzt keine Pause.');
    }
    if (step.isAmrap &&
        (amrapRemaining == null || amrapBlockId != step.blockClientId)) {
      throw const FormatException('Der AMRAP-Stand ist unvollständig.');
    }
    _index = index;
    _phase = phase;
    _remainingSec = remaining;
    _completed = completed;
    _amrapRound = amrapRound;
    _amrapRemainingSec = amrapRemaining;
    _amrapBlockId = amrapBlockId;
  }

  void restart() {
    _index = 0;
    _completed = 0;
    _amrapRound = 1;
    _amrapRemainingSec = null;
    _amrapBlockId = null;
    _phase = WorkoutPlayerPhase.arbeit;
    if (steps.isEmpty) {
      _finish();
    } else {
      _enterCurrentStep();
    }
  }

  void _enterCurrentStep() {
    final step = currentStep;
    if (step == null) {
      _finish();
      return;
    }
    _phase = WorkoutPlayerPhase.arbeit;
    if (step.isAmrap) {
      if (_amrapBlockId != step.blockClientId) {
        _amrapBlockId = step.blockClientId;
        _amrapRound = 1;
        _amrapRemainingSec = step.amrapDurationSec ?? 0;
      }
      _remainingSec = _amrapRemainingSec ?? 0;
      if (_remainingSec <= 0) _finish();
    } else {
      _remainingSec = step.blockTyp == TrainingsBlockTyp.emom
          ? step.workSec ?? 0
          : 0;
    }
  }

  void _finishAmrapBlock() {
    final step = currentStep;
    if (step == null) {
      _finish();
      return;
    }
    final blockEnd = steps.lastIndexWhere(
      (kandidat) =>
          kandidat.isAmrap && kandidat.blockClientId == step.blockClientId,
    );
    _index = blockEnd + 1;
    _amrapRound = 1;
    _amrapRemainingSec = null;
    _amrapBlockId = null;
    _remainingSec = 0;
    _enterCurrentStep();
  }

  void _advanceAmrap() {
    final step = currentStep;
    if (step == null) return;
    if ((_amrapRemainingSec ?? 0) <= 0) {
      _finish();
      return;
    }
    final blockStart = steps.indexWhere(
      (kandidat) =>
          kandidat.isAmrap && kandidat.blockClientId == step.blockClientId,
    );
    final blockEnd = steps.lastIndexWhere(
      (kandidat) =>
          kandidat.isAmrap && kandidat.blockClientId == step.blockClientId,
    );
    if (_index >= blockEnd) {
      _index = blockStart;
      _amrapRound++;
    } else {
      _index++;
    }
    _enterCurrentStep();
  }

  void _finish() {
    _phase = WorkoutPlayerPhase.abgeschlossen;
    _remainingSec = 0;
  }
}
