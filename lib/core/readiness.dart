/// Erklärbare, regelbasierte Trainingsempfehlung. Das Modul diagnostiziert
/// keine Krankheit und ersetzt keine medizinische Abklärung.
library;

enum ReadinessEmpfehlung { keineDaten, normal, reduzieren, verschieben, pause }

class ReadinessInput {
  final Duration? schlafDauer;
  final int? schlafQualitaet;
  final int? stress;
  final int? muskelkater;
  final int? garminReadiness;
  final Set<String> symptome;

  /// Zeitstempel der manuellen Angaben. Garmin besitzt einen eigenen Stand.
  final DateTime? datenStand;
  final DateTime? garminDatenStand;
  final DateTime jetzt;

  const ReadinessInput({
    this.schlafDauer,
    this.schlafQualitaet,
    this.stress,
    this.muskelkater,
    this.garminReadiness,
    this.symptome = const <String>{},
    this.datenStand,
    this.garminDatenStand,
    required this.jetzt,
  });

  bool get hatKeineAngaben =>
      schlafDauer == null &&
      schlafQualitaet == null &&
      stress == null &&
      muskelkater == null &&
      garminReadiness == null &&
      symptome.isEmpty;

  bool get hatManuelleAngaben =>
      schlafDauer != null ||
      schlafQualitaet != null ||
      stress != null ||
      muskelkater != null ||
      symptome.isNotEmpty;
}

class ReadinessResult {
  final int? score;
  final ReadinessEmpfehlung empfehlung;
  final List<String> gruende;
  final bool bestaetigungErforderlich;
  final bool datenVeraltet;

  const ReadinessResult({
    required this.score,
    required this.empfehlung,
    required this.gruende,
    required this.bestaetigungErforderlich,
    required this.datenVeraltet,
  });

  String get empfehlungLabel => switch (empfehlung) {
    ReadinessEmpfehlung.keineDaten => 'Keine automatische Anpassung',
    ReadinessEmpfehlung.normal => 'Wie geplant trainieren',
    ReadinessEmpfehlung.reduzieren => 'Intensität oder Umfang reduzieren',
    ReadinessEmpfehlung.verschieben =>
      'Einheit auf einen späteren Tag verschieben',
    ReadinessEmpfehlung.pause => 'Heute pausieren',
  };
}

const _warnSymptome = <String>{
  'fieber',
  'brustschmerz',
  'atemnot',
  'schwindel',
};
const _infektSymptome = <String>{
  'husten',
  'halsschmerzen',
  'erkältung',
  'schnupfen',
};

ReadinessResult evaluateReadiness(ReadinessInput input) {
  bool istVeraltet(DateTime? stand) =>
      stand != null && input.jetzt.difference(stand).inMinutes.abs() > 24 * 60;

  final manuellVeraltet =
      input.hatManuelleAngaben && istVeraltet(input.datenStand);
  // Alte Aufrufer ohne manuelle Angaben durften denselben Stand für Garmin
  // nutzen. Bei gemischten Quellen wird niemals der manuelle Stand auf Garmin
  // übertragen; ein fehlender Garmin-Zeitstempel macht den Wert unbrauchbar.
  final garminStand =
      input.garminDatenStand ??
      (input.hatManuelleAngaben ? null : input.datenStand);
  final garminVeraltet =
      input.garminReadiness != null &&
      (garminStand == null || istVeraltet(garminStand));
  final veraltet = manuellVeraltet || garminVeraltet;
  final hatAktuelleManuelleAngaben =
      input.hatManuelleAngaben && !manuellVeraltet;
  final hatAktuelleGarminAngabe =
      input.garminReadiness != null && !garminVeraltet;
  final gruende = <String>[];
  if (manuellVeraltet) {
    gruende.add(
      'Die manuellen Angaben sind älter als 24 Stunden und werden nicht als aktuelle Tagesform gewertet.',
    );
  }
  if (garminVeraltet) {
    gruende.add(
      garminStand == null
          ? 'Der Garmin-Readiness-Wert hat keinen eigenen Zeitstempel und wird nicht als aktuelle Tagesform gewertet.'
          : 'Die Garmin-Daten sind älter als 24 Stunden und werden nicht als aktuelle Tagesform gewertet.',
    );
  }
  if (!hatAktuelleManuelleAngaben && !hatAktuelleGarminAngabe) {
    if (gruende.isEmpty) {
      gruende.add('Es liegen keine aktuellen Tagesformdaten vor.');
    }
    return ReadinessResult(
      score: null,
      empfehlung: ReadinessEmpfehlung.keineDaten,
      gruende: gruende,
      bestaetigungErforderlich: false,
      datenVeraltet: veraltet,
    );
  }

  final symptome = hatAktuelleManuelleAngaben
      ? input.symptome
      : const <String>{};
  final warnSymptom = symptome.any(_warnSymptome.contains);
  final infektSymptom = symptome.any(_infektSymptome.contains);
  if (warnSymptom) {
    gruende.add(
      'Ein angegebenes Warnsymptom erfordert eine konservative Pause. Lass die Beschwerden medizinisch abklären.',
    );
  } else if (infektSymptom) {
    gruende.add(
      'Angegebene Infektanzeichen sprechen gegen eine intensive Einheit.',
    );
  }

  var score = 100;
  final schlaf = hatAktuelleManuelleAngaben ? input.schlafDauer : null;
  if (schlaf != null) {
    final stunden = schlaf.inMinutes / 60;
    if (stunden < 5) {
      score -= 35;
      gruende.add('Die Schlafdauer liegt unter fünf Stunden.');
    } else if (stunden < 6) {
      score -= 25;
      gruende.add('Die Schlafdauer liegt unter sechs Stunden.');
    } else if (stunden < 7) {
      score -= 12;
      gruende.add('Die Schlafdauer liegt unter sieben Stunden.');
    }
  }
  final qualitaet = hatAktuelleManuelleAngaben ? input.schlafQualitaet : null;
  if (qualitaet != null) {
    final wert = qualitaet.clamp(1, 5);
    if (wert <= 2) {
      score -= 25;
      gruende.add('Die subjektive Schlafqualität ist schlecht.');
    } else if (wert == 3) {
      score -= 10;
      gruende.add('Die subjektive Schlafqualität ist mittelmäßig.');
    }
  }
  final stress = hatAktuelleManuelleAngaben ? input.stress : null;
  if (stress != null && stress.clamp(1, 5) >= 4) {
    score -= 18;
    gruende.add('Der angegebene Stress ist hoch.');
  }
  final kater = hatAktuelleManuelleAngaben ? input.muskelkater : null;
  if (kater != null && kater.clamp(1, 5) >= 4) {
    score -= 18;
    gruende.add('Der angegebene Muskelkater ist stark.');
  }
  final garmin = input.garminReadiness;
  if (garmin != null && hatAktuelleGarminAngabe) {
    if (garmin < 40) {
      score -= 30;
      gruende.add('Der Garmin-Readiness-Wert ist niedrig.');
    } else if (garmin < 60) {
      score -= 15;
      gruende.add('Der Garmin-Readiness-Wert ist mittelmäßig.');
    }
  }
  if (warnSymptom) score = _min(score, 25);
  if (infektSymptom && !warnSymptom) score = _min(score, 55);
  score = score.clamp(0, 100);

  var empfehlung = ReadinessEmpfehlung.normal;
  if (warnSymptom || score < 35) {
    empfehlung = ReadinessEmpfehlung.pause;
  } else if (infektSymptom || score < 50) {
    empfehlung = ReadinessEmpfehlung.verschieben;
  } else if (score < 70) {
    empfehlung = ReadinessEmpfehlung.reduzieren;
  }
  if (gruende.isEmpty) {
    gruende.add('Die vorhandenen Werte zeigen keine relevante Abweichung.');
  }
  return ReadinessResult(
    score: score,
    empfehlung: empfehlung,
    gruende: List.unmodifiable(gruende),
    bestaetigungErforderlich:
        empfehlung != ReadinessEmpfehlung.normal &&
        empfehlung != ReadinessEmpfehlung.keineDaten,
    datenVeraltet: veraltet,
  );
}

int _min(int a, int b) => a < b ? a : b;

/// Erzeugt einen konservativen Cardio-Planvorschlag. Die Entscheidung bleibt
/// beim Nutzer und wird nicht stillschweigend auf bestehende Pläne angewandt.
ReadinessPlanVorschlag proposeCardioAdjustment({
  required ReadinessResult readiness,
  required Duration geplanteDauer,
  required double geplanteDistanzM,
}) {
  switch (readiness.empfehlung) {
    case ReadinessEmpfehlung.keineDaten:
    case ReadinessEmpfehlung.normal:
      return const ReadinessPlanVorschlag(
        dauerFaktor: 1,
        distanzFaktor: 1,
        verschiebenUmTage: 0,
        pause: false,
      );
    case ReadinessEmpfehlung.reduzieren:
      return const ReadinessPlanVorschlag(
        dauerFaktor: 0.75,
        distanzFaktor: 0.75,
        verschiebenUmTage: 0,
        pause: false,
      );
    case ReadinessEmpfehlung.verschieben:
      return const ReadinessPlanVorschlag(
        dauerFaktor: 1,
        distanzFaktor: 1,
        verschiebenUmTage: 1,
        pause: false,
      );
    case ReadinessEmpfehlung.pause:
      return ReadinessPlanVorschlag(
        dauerFaktor: 0,
        distanzFaktor: 0,
        verschiebenUmTage: 0,
        pause: true,
        schlagwort: geplanteDauer.inMinutes > 0 || geplanteDistanzM > 0
            ? 'Die geplante Einheit sollte heute entfallen.'
            : 'Heute sollte keine intensive Einheit geplant werden.',
      );
  }
}

class ReadinessPlanVorschlag {
  final double dauerFaktor;
  final double distanzFaktor;
  final int verschiebenUmTage;
  final bool pause;
  final String? schlagwort;

  const ReadinessPlanVorschlag({
    required this.dauerFaktor,
    required this.distanzFaktor,
    required this.verschiebenUmTage,
    required this.pause,
    this.schlagwort,
  });
}
