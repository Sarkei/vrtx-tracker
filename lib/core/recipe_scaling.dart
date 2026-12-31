/// Rezeptskalierung auf Basis der vorhandenen MealTemplateItems.
/// Fehlende Nährwerte bleiben null und blockieren das Tracking mit einem
/// ausdrücklichen Fehler, statt still als 0 kcal interpretiert zu werden.
library;

import 'ernaehrung_entwurf.dart';

class RezeptZutat {
  final int? foodId;
  final String name;
  final double? gramm;
  final double? portionAmount;
  final String? portionUnit;
  final double? kcal;
  final double? eiweiss;
  final double? kohlenhydrate;
  final double? fett;
  final double? ballaststoffe;
  final double? zucker;
  final double? salz;
  final String quelle;
  final double? kiKonfidenz;
  final String? kiHinweis;
  final int sortIndex;

  const RezeptZutat({
    this.foodId,
    required this.name,
    required this.kcal,
    this.gramm,
    this.portionAmount,
    this.portionUnit,
    this.eiweiss,
    this.kohlenhydrate,
    this.fett,
    this.ballaststoffe,
    this.zucker,
    this.salz,
    this.quelle = 'manuell',
    this.kiKonfidenz,
    this.kiHinweis,
    this.sortIndex = 0,
  });

  factory RezeptZutat.fromEntwurf(
    ErnaehrungEntwurf entwurf, {
    int? foodId,
    int sortIndex = 0,
  }) => RezeptZutat(
    foodId: foodId,
    name: entwurf.name,
    gramm: entwurf.gramm,
    portionAmount: entwurf.portionAmount,
    portionUnit: entwurf.portionUnit,
    kcal: entwurf.kcal,
    eiweiss: entwurf.eiweiss,
    kohlenhydrate: entwurf.kohlenhydrate,
    fett: entwurf.fett,
    ballaststoffe: entwurf.ballaststoffe,
    zucker: entwurf.zucker,
    salz: entwurf.salz,
    quelle: entwurf.quelle,
    kiKonfidenz: entwurf.kiKonfidenz,
    kiHinweis: entwurf.kiHinweis,
    sortIndex: sortIndex,
  );

  ErnaehrungEntwurf toEntwurf() => ErnaehrungEntwurf(
    name: name,
    gramm: gramm,
    portionAmount: portionAmount,
    portionUnit: portionUnit,
    kcal: kcal,
    eiweiss: eiweiss,
    kohlenhydrate: kohlenhydrate,
    fett: fett,
    ballaststoffe: ballaststoffe,
    zucker: zucker,
    salz: salz,
    quelle: quelle,
    kiKonfidenz: kiKonfidenz,
    kiHinweis: kiHinweis,
  );

  RezeptZutat skalieren(double faktor) => RezeptZutat(
    foodId: foodId,
    name: name,
    gramm: _scale(gramm, faktor),
    portionAmount: _scale(portionAmount, faktor),
    portionUnit: portionUnit,
    kcal: _scale(kcal, faktor),
    eiweiss: _scale(eiweiss, faktor),
    kohlenhydrate: _scale(kohlenhydrate, faktor),
    fett: _scale(fett, faktor),
    ballaststoffe: _scale(ballaststoffe, faktor),
    zucker: _scale(zucker, faktor),
    salz: _scale(salz, faktor),
    quelle: quelle,
    kiKonfidenz: kiKonfidenz,
    kiHinweis: kiHinweis,
    sortIndex: sortIndex,
  );

  Map<String, dynamic> toDiaryJson({
    required String tagYmd,
    required String mahlzeit,
    required String rezeptClientId,
  }) => {
    'tagYmd': tagYmd,
    'mahlzeit': mahlzeit,
    'foodId': foodId,
    'name': name,
    'gramm': gramm,
    'portionAmount': portionAmount,
    'portionUnit': portionUnit,
    'kcal': kcal,
    'eiweiss': eiweiss,
    'kohlenhydrate': kohlenhydrate,
    'fett': fett,
    'ballaststoffe': ballaststoffe,
    'zucker': zucker,
    'salz': salz,
    'quelle': quelle,
    'kiKonfidenz': kiKonfidenz,
    'kiHinweis': kiHinweis,
    'sortIndex': sortIndex,
    'rezeptClientId': rezeptClientId,
  };
}

class Rezept {
  final String clientId;
  final String name;
  final String mahlzeit;
  final double portionen;
  final String? anleitung;
  final String quelle;
  final double? kiKonfidenz;
  final String? kiHinweis;
  final List<RezeptZutat> zutaten;

  const Rezept({
    required this.clientId,
    required this.name,
    required this.mahlzeit,
    this.portionen = 1,
    this.anleitung,
    this.quelle = 'manuell',
    this.kiKonfidenz,
    this.kiHinweis,
    required this.zutaten,
  });

  Rezept copyWith({
    String? clientId,
    String? name,
    String? mahlzeit,
    double? portionen,
    String? anleitung,
    String? quelle,
    double? kiKonfidenz,
    String? kiHinweis,
    List<RezeptZutat>? zutaten,
  }) => Rezept(
    clientId: clientId ?? this.clientId,
    name: name ?? this.name,
    mahlzeit: mahlzeit ?? this.mahlzeit,
    portionen: portionen ?? this.portionen,
    anleitung: anleitung ?? this.anleitung,
    quelle: quelle ?? this.quelle,
    kiKonfidenz: kiKonfidenz ?? this.kiKonfidenz,
    kiHinweis: kiHinweis ?? this.kiHinweis,
    zutaten: zutaten ?? this.zutaten,
  );

  Rezept skalierenAufPortionen(double zielPortionen) {
    if (!zielPortionen.isFinite || zielPortionen <= 0 || zielPortionen > 100) {
      throw ArgumentError.value(zielPortionen, 'zielPortionen');
    }
    if (!portionen.isFinite || portionen <= 0) {
      throw StateError('Die Ausgangsportionen des Rezepts sind ungültig.');
    }
    final faktor = zielPortionen / portionen;
    return copyWith(
      portionen: zielPortionen,
      zutaten: List.unmodifiable(
        zutaten.map((zutat) => zutat.skalieren(faktor)),
      ),
    );
  }

  List<String> fehlendePflichtwerte() => [
    if (name.trim().isEmpty) 'Rezeptname',
    if (zutaten.isEmpty) 'mindestens eine Zutat',
    for (final zutat in zutaten)
      if (zutat.kcal == null) 'Kalorien für ${zutat.name}',
  ];

  List<Map<String, dynamic>> diaryEintraege({
    required String tagYmd,
    String? mahlzeit,
    double? zielPortionen,
  }) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(tagYmd)) {
      throw ArgumentError.value(tagYmd, 'tagYmd');
    }
    final rezept = zielPortionen == null
        ? this
        : skalierenAufPortionen(zielPortionen);
    final fehlend = rezept.fehlendePflichtwerte();
    if (fehlend.isNotEmpty) {
      throw StateError(
        'Bitte vor dem Tracking ergänzen: ${fehlend.join(', ')}.',
      );
    }
    final sorted = List<RezeptZutat>.of(rezept.zutaten)
      ..sort((a, b) => a.sortIndex.compareTo(b.sortIndex));
    return [
      for (final zutat in sorted)
        zutat.toDiaryJson(
          tagYmd: tagYmd,
          mahlzeit: mahlzeit ?? rezept.mahlzeit,
          rezeptClientId: rezept.clientId,
        ),
    ];
  }
}

double? _scale(double? wert, double faktor) {
  if (wert == null) return null;
  if (!wert.isFinite || !faktor.isFinite || faktor <= 0) {
    throw ArgumentError.value(faktor, 'faktor');
  }
  final skaliert = wert * faktor;
  return (skaliert * 10).round() / 10;
}
