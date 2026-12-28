import 'dart:math' as math;

///Fachlich reine Trainingslogik. Alle Empfehlungen sind regelbasiert,
///nachvollziehbar und ersetzen keine medizinische Beurteilung.

enum PlanZiel { allgemein, muskelaufbau, kraft, ausdauer }

enum Erfahrung { einsteiger, fortgeschritten, erfahren }

class UebungsInfo {
  final String name;
  final String muskelgruppe;
  final String equipment;
  final String fokus;
  final bool unterkoerper;
  final List<String> alternativen;
  final String hinweis;

  const UebungsInfo({
    required this.name,
    required this.muskelgruppe,
    required this.equipment,
    required this.fokus,
    required this.unterkoerper,
    this.alternativen = const [],
    this.hinweis = '',
  });
}

const standardUebungen = <UebungsInfo>[
  UebungsInfo(
    name: 'Kniebeuge',
    muskelgruppe: 'Beine',
    equipment: 'Langhantel',
    fokus: 'unterkoerper',
    unterkoerper: true,
    alternativen: ['Goblet Squat', 'Beinpresse'],
    hinweis: 'Kontrollierte Tiefe, ganzer Fuß bleibt am Boden.',
  ),
  UebungsInfo(
    name: 'Goblet Squat',
    muskelgruppe: 'Beine',
    equipment: 'Kurzhantel',
    fokus: 'unterkoerper',
    unterkoerper: true,
    alternativen: ['Kniebeuge', 'Beinpresse'],
  ),
  UebungsInfo(
    name: 'Beinpresse',
    muskelgruppe: 'Beine',
    equipment: 'Gerät',
    fokus: 'unterkoerper',
    unterkoerper: true,
    alternativen: ['Kniebeuge', 'Goblet Squat'],
  ),
  UebungsInfo(
    name: 'Kreuzheben',
    muskelgruppe: 'Rücken und Beine',
    equipment: 'Langhantel',
    fokus: 'unterkoerper',
    unterkoerper: true,
    alternativen: ['Rumänisches Kreuzheben'],
    hinweis: 'Rücken neutral, Stange nah am Körper.',
  ),
  UebungsInfo(
    name: 'Rumänisches Kreuzheben',
    muskelgruppe: 'Hüfte und Beine',
    equipment: 'Langhantel',
    fokus: 'unterkoerper',
    unterkoerper: true,
    alternativen: ['Kreuzheben'],
  ),
  UebungsInfo(
    name: 'Beinbeuger',
    muskelgruppe: 'Hintere Oberschenkel',
    equipment: 'Gerät',
    fokus: 'unterkoerper',
    unterkoerper: true,
  ),
  UebungsInfo(
    name: 'Wadenheben',
    muskelgruppe: 'Waden',
    equipment: 'Gerät',
    fokus: 'unterkoerper',
    unterkoerper: true,
  ),
  UebungsInfo(
    name: 'Bankdrücken',
    muskelgruppe: 'Brust',
    equipment: 'Langhantel',
    fokus: 'druecken',
    unterkoerper: false,
    alternativen: ['Kurzhantel Bankdrücken', 'Liegestütz'],
  ),
  UebungsInfo(
    name: 'Kurzhantel Bankdrücken',
    muskelgruppe: 'Brust',
    equipment: 'Kurzhantel',
    fokus: 'druecken',
    unterkoerper: false,
    alternativen: ['Bankdrücken', 'Liegestütz'],
  ),
  UebungsInfo(
    name: 'Liegestütz',
    muskelgruppe: 'Brust',
    equipment: 'Eigengewicht',
    fokus: 'druecken',
    unterkoerper: false,
    alternativen: ['Kurzhantel Bankdrücken'],
  ),
  UebungsInfo(
    name: 'Schulterdrücken',
    muskelgruppe: 'Schultern',
    equipment: 'Kurzhantel',
    fokus: 'druecken',
    unterkoerper: false,
    alternativen: ['Schulterdrücken Maschine'],
  ),
  UebungsInfo(
    name: 'Schulterdrücken Maschine',
    muskelgruppe: 'Schultern',
    equipment: 'Gerät',
    fokus: 'druecken',
    unterkoerper: false,
  ),
  UebungsInfo(
    name: 'Seitheben',
    muskelgruppe: 'Schultern',
    equipment: 'Kurzhantel',
    fokus: 'druecken',
    unterkoerper: false,
  ),
  UebungsInfo(
    name: 'Trizepsdrücken',
    muskelgruppe: 'Trizeps',
    equipment: 'Kabel',
    fokus: 'druecken',
    unterkoerper: false,
  ),
  UebungsInfo(
    name: 'Klimmzug',
    muskelgruppe: 'Rücken',
    equipment: 'Eigengewicht',
    fokus: 'ziehen',
    unterkoerper: false,
    alternativen: ['Latzug'],
  ),
  UebungsInfo(
    name: 'Latzug',
    muskelgruppe: 'Rücken',
    equipment: 'Kabel',
    fokus: 'ziehen',
    unterkoerper: false,
    alternativen: ['Klimmzug'],
  ),
  UebungsInfo(
    name: 'Kurzhantelrudern',
    muskelgruppe: 'Rücken',
    equipment: 'Kurzhantel',
    fokus: 'ziehen',
    unterkoerper: false,
    alternativen: ['Kabelrudern'],
  ),
  UebungsInfo(
    name: 'Kabelrudern',
    muskelgruppe: 'Rücken',
    equipment: 'Kabel',
    fokus: 'ziehen',
    unterkoerper: false,
    alternativen: ['Kurzhantelrudern'],
  ),
  UebungsInfo(
    name: 'Face Pull',
    muskelgruppe: 'Hintere Schultern',
    equipment: 'Kabel',
    fokus: 'ziehen',
    unterkoerper: false,
  ),
  UebungsInfo(
    name: 'Bizepscurls',
    muskelgruppe: 'Bizeps',
    equipment: 'Kurzhantel',
    fokus: 'ziehen',
    unterkoerper: false,
  ),
  UebungsInfo(
    name: 'Plank',
    muskelgruppe: 'Rumpf',
    equipment: 'Eigengewicht',
    fokus: 'rumpf',
    unterkoerper: false,
  ),
  UebungsInfo(
    name: 'Dead Bug',
    muskelgruppe: 'Rumpf',
    equipment: 'Eigengewicht',
    fokus: 'rumpf',
    unterkoerper: false,
  ),
  UebungsInfo(
    name: 'Pallof Press',
    muskelgruppe: 'Rumpf',
    equipment: 'Kabel',
    fokus: 'rumpf',
    unterkoerper: false,
  ),
  UebungsInfo(
    name: 'Ausfallschritt',
    muskelgruppe: 'Beine',
    equipment: 'Eigengewicht',
    fokus: 'unterkoerper',
    unterkoerper: true,
    alternativen: ['Goblet Squat'],
  ),
];

class GeneratorKonfiguration {
  final PlanZiel ziel;
  final Erfahrung erfahrung;
  final int tageProWoche;
  final int minutenProEinheit;
  final Set<String> equipment;

  const GeneratorKonfiguration({
    required this.ziel,
    required this.erfahrung,
    required this.tageProWoche,
    required this.minutenProEinheit,
    required this.equipment,
  });

  String? validieren() {
    if (tageProWoche < 2 || tageProWoche > 6) {
      return 'Bitte wähle zwischen zwei und sechs Trainingstagen.';
    }
    if (minutenProEinheit < 20 || minutenProEinheit > 120) {
      return 'Bitte wähle zwischen 20 und 120 Minuten pro Einheit.';
    }
    return null;
  }
}

class GenerierteUebung {
  final String name;
  final String muskelgruppe;
  final int saetze;
  final int repetitionenMin;
  final int repetitionenMax;
  final int pauseSekunden;
  final String? rpeZiel;

  const GenerierteUebung({
    required this.name,
    required this.muskelgruppe,
    required this.saetze,
    required this.repetitionenMin,
    required this.repetitionenMax,
    required this.pauseSekunden,
    this.rpeZiel,
  });
}

class GeneriertesWorkout {
  final String name;
  final String fokus;
  final List<GenerierteUebung> uebungen;
  final int geschaetzteMinuten;

  const GeneriertesWorkout({
    required this.name,
    required this.fokus,
    required this.uebungen,
    required this.geschaetzteMinuten,
  });
}

class TrainingsGenerator {
  List<GeneriertesWorkout> erzeugen(GeneratorKonfiguration k) {
    final fehler = k.validieren();
    if (fehler != null) throw ArgumentError(fehler);
    final verfuegbar = standardUebungen.where((u) {
      return u.equipment == 'Eigengewicht' || k.equipment.contains(u.equipment);
    }).toList();
    final splits = _splits(k.tageProWoche, k.erfahrung);
    return List.generate(splits.length, (index) {
      final split = splits[index];
      final namen = _namenFuerSplit(split, index);
      final maxUebungen = math.max(3, math.min(8, k.minutenProEinheit ~/ 8));
      final ausgewaehlt = _uebungenFuerSplit(verfuegbar, split, maxUebungen);
      final uebungen = <GenerierteUebung>[];
      for (var i = 0; i < ausgewaehlt.length; i++) {
        final u = ausgewaehlt[i];
        final haupt = i < 2;
        final saetze = _saetze(k, haupt: haupt, index: i);
        final reps = _repetitionenziel(k.ziel, haupt: haupt);
        uebungen.add(
          GenerierteUebung(
            name: u.name,
            muskelgruppe: u.muskelgruppe,
            saetze: saetze,
            repetitionenMin: reps.$1,
            repetitionenMax: reps.$2,
            pauseSekunden: haupt ? (k.ziel == PlanZiel.kraft ? 180 : 120) : 75,
            rpeZiel: k.ziel == PlanZiel.kraft ? '7–8' : '8–9',
          ),
        );
      }
      final minuten =
          5 +
          uebungen.fold<int>(0, (summe, u) {
            return summe + ((u.saetze * (45 + u.pauseSekunden)) ~/ 60);
          });
      return GeneriertesWorkout(
        name: namen.$1,
        fokus: namen.$2,
        uebungen: uebungen,
        geschaetzteMinuten: minuten,
      );
    });
  }

  List<String> _splits(int tage, Erfahrung erfahrung) {
    if (tage == 2) return ['ganzkoerper_a', 'ganzkoerper_b'];
    if (tage == 3 && erfahrung == Erfahrung.einsteiger) {
      return ['ganzkoerper_a', 'ganzkoerper_b', 'ganzkoerper_c'];
    }
    if (tage == 3) return ['druecken', 'ziehen', 'unterkoerper'];
    if (tage == 4) {
      return [
        'oberkoerper_a',
        'unterkoerper',
        'oberkoerper_b',
        'ganzkoerper_c',
      ];
    }
    final basis = [
      'druecken',
      'ziehen',
      'unterkoerper',
      'oberkoerper_a',
      'ganzkoerper_c',
      'rumpf_mobilitaet',
    ];
    return basis.take(tage).toList();
  }

  (String, String) _namenFuerSplit(String split, int index) {
    switch (split) {
      case 'druecken':
        return ('Push ${index + 1}', 'Brust, Schultern und Trizeps');
      case 'ziehen':
        return ('Pull ${index + 1}', 'Rücken und Bizeps');
      case 'unterkoerper':
        return ('Legs ${index + 1}', 'Beine und Hüfte');
      case 'oberkoerper_a':
        return ('Oberkörper A', 'Drücken und Ziehen');
      case 'oberkoerper_b':
        return ('Oberkörper B', 'Drücken und Ziehen');
      case 'rumpf_mobilitaet':
        return ('Rumpf und Mobilität', 'Rumpf, Kontrolle und Beweglichkeit');
      case 'ganzkoerper_b':
        return ('Ganzkörper B', 'Alternative Bewegungsmuster');
      case 'ganzkoerper_c':
        return ('Ganzkörper C', 'Kraft und Rumpf');
      default:
        return ('Ganzkörper A', 'Grundlegende Bewegungsmuster');
    }
  }

  List<UebungsInfo> _uebungenFuerSplit(
    List<UebungsInfo> verfuegbar,
    String split,
    int max,
  ) {
    bool passt(UebungsInfo u) {
      if (split == 'druecken') return u.fokus == 'druecken';
      if (split == 'ziehen') return u.fokus == 'ziehen';
      if (split == 'unterkoerper') return u.fokus == 'unterkoerper';
      if (split == 'rumpf_mobilitaet') {
        return u.fokus == 'rumpf' || u.fokus == 'unterkoerper';
      }
      if (split.startsWith('oberkoerper')) return u.fokus != 'unterkoerper';
      return true;
    }

    var auswahl = verfuegbar.where(passt).take(max).toList();
    if (auswahl.length < math.min(3, max)) {
      for (final u in verfuegbar) {
        if (!auswahl.contains(u)) auswahl.add(u);
        if (auswahl.length >= math.min(3, max)) break;
      }
    }
    return auswahl;
  }

  int _saetze(
    GeneratorKonfiguration k, {
    required bool haupt,
    required int index,
  }) {
    var saetze = k.erfahrung == Erfahrung.einsteiger ? 2 : 3;
    if (k.ziel == PlanZiel.kraft && haupt) {
      saetze = k.erfahrung == Erfahrung.erfahren ? 5 : 4;
    }
    if (!haupt && k.minutenProEinheit < 45) saetze = 2;
    if (index >= 5) saetze = math.max(2, saetze - 1);
    return saetze;
  }

  (int, int) _repetitionenziel(PlanZiel ziel, {required bool haupt}) {
    if (ziel == PlanZiel.kraft && haupt) return (4, 6);
    if (ziel == PlanZiel.ausdauer) return (12, 15);
    if (ziel == PlanZiel.muskelaufbau) return haupt ? (6, 10) : (10, 15);
    return haupt ? (8, 10) : (10, 12);
  }
}

class TrainingsFeedback {
  final double? schlafStunden;
  final int? readiness;
  final int muskelkater;
  final int schmerzen;
  final int harteWochenInFolge;

  const TrainingsFeedback({
    this.schlafStunden,
    this.readiness,
    this.muskelkater = 0,
    this.schmerzen = 0,
    this.harteWochenInFolge = 0,
  });
}

class AdaptiveEmpfehlung {
  final double volumenFaktor;
  final bool deload;
  final bool pauseEmpfohlen;
  final int pauseSekunden;
  final String titel;
  final String begruendung;

  const AdaptiveEmpfehlung({
    required this.volumenFaktor,
    required this.deload,
    required this.pauseEmpfohlen,
    required this.pauseSekunden,
    required this.titel,
    required this.begruendung,
  });
}

AdaptiveEmpfehlung adaptiveEmpfehlung(TrainingsFeedback f) {
  if (f.schmerzen >= 7) {
    return const AdaptiveEmpfehlung(
      volumenFaktor: 0,
      deload: true,
      pauseEmpfohlen: true,
      pauseSekunden: 0,
      titel: 'Training pausieren',
      begruendung: 'Starke Schmerzen sind ein Stoppsignal. Belaste die Region nicht weiter und lass die Ursache bei Bedarf medizinisch abklären.',
    );
  }
  final readiness = f.readiness;
  final wenigSchlaf = (f.schlafStunden ?? 7) < 5;
  if (f.schmerzen >= 4 ||
      f.muskelkater >= 8 ||
      wenigSchlaf ||
      (readiness != null && readiness < 40) ||
      f.harteWochenInFolge >= 5) {
    return AdaptiveEmpfehlung(
      volumenFaktor: f.schmerzen >= 4 ? 0.5 : 0.6,
      deload: true,
      pauseEmpfohlen: f.schmerzen >= 4,
      pauseSekunden: 180,
      titel: 'Deutlich reduzieren',
      begruendung: 'Schmerz, hohe Ermüdung, wenig Schlaf oder mehrere harte Wochen sprechen für einen Deload. Umfang und Last werden reduziert.',
    );
  }
  if (f.muskelkater >= 5 ||
      (readiness != null && readiness < 60) ||
      (f.schlafStunden ?? 7) < 6.5) {
    return const AdaptiveEmpfehlung(
      volumenFaktor: 0.8,
      deload: false,
      pauseEmpfohlen: false,
      pauseSekunden: 150,
      titel: 'Kontrolliert trainieren',
      begruendung: 'Die heutigen Erholungsdaten sind gemischt. Ein Satz weniger und längere Pausen begrenzen die Zusatzermüdung.',
    );
  }
  return const AdaptiveEmpfehlung(
    volumenFaktor: 1,
    deload: false,
    pauseEmpfohlen: false,
    pauseSekunden: 90,
    titel: 'Plan wie vorgesehen',
    begruendung: 'Die vorliegenden Erholungsdaten sprechen nicht für eine Reduktion. Steigere nur bei sauberer Ausführung und passendem RPE.',
  );
}

class OverloadErgebnis {
  final double gewichtKg;
  final int repetitionen;
  final bool gesteigert;
  final String begruendung;

  const OverloadErgebnis({
    required this.gewichtKg,
    required this.repetitionen,
    required this.gesteigert,
    required this.begruendung,
  });
}

OverloadErgebnis progressiveOverload({
  required double aktuellesGewicht,
  required int erreichteWiederholungen,
  required int zielWiederholungen,
  required double rpe,
  required bool unterkoerper,
  required AdaptiveEmpfehlung empfehlung,
}) {
  if (empfehlung.pauseEmpfohlen || empfehlung.volumenFaktor < 1) {
    return OverloadErgebnis(
      gewichtKg: aktuellesGewicht,
      repetitionen: erreichteWiederholungen,
      gesteigert: false,
      begruendung: empfehlung.begruendung,
    );
  }
  if (erreichteWiederholungen >= zielWiederholungen && rpe > 0 && rpe <= 8) {
    final schritt = unterkoerper ? 2.5 : 1.25;
    final neu = (aktuellesGewicht + schritt) * 2;
    return OverloadErgebnis(
      gewichtKg: (neu.roundToDouble()) / 2,
      repetitionen: math.max(1, zielWiederholungen - 2),
      gesteigert: true,
      begruendung:
          'Zielwiederholungen bei RPE ${rpe.toStringAsFixed(1)} erreicht. Die Last steigt moderat, die Wiederholungen beginnen wieder niedriger.',
    );
  }
  if (erreichteWiederholungen < zielWiederholungen && rpe >= 9.5) {
    return OverloadErgebnis(
      gewichtKg: math.max(0, aktuellesGewicht * 0.95),
      repetitionen: erreichteWiederholungen,
      gesteigert: false,
      begruendung: 'Das Ziel wurde bei sehr hohem RPE verfehlt. Die Last wird leicht reduziert, statt die Ausführung zu erzwingen.',
    );
  }
  return OverloadErgebnis(
    gewichtKg: aktuellesGewicht,
    repetitionen: erreichteWiederholungen + 1,
    gesteigert: false,
    begruendung: 'Zunächst eine kontrollierte Wiederholung mehr anstreben. Eine Laststeigerung erfolgt erst am oberen Wiederholungsende.',
  );
}

/// Verteilt Trainingstage mit Ruhetagen ueber die Kalenderwoche.
/// Die Rückgabe verwendet Dart-Wochentage: Montag 1 bis Sonntag 7.
List<int> generatorWochentage(int tageProWoche) {
  final tage = switch (tageProWoche) {
    2 => const [1, 4],
    3 => const [1, 3, 5],
    4 => const [1, 2, 4, 5],
    5 => const [1, 2, 3, 5, 6],
    6 => const [1, 2, 3, 4, 5, 6],
    _ => throw ArgumentError('Unterstuetzt werden 2 bis 6 Trainingstage.'),
  };
  return List<int>.unmodifiable(tage);
}
