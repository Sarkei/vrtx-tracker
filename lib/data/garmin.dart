import 'dart:convert';

int? _int(Object? wert) {
  if (wert == null) return null;
  if (wert is int) return wert;
  if (wert is num) return wert.toInt();
  return int.tryParse(wert.toString()) ??
      double.tryParse(wert.toString())?.toInt();
}

double? _double(Object? wert) {
  if (wert == null) return null;
  if (wert is num) return wert.toDouble();
  return double.tryParse(wert.toString().replaceFirst(',', '.'));
}

String? _text(Object? wert) {
  if (wert == null) return null;
  final text = wert.toString().trim();
  return text.isEmpty ? null : text;
}

Iterable<Map<String, dynamic>> _mapListe(Object? roh) sync* {
  if (roh is! List) return;
  for (final eintrag in roh) {
    if (eintrag is Map) yield Map<String, dynamic>.from(eintrag);
  }
}

Map<String, dynamic> _map(Object? roh) {
  if (roh is Map) return Map<String, dynamic>.from(roh);
  if (roh is String && roh.trim().isNotEmpty) {
    try {
      final decodiert = jsonDecode(roh);
      if (decodiert is Map) return Map<String, dynamic>.from(decodiert);
    } catch (_) {
      // Ungültige Detaildaten werden nicht als Rohdump angezeigt.
    }
  }
  return <String, dynamic>{};
}

String garminDauer(int sekunden) {
  final absolut = sekunden.abs();
  final stunden = absolut ~/ 3600;
  final minuten = (absolut % 3600) ~/ 60;
  final rest = absolut % 60;
  final vorzeichen = sekunden < 0 ? '-' : '';
  if (stunden > 0) {
    return '$vorzeichen$stunden h ${minuten.toString().padLeft(2, '0')} min';
  }
  if (minuten > 0) {
    return '$vorzeichen$minuten min ${rest.toString().padLeft(2, '0')} s';
  }
  return '$vorzeichen$rest s';
}

class GarminEndpunktBericht {
  final String endpunkt;
  final bool ok;
  final String? fehler;
  final String? datum;

  const GarminEndpunktBericht({
    required this.endpunkt,
    required this.ok,
    this.fehler,
    this.datum,
  });

  factory GarminEndpunktBericht.fromJson(Map<String, dynamic> json) {
    return GarminEndpunktBericht(
      endpunkt: _text(json['endpunkt']) ?? 'Unbekannter Endpunkt',
      ok: json['ok'] == true,
      fehler: _text(json['fehler']),
      datum: _text(json['datum']),
    );
  }

  String get nameMitDatum => datum == null ? endpunkt : '$endpunkt ($datum)';
}

class GarminSyncErgebnis {
  final bool ok;
  final int tage;
  final int uebersprungen;
  final int aktivitaeten;
  final int? bestand;
  final String? bestandVon;
  final List<GarminEndpunktBericht> berichte;

  const GarminSyncErgebnis({
    required this.ok,
    required this.tage,
    required this.uebersprungen,
    required this.aktivitaeten,
    this.bestand,
    this.bestandVon,
    required this.berichte,
  });

  factory GarminSyncErgebnis.fromJson(Map<String, dynamic> json) {
    return GarminSyncErgebnis(
      ok: json['ok'] == true,
      tage: _int(json['tage']) ?? 0,
      uebersprungen: _int(json['uebersprungen']) ?? 0,
      aktivitaeten: _int(json['aktivitaeten']) ?? 0,
      bestand: _int(json['bestand']),
      bestandVon: _text(json['bestandVon']),
      berichte: _mapListe(json['berichte'])
          .map(GarminEndpunktBericht.fromJson)
          .toList(growable: false),
    );
  }

  List<GarminEndpunktBericht> get fehlerhafteBerichte =>
      berichte.where((bericht) => !bericht.ok).toList(growable: false);

  String? get _bestandVonFormatiert {
    final wert = bestandVon;
    if (wert == null) return null;
    final treffer = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(wert);
    if (treffer == null) return null;
    final jahr = int.parse(treffer.group(1)!);
    final monat = int.parse(treffer.group(2)!);
    final tag = int.parse(treffer.group(3)!);
    final datum = DateTime.utc(jahr, monat, tag);
    if (datum.year != jahr || datum.month != monat || datum.day != tag) {
      return null;
    }
    return '${treffer.group(3)}.${treffer.group(2)}.${treffer.group(1)}';
  }

  String get kurzmeldung {
    if (ok) {
      if (bestand == null) {
        final skip = uebersprungen == 0
            ? ''
            : uebersprungen == 1
            ? ' 1 frischer Tag übersprungen.'
            : ' $uebersprungen frische Tage übersprungen.';
        return 'Garmin synchronisiert: $tage ${tage == 1 ? 'Tag' : 'Tage'}, '
            '$aktivitaeten ${aktivitaeten == 1 ? 'Aktivität' : 'Aktivitäten'}.$skip';
      }
      final aktuell = uebersprungen == 0
          ? ''
          : uebersprungen == 1
          ? ' 1 frischer Tag war bereits aktuell und wurde nicht erneut geholt.'
          : ' $uebersprungen frische Tage waren bereits aktuell und wurden nicht erneut geholt.';
      final meldung =
          'Garmin synchronisiert: $tage ${tage == 1 ? 'Tag' : 'Tage'} neu geholt, '
          '$aktivitaeten ${aktivitaeten == 1 ? 'Aktivität' : 'Aktivitäten'}.$aktuell'
          ' Auf dem Server liegen $bestand ${bestand == 1 ? 'Tag' : 'Tage'} vor.';
      final aeltesterTag = _bestandVonFormatiert;
      return aeltesterTag == null
          ? meldung
          : '$meldung Ältester Tag: $aeltesterTag.';
    }
    final fehlerhafte = fehlerhafteBerichte;
    if (fehlerhafte.isEmpty) {
      return 'Garmin konnte nicht vollständig synchronisiert werden. Vorhandene Werte bleiben erhalten.';
    }
    final namen = fehlerhafte.map((bericht) => bericht.endpunkt).toSet();
    final genannt = namen.take(4).join(', ');
    final weiter = namen.length > 4 ? ' und ${namen.length - 4} weitere' : '';
    return 'Garmin-Teilsynchronisation: ${fehlerhafte.length} '
        '${fehlerhafte.length == 1 ? 'Endpunkt ist' : 'Endpunkte sind'} '
        'fehlgeschlagen ($genannt$weiter). Vorhandene Werte bleiben erhalten.';
  }
}

class GarminStatus {
  final bool verbunden;
  final String? datenBis;
  final String? letzteAktualisierung;
  final String? letzterSync;
  final String? letzterErfolg;
  final String? syncFehler;
  final List<GarminEndpunktBericht> bericht;

  const GarminStatus({
    required this.verbunden,
    this.datenBis,
    this.letzteAktualisierung,
    this.letzterSync,
    this.letzterErfolg,
    this.syncFehler,
    required this.bericht,
  });

  factory GarminStatus.fromJson(Map<String, dynamic> json) {
    return GarminStatus(
      verbunden: json['verbunden'] == true,
      datenBis: _text(json['datenBis']),
      letzteAktualisierung: _text(json['letzteAktualisierung']),
      letzterSync: _text(json['letzterSync']),
      letzterErfolg: _text(json['letzterErfolg']),
      syncFehler: _text(json['syncFehler']),
      bericht: _mapListe(json['bericht'])
          .map(GarminEndpunktBericht.fromJson)
          .toList(growable: false),
    );
  }

  List<GarminEndpunktBericht> get fehlerhafteBerichte =>
      bericht.where((eintrag) => !eintrag.ok).toList(growable: false);
}

class GarminReiheErgebnis {
  final int tage;
  final int schlafTage;
  final String? erstesDatum;
  final String? letztesDatum;

  const GarminReiheErgebnis({
    required this.tage,
    required this.schlafTage,
    this.erstesDatum,
    this.letztesDatum,
  });
}

class GarminDetailWert {
  final String label;
  final String wert;

  const GarminDetailWert(this.label, this.wert);
}

class _DetailDefinition {
  final List<String> schluessel;
  final String label;
  final String einheit;
  final double faktor;
  final int nachkommastellen;
  final bool alsDauer;

  const _DetailDefinition(
    this.schluessel,
    this.label, {
    this.einheit = '',
    this.faktor = 1,
    this.nachkommastellen = 0,
    this.alsDauer = false,
  });
}

const _detailDefinitionen = <_DetailDefinition>[
  _DetailDefinition(
    ['averageSpeed', 'avgSpeed', 'averageMovingSpeed'],
    'Ø Geschwindigkeit',
    einheit: 'km/h',
    faktor: 3.6,
    nachkommastellen: 1,
  ),
  _DetailDefinition(
    ['maxSpeed'],
    'Max. Geschwindigkeit',
    einheit: 'km/h',
    faktor: 3.6,
    nachkommastellen: 1,
  ),
  _DetailDefinition(
    ['elevationGain', 'totalElevationGain'],
    'Anstieg',
    einheit: 'm',
  ),
  _DetailDefinition(
    ['elevationLoss', 'totalElevationLoss'],
    'Abstieg',
    einheit: 'm',
  ),
  _DetailDefinition(['minElevation'], 'Tiefster Punkt', einheit: 'm'),
  _DetailDefinition(['maxElevation'], 'Höchster Punkt', einheit: 'm'),
  _DetailDefinition(['averagePower', 'avgPower'], 'Ø Leistung', einheit: 'W'),
  _DetailDefinition(['maxPower'], 'Max. Leistung', einheit: 'W'),
  _DetailDefinition(
    ['normalizedPower'],
    'Normalisierte Leistung',
    einheit: 'W',
  ),
  _DetailDefinition(
    ['averageCadence', 'averageRunningCadenceInStepsPerMinute'],
    'Ø Kadenz',
    einheit: 'spm',
  ),
  _DetailDefinition(
    ['maxCadence', 'maxRunningCadenceInStepsPerMinute'],
    'Max. Kadenz',
    einheit: 'spm',
  ),
  _DetailDefinition(['trainingEffect'], 'Trainingseffekt', nachkommastellen: 1),
  _DetailDefinition(
    ['aerobicTrainingEffect'],
    'Aerober Trainingseffekt',
    nachkommastellen: 1,
  ),
  _DetailDefinition(
    ['anaerobicTrainingEffect'],
    'Anaerober Trainingseffekt',
    nachkommastellen: 1,
  ),
  _DetailDefinition(['movingDuration'], 'Bewegungszeit', alsDauer: true),
  _DetailDefinition(['elapsedDuration'], 'Gesamtdauer', alsDauer: true),
  _DetailDefinition(
    ['calories', 'totalKilocalories'],
    'Kalorien',
    einheit: 'kcal',
  ),
  _DetailDefinition(['avgStress', 'averageStress'], 'Ø Stress'),
];

class GarminAktivitaet {
  final String id;
  final String name;
  final String typ;
  final DateTime? start;
  final int? dauerS;
  final int? distanzM;
  final int? kcal;
  final int? hfAvg;
  final int? hfMax;
  final Map<String, dynamic> details;
  final String? aktualisiert;

  const GarminAktivitaet({
    required this.id,
    required this.name,
    required this.typ,
    this.start,
    this.dauerS,
    this.distanzM,
    this.kcal,
    this.hfAvg,
    this.hfMax,
    required this.details,
    this.aktualisiert,
  });

  factory GarminAktivitaet.fromJson(Map<String, dynamic> json) {
    return GarminAktivitaet(
      id: _text(json['garmin_id']) ?? _text(json['id']) ?? '',
      name: _text(json['name']) ?? 'Garmin Aktivität',
      typ: _text(json['typ']) ?? '',
      start: DateTime.tryParse(_text(json['start_ts']) ?? ''),
      dauerS: _int(json['dauer_s']),
      distanzM: _int(json['distanz_m']),
      kcal: _int(json['kcal']),
      hfAvg: _int(json['hf_avg']),
      hfMax: _int(json['hf_max']),
      details: _map(json['details']),
      aktualisiert: _text(json['updated_at']),
    );
  }

  String get typLabel {
    final labels = <String, String>{
      'running': 'Laufen',
      'trail_running': 'Trailrunning',
      'treadmill_running': 'Laufband',
      'cycling': 'Radfahren',
      'road_biking': 'Rennenrad',
      'mountain_biking': 'Mountainbike',
      'swimming': 'Schwimmen',
      'pool_swimming': 'Schwimmbad',
      'strength_training': 'Krafttraining',
      'hiit': 'HIIT',
      'yoga': 'Yoga',
      'walking': 'Gehen',
      'hiking': 'Wandern',
    };
    return labels[typ] ?? typ.replaceAll('_', ' ');
  }

  List<GarminDetailWert> get detailWerte {
    final quellen = <Map<String, dynamic>>[details];
    for (final schluessel in ['summaryDTO', 'summary', 'activitySummaryDTO']) {
      final verschachtelt = details[schluessel];
      if (verschachtelt is Map) {
        quellen.add(Map<String, dynamic>.from(verschachtelt));
      }
    }

    final ergebnis = <GarminDetailWert>[];
    definitionen:
    for (final definition in _detailDefinitionen) {
      for (final quelle in quellen) {
        for (final schluessel in definition.schluessel) {
          final zahl = _double(quelle[schluessel]);
          if (zahl == null) continue;
          final wert = definition.alsDauer
              ? garminDauer(zahl.round())
              : '${(zahl * definition.faktor).toStringAsFixed(definition.nachkommastellen)}'
                    '${definition.einheit.isEmpty ? '' : ' ${definition.einheit}'}';
          ergebnis.add(GarminDetailWert(definition.label, wert));
          continue definitionen;
        }
      }
    }

    final pulswerte = details['heartRate'];
    if (pulswerte is List) {
      final werte = <double>[];
      for (final eintrag in pulswerte) {
        if (eintrag is! Map) continue;
        final hf = _double(eintrag['heartRate']);
        if (hf != null) werte.add(hf);
      }
      if (werte.isNotEmpty) {
        if (hfAvg == null) {
          final schnitt = werte.reduce((a, b) => a + b) / werte.length;
          ergebnis.add(
            GarminDetailWert('Ø HF aus Details', '${schnitt.round()} bpm'),
          );
        }
        if (hfMax == null) {
          final maximum = werte.reduce((a, b) => a > b ? a : b);
          ergebnis.add(
            GarminDetailWert('Max. HF aus Details', '${maximum.round()} bpm'),
          );
        }
      }
    }
    return ergebnis;
  }
}

List<GarminAktivitaet> garminAktivitaetenAusJson(Map<String, dynamic> json) {
  return _mapListe(json['aktivitaeten'])
      .map(GarminAktivitaet.fromJson)
      .where((aktivitaet) => aktivitaet.id.isNotEmpty)
      .toList(growable: false);
}
