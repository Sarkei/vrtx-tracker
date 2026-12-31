/// Trainingsstruktur ohne Flutter- oder Datenbankabhängigkeit.
/// Die Modelle bilden die additive Schema-6-Erweiterung ab und lassen sich
/// direkt aus TemplateExercises und in SessionSets überführen.
library;

enum SatzTyp {
  normal,
  aufwaermen,
  drop,
  restPause,
  cluster;

  String get label => switch (this) {
    SatzTyp.normal => 'Normal',
    SatzTyp.aufwaermen => 'Aufwärmen',
    SatzTyp.drop => 'Drop-Satz',
    SatzTyp.restPause => 'Rest-Pause',
    SatzTyp.cluster => 'Cluster',
  };

  static SatzTyp fromStorage(String? wert) {
    return values.asNameMap()[wert] ?? SatzTyp.normal;
  }
}

extension on List<SatzTyp> {
  Map<String, SatzTyp> asNameMap() => {
    for (final wert in this) wert.name: wert,
  };
}

enum TrainingsBlockTyp {
  einzeln,
  supersatz,
  zirkel,
  emom,
  amrap;

  String get label => switch (this) {
    TrainingsBlockTyp.einzeln => 'Einzelübung',
    TrainingsBlockTyp.supersatz => 'Supersatz',
    TrainingsBlockTyp.zirkel => 'Zirkel',
    TrainingsBlockTyp.emom => 'EMOM',
    TrainingsBlockTyp.amrap => 'AMRAP',
  };

  bool get istGruppe => this != TrainingsBlockTyp.einzeln;

  String get storageValue =>
      this == TrainingsBlockTyp.einzeln ? 'single' : name;

  static TrainingsBlockTyp fromStorage(String? wert) {
    if (wert == 'single' || wert == 'einzeln') {
      return TrainingsBlockTyp.einzeln;
    }
    return values.asNameMap()[wert] ?? TrainingsBlockTyp.einzeln;
  }
}

extension on List<TrainingsBlockTyp> {
  Map<String, TrainingsBlockTyp> asNameMap() => {
    for (final wert in this) wert.name: wert,
  };
}

class WorkoutUebung {
  final String clientId;
  final String name;
  final int targetSets;
  final int repsMin;
  final int repsMax;
  final double? weightKg;
  final int restSec;
  final String? blockClientId;
  final TrainingsBlockTyp blockTyp;
  final int blockPosition;
  final String? gruppeKey;
  final SatzTyp satzTyp;
  final int? workSec;
  final int? intervalSec;
  final int? rounds;
  final double? durationMin;
  final String? coachText;

  const WorkoutUebung({
    required this.clientId,
    required this.name,
    this.targetSets = 3,
    this.repsMin = 8,
    this.repsMax = 12,
    this.weightKg,
    this.restSec = 90,
    this.blockClientId,
    this.blockTyp = TrainingsBlockTyp.einzeln,
    this.blockPosition = 0,
    this.gruppeKey,
    this.satzTyp = SatzTyp.normal,
    this.workSec,
    this.intervalSec,
    this.rounds,
    this.durationMin,
    this.coachText,
  });

  WorkoutUebung copyWith({
    String? name,
    int? targetSets,
    int? repsMin,
    int? repsMax,
    double? weightKg,
    int? restSec,
    String? blockClientId,
    TrainingsBlockTyp? blockTyp,
    int? blockPosition,
    String? gruppeKey,
    SatzTyp? satzTyp,
    int? workSec,
    int? intervalSec,
    int? rounds,
    double? durationMin,
    String? coachText,
  }) {
    return WorkoutUebung(
      clientId: clientId,
      name: name ?? this.name,
      targetSets: targetSets ?? this.targetSets,
      repsMin: repsMin ?? this.repsMin,
      repsMax: repsMax ?? this.repsMax,
      weightKg: weightKg ?? this.weightKg,
      restSec: restSec ?? this.restSec,
      blockClientId: blockClientId ?? this.blockClientId,
      blockTyp: blockTyp ?? this.blockTyp,
      blockPosition: blockPosition ?? this.blockPosition,
      gruppeKey: gruppeKey ?? this.gruppeKey,
      satzTyp: satzTyp ?? this.satzTyp,
      workSec: workSec ?? this.workSec,
      intervalSec: intervalSec ?? this.intervalSec,
      rounds: rounds ?? this.rounds,
      durationMin: durationMin ?? this.durationMin,
      coachText: coachText ?? this.coachText,
    );
  }

  Map<String, dynamic> toJson() => {
    'clientId': clientId,
    'name': name,
    'targetSets': targetSets,
    'repsMin': repsMin,
    'repsMax': repsMax,
    'weightKg': weightKg,
    'restSec': restSec,
    'blockClientId': blockClientId,
    'blockTyp': blockTyp.storageValue,
    'blockPosition': blockPosition,
    'gruppeKey': gruppeKey,
    'satzTyp': satzTyp.name,
    'workSec': workSec,
    'intervalSec': intervalSec,
    'rounds': rounds,
    'durationMin': durationMin,
    'coachText': coachText,
  };

  factory WorkoutUebung.fromJson(Map<String, dynamic> json) => WorkoutUebung(
    clientId: json['clientId'] as String? ?? '',
    name: json['name'] as String? ?? '',
    targetSets: (json['targetSets'] as num?)?.toInt() ?? 3,
    repsMin: (json['repsMin'] as num?)?.toInt() ?? 8,
    repsMax: (json['repsMax'] as num?)?.toInt() ?? 12,
    weightKg: (json['weightKg'] as num?)?.toDouble(),
    restSec: (json['restSec'] as num?)?.toInt() ?? 90,
    blockClientId: json['blockClientId'] as String?,
    blockTyp: TrainingsBlockTyp.fromStorage(json['blockTyp'] as String?),
    blockPosition: (json['blockPosition'] as num?)?.toInt() ?? 0,
    gruppeKey: json['gruppeKey'] as String?,
    satzTyp: SatzTyp.fromStorage(json['satzTyp'] as String?),
    workSec: (json['workSec'] as num?)?.toInt(),
    intervalSec: (json['intervalSec'] as num?)?.toInt(),
    rounds: (json['rounds'] as num?)?.toInt(),
    durationMin: (json['durationMin'] as num?)?.toDouble(),
    coachText: json['coachText'] as String?,
  );
}

/// Validiert die Struktur und liefert alle Fehler statt nur des ersten.
List<String> validateWorkoutStructure(List<WorkoutUebung> uebungen) {
  final fehler = <String>[];
  if (uebungen.isEmpty) {
    fehler.add('Das Workout benötigt mindestens eine Übung.');
    return fehler;
  }
  final ids = <String>{};
  for (final uebung in uebungen) {
    if (uebung.clientId.trim().isEmpty) {
      fehler.add('Eine Übung besitzt keine eindeutige Client-ID.');
    } else if (!ids.add(uebung.clientId)) {
      fehler.add('Die Client-ID ${uebung.clientId} ist doppelt vergeben.');
    }
    if (uebung.name.trim().isEmpty) {
      fehler.add('Ein Übungsname fehlt.');
    } else if (uebung.name.trim().length > 200) {
      fehler.add('${uebung.name}: Der Übungsname ist zu lang.');
    }
    if (uebung.targetSets < 1 || uebung.targetSets > 30) {
      fehler.add(
        '${uebung.name}: Die Satzanzahl muss zwischen 1 und 30 liegen.',
      );
    }
    if (uebung.repsMin < 1 ||
        uebung.repsMax < uebung.repsMin ||
        uebung.repsMax > 200) {
      fehler.add('${uebung.name}: Der Wiederholungsbereich ist ungültig.');
    }
    if (uebung.restSec < 0 || uebung.restSec > 3600) {
      fehler.add(
        '${uebung.name}: Die Pause muss zwischen 0 und 3600 Sekunden liegen.',
      );
    }
    if (uebung.weightKg != null &&
        (uebung.weightKg! < 0 || uebung.weightKg! > 1000)) {
      fehler.add('${uebung.name}: Das Gewicht ist nicht plausibel.');
    }
    if ((uebung.gruppeKey?.length ?? 0) > 80) {
      fehler.add('${uebung.name}: Der Blockname ist zu lang.');
    }
    if ((uebung.coachText?.length ?? 0) > 4000) {
      fehler.add('${uebung.name}: Der Coach-Hinweis ist zu lang.');
    }
    if ((uebung.rounds ?? 1) > 10000) {
      fehler.add('${uebung.name}: Die Rundenanzahl ist zu groß.');
    }
    if (uebung.blockTyp == TrainingsBlockTyp.einzeln) continue;
    if (uebung.blockClientId == null || uebung.blockClientId!.trim().isEmpty) {
      fehler.add('${uebung.name}: Der Trainingsblock besitzt keine Client-ID.');
    } else if (uebung.blockClientId!.length > 80) {
      fehler.add('${uebung.name}: Die Block-ID ist zu lang.');
    }
    if (uebung.blockPosition < 0 || uebung.blockPosition > 1000) {
      fehler.add('${uebung.name}: Die Blockposition ist ungültig.');
    }
  }

  final gruppen = <String, List<WorkoutUebung>>{};
  for (final uebung in uebungen) {
    if (uebung.blockTyp == TrainingsBlockTyp.einzeln) continue;
    final key = uebung.blockClientId;
    if (key != null) gruppen.putIfAbsent(key, () => []).add(uebung);
  }
  for (final eintrag in gruppen.entries) {
    final block = eintrag.value;
    final typ = block.first.blockTyp;
    if (block.any((uebung) => uebung.blockTyp != typ)) {
      fehler.add(
        'Block ${eintrag.key}: Alle Übungen müssen denselben Blocktyp haben.',
      );
    }
    if ((typ == TrainingsBlockTyp.supersatz ||
            typ == TrainingsBlockTyp.zirkel) &&
        block.length < 2) {
      fehler.add(
        'Block ${eintrag.key}: $typ benötigt mindestens zwei Übungen.',
      );
    }
    final positionen = block.map((uebung) => uebung.blockPosition).toList();
    if (positionen.toSet().length != positionen.length) {
      fehler.add(
        'Block ${eintrag.key}: Blockpositionen sind doppelt vergeben.',
      );
    }
    if (typ == TrainingsBlockTyp.supersatz || typ == TrainingsBlockTyp.zirkel) {
      final saetze = block.map((uebung) => uebung.targetSets).toSet();
      if (saetze.length != 1) {
        fehler.add(
          'Block ${eintrag.key}: Alle Übungen benötigen dieselbe Rundenanzahl.',
        );
      }
    }
    if (typ == TrainingsBlockTyp.emom) {
      for (final uebung in block) {
        final intervall = uebung.intervalSec;
        final arbeit = uebung.workSec;
        if (intervall == null || intervall < 1 || intervall > 3600) {
          fehler.add(
            '${uebung.name}: EMOM benötigt ein Intervall von 1 bis 3600 Sekunden.',
          );
        }
        if (arbeit != null &&
            intervall != null &&
            (arbeit < 1 || arbeit > intervall)) {
          fehler.add(
            '${uebung.name}: Die Arbeitszeit darf das EMOM-Intervall nicht überschreiten.',
          );
        }
        if ((uebung.rounds == null || uebung.rounds! < 1) &&
            (uebung.durationMin == null || uebung.durationMin! <= 0)) {
          fehler.add('${uebung.name}: EMOM benötigt Runden oder eine Dauer.');
        }
      }
    }
    if (typ == TrainingsBlockTyp.amrap) {
      for (final uebung in block) {
        if (uebung.durationMin == null ||
            uebung.durationMin! <= 0 ||
            uebung.durationMin! > 180) {
          fehler.add(
            '${uebung.name}: AMRAP benötigt eine Dauer zwischen 0 und 180 Minuten.',
          );
        }
      }
      final dauer = block.map((uebung) => uebung.durationMin).toSet();
      if (dauer.length != 1) {
        fehler.add(
          'Block ${eintrag.key}: Alle AMRAP-Übungen benötigen dieselbe Dauer.',
        );
      }
    }
  }
  return fehler;
}

/// Sortiert nur innerhalb zusammengehöriger Blöcke. Die ursprüngliche
/// Reihenfolge einzelner Übungen und die Reihenfolge der Blöcke bleibt erhalten.
List<WorkoutUebung> sortWorkoutStructure(List<WorkoutUebung> uebungen) {
  final originalIndex = <String, int>{
    for (var i = 0; i < uebungen.length; i++) uebungen[i].clientId: i,
  };
  final blockStart = <String, int>{};
  for (final uebung in uebungen) {
    final blockId = uebung.blockClientId;
    if (blockId != null) {
      blockStart.putIfAbsent(blockId, () => originalIndex[uebung.clientId]!);
    }
  }
  int startVon(WorkoutUebung uebung) {
    final blockId = uebung.blockClientId;
    return blockId == null
        ? originalIndex[uebung.clientId]!
        : blockStart[blockId]!;
  }

  final kopie = List<WorkoutUebung>.of(uebungen);
  kopie.sort((a, b) {
    final start = startVon(a).compareTo(startVon(b));
    if (start != 0) return start;
    if (a.blockClientId != null && a.blockClientId == b.blockClientId) {
      final position = a.blockPosition.compareTo(b.blockPosition);
      if (position != 0) return position;
    }
    return originalIndex[a.clientId]!.compareTo(originalIndex[b.clientId]!);
  });
  return kopie;
}
