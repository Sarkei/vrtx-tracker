import 'calc.dart';
import 'calorie_budget.dart';
import 'makro.dart';

const zielNamen = <String, String>{
  'abnehmen': 'Gewicht reduzieren',
  'muskeln': 'Muskeln aufbauen',
  'ausdauer': 'Ausdauer verbessern',
  'allgemein': 'Allgemein fitter werden',
};

/// Normalisiert Ziel-Schlüssel aus Onboarding, Server und älteren Installationen.
/// Der frühere Schlüssel `muskelaufbau` wird auf `muskeln` migriert.
String zielSchluessel(Object? wert, [String fallback = 'allgemein']) {
  final normalisiert = wert == 'muskelaufbau' ? 'muskeln' : wert;
  if (normalisiert is String && zielNamen.containsKey(normalisiert)) {
    return normalisiert;
  }
  final ersatz = fallback == 'muskelaufbau' ? 'muskeln' : fallback;
  return zielNamen.containsKey(ersatz) ? ersatz : 'allgemein';
}

const trainingLevelNamen = <String, String>{
  'neu': 'Neu dabei',
  'mittel': 'Mit Erfahrung',
  'erfahren': 'Erfahren',
};

const geschlechtNamen = <String, String>{
  'mann': 'Männlich',
  'frau': 'Weiblich',
  'divers': 'Divers',
};

/// Partialer, noch nicht bestätigter Vorschlag aus dem Garmin-Konto.
/// Fehlende oder unplausible Werte bleiben bewusst leer.
class GarminProfilVorschlag {
  final String? displayName;
  final double? gewichtKg;
  final String? gewichtDatum;
  final double? groesseCm;
  final String? geburtsdatum;

  const GarminProfilVorschlag({
    this.displayName,
    this.gewichtKg,
    this.gewichtDatum,
    this.groesseCm,
    this.geburtsdatum,
  });

  bool get hatAngaben =>
      displayName != null ||
      gewichtKg != null ||
      groesseCm != null ||
      geburtsdatum != null;

  Map<String, dynamic> toJson() => {
    if (displayName != null) 'displayName': displayName,
    if (gewichtKg != null) 'gewichtKg': gewichtKg,
    if (gewichtDatum != null) 'gewichtDatum': gewichtDatum,
    if (groesseCm != null) 'groesseCm': groesseCm,
    if (geburtsdatum != null) 'geburtsdatum': geburtsdatum,
  };

  factory GarminProfilVorschlag.fromJson(Object? json) {
    final roh = json is Map<String, dynamic> ? json : const <String, dynamic>{};
    final name = roh['displayName'];
    final normalisierterName = name is String ? name.trim() : '';
    final gewicht = _double(roh['gewichtKg']);
    final datum = roh['gewichtDatum'];
    final groesse = _double(roh['groesseCm']);
    final geburtsdatum = roh['geburtsdatum'];
    final geburtsdatumText =
        geburtsdatum is String &&
            RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(geburtsdatum) &&
            alterAusGeburtsdatum(geburtsdatum) != null
        ? geburtsdatum
        : null;
    return GarminProfilVorschlag(
      displayName:
          normalisierterName.isNotEmpty && normalisierterName.length <= 80
          ? normalisierterName
          : null,
      gewichtKg: gewicht != null && gewicht >= 30 && gewicht <= 300
          ? gewicht
          : null,
      gewichtDatum:
          datum is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(datum)
          ? datum
          : null,
      groesseCm: groesse != null && groesse >= 100 && groesse <= 250
          ? groesse
          : null,
      geburtsdatum: geburtsdatumText,
    );
  }
}

/// Lebensalter aus einem Geburtsdatum mit Plausibilitäts-Gate (10 bis 100).
int? alterAusGeburtsdatum(String geburtsdatum, [DateTime? heute]) {
  final geboren = DateTime.tryParse(geburtsdatum);
  if (geboren == null) return null;
  final jetzt = heute ?? DateTime.now();
  var alter = jetzt.year - geboren.year;
  if (jetzt.month < geboren.month ||
      (jetzt.month == geboren.month && jetzt.day < geboren.day)) {
    alter -= 1;
  }
  if (alter < 10 || alter > 100) return null;
  return alter;
}

/// Validiertes Personalisierungsprofil. Die Schlüssel entsprechen der Server-API.
class ProfilDaten {
  final String displayName;
  final String ziel;
  final String trainingLevel;
  final int trainingDays;
  final double gewichtKg;
  final double groesseCm;
  final int alter;
  final String geschlecht;
  final int kalorienZiel;

  /// Null bedeutet: Standard-Offset des Ziels verwenden.
  final int? kalorienOffset;
  final String makroStyle;

  const ProfilDaten({
    this.displayName = '',
    this.ziel = 'allgemein',
    this.trainingLevel = 'neu',
    this.trainingDays = 3,
    this.gewichtKg = 80,
    this.groesseCm = 180,
    this.alter = 22,
    this.geschlecht = 'mann',
    this.kalorienZiel = 2400,
    this.kalorienOffset,
    this.makroStyle = 'standard',
  });

  bool get wieMann => geschlecht == 'mann';

  ProfilDaten copyWith({
    String? displayName,
    String? ziel,
    String? trainingLevel,
    int? trainingDays,
    double? gewichtKg,
    double? groesseCm,
    int? alter,
    String? geschlecht,
    int? kalorienZiel,
    Object? kalorienOffset = _offsetUnveraendert,
    String? makroStyle,
  }) {
    return ProfilDaten(
      displayName: displayName ?? this.displayName,
      ziel: zielSchluessel(ziel, this.ziel),
      trainingLevel: trainingLevel ?? this.trainingLevel,
      trainingDays: trainingDays ?? this.trainingDays,
      gewichtKg: gewichtKg ?? this.gewichtKg,
      groesseCm: groesseCm ?? this.groesseCm,
      alter: alter ?? this.alter,
      geschlecht: geschlecht ?? this.geschlecht,
      kalorienZiel: kalorienZiel ?? this.kalorienZiel,
      kalorienOffset: identical(kalorienOffset, _offsetUnveraendert)
          ? this.kalorienOffset
          : kalorienOffset as int?,
      makroStyle: (makroStyleVonSchluessel(makroStyle) ?? MakroStyle.standard)
          .schluessel,
    );
  }

  Map<String, dynamic> toJson() => {
    'displayName': displayName,
    'ziel': ziel,
    'trainingLevel': trainingLevel,
    'trainingDays': trainingDays,
    'gewichtKg': gewichtKg,
    'groesseCm': groesseCm,
    'alter': alter,
    'geschlecht': geschlecht,
    'kalorienZiel': kalorienZiel,
    if (kalorienOffset != null) 'kalorienOffset': kalorienOffset,
    'makroStyle': makroStyle,
  };

  factory ProfilDaten.fromJson(
    Map<String, dynamic>? json, [
    ProfilDaten? fallback,
  ]) {
    final b = fallback ?? const ProfilDaten();
    final roh = json ?? const <String, dynamic>{};
    return ProfilDaten(
      displayName: _text(roh['displayName']) ?? b.displayName,
      ziel: zielSchluessel(roh['ziel'], b.ziel),
      trainingLevel: trainingLevelNamen.containsKey(roh['trainingLevel'])
          ? roh['trainingLevel'] as String
          : b.trainingLevel,
      trainingDays: _int(roh['trainingDays'])?.clamp(0, 7) ?? b.trainingDays,
      gewichtKg: _double(roh['gewichtKg']) ?? b.gewichtKg,
      groesseCm: _double(roh['groesseCm']) ?? b.groesseCm,
      alter: _int(roh['alter']) ?? b.alter,
      geschlecht: geschlechtNamen.containsKey(roh['geschlecht'])
          ? roh['geschlecht'] as String
          : b.geschlecht,
      kalorienZiel:
          _int(roh['kalorienZiel'])?.clamp(1200, 6000) ?? b.kalorienZiel,
      kalorienOffset: roh.containsKey('kalorienOffset')
          ? _int(roh['kalorienOffset'])?.clamp(-500, 500)
          : b.kalorienOffset,
      makroStyle:
          (makroStyleVonSchluessel(roh['makroStyle']) ??
                  makroStyleVonSchluessel(b.makroStyle) ??
                  MakroStyle.standard)
              .schluessel,
    );
  }
}

const _offsetUnveraendert = Object();

String? _text(Object? wert) => wert is String ? wert : null;
int? _int(Object? wert) {
  if (wert is int) return wert;
  if (wert is num) return wert.toInt();
  return int.tryParse('${wert ?? ''}');
}

double? _double(Object? wert) {
  if (wert is num) return wert.toDouble();
  return double.tryParse('${wert ?? ''}'.replaceFirst(',', '.'));
}

String? nameFehler(String wert) {
  final name = wert.trim();
  if (name.isEmpty) return 'Bitte gib deinen Anzeigenamen ein.';
  if (name.length > 80) return 'Der Name darf höchstens 80 Zeichen lang sein.';
  return null;
}

String? koerperFehler({
  required double? gewichtKg,
  required double? groesseCm,
  required int? alter,
}) {
  if (gewichtKg == null || gewichtKg < 30 || gewichtKg > 300) {
    return 'Gewicht muss zwischen 30 und 300 kg liegen.';
  }
  if (groesseCm == null || groesseCm < 100 || groesseCm > 250) {
    return 'Größe muss zwischen 100 und 250 cm liegen.';
  }
  if (alter == null || alter < 10 || alter > 100) {
    return 'Alter muss zwischen 10 und 100 Jahren liegen.';
  }
  return null;
}

double aktivitaetsfaktor(String trainingLevel, int trainingDays) {
  final basis = switch (trainingLevel) {
    'erfahren' => 1.65,
    'mittel' => 1.50,
    _ => 1.35,
  };
  return (basis + (trainingDays.clamp(0, 7) - 3) * 0.03)
      .clamp(1.2, 1.9)
      .toDouble();
}

/// Mifflin-St Jeor mit Zielanpassung. Bei divers wird der Mittelwert der
/// beiden öffentlichen Konstanten verwendet, weil die Formel keine dritte
/// Konstante definiert. Liegt ein gemessener Garmin-Verbrauch
/// ([gemessenerUmsatz], Durchschnitt vollständiger Tage) vor, ersetzt er die
/// Schätzung als Grundlage. Das Ergebnis ist ein Vorschlag, keine medizinische Aussage.
int kalorienZielVorschlag(ProfilDaten profil, {double? gemessenerUmsatz}) {
  final faktor = aktivitaetsfaktor(profil.trainingLevel, profil.trainingDays);
  double berechne(bool wieMann) => tdee(
    gewichtKg: profil.gewichtKg,
    groesseCm: profil.groesseCm,
    alter: profil.alter,
    wieMann: wieMann,
    aktivitaetsfaktor: faktor,
  );
  final messung = gemessenerUmsatz;
  final gemessen = messung != null && messung >= 1200 && messung <= 6000;
  final gesamtumsatz = gemessen
      ? messung
      : profil.geschlecht == 'divers'
      ? (berechne(true) + berechne(false)) / 2
      : berechne(profil.geschlecht == 'mann');
  final anpassung = defaultCalorieOffset(
    profil.ziel,
    nutzerOffset: profil.kalorienOffset,
  ).toDouble();
  final wert = (gesamtumsatz + anpassung).clamp(1200.0, 6000.0);
  return (wert / 10).round() * 10;
}
