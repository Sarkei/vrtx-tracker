import 'dart:math' as math;

/// Reine Berechnungen der App. Bewusst ohne Flutter-Abhängigkeit, damit
/// sie in Unit-Tests ohne Emulator geprüft werden können.

/// e1RM nach der Epley-Formel. Nur gültige, abgeschlossene Kraftsätze zählen.
double? e1RM({required int wiederholungen, required double gewichtKg}) {
  if (wiederholungen <= 0 || gewichtKg <= 0) return null;
  if (wiederholungen > 20) return null;
  return gewichtKg * (1 + wiederholungen / 30);
}

/// MET-Werte für die Kalorienschätzung von Cardio-Einheiten.
double metFuer(String typ) {
  switch (typ) {
    case 'laufen':
      return 9.8;
    case 'radfahren':
      return 7.5;
    case 'wandern':
      return 4.5;
    default:
      return 5.0;
  }
}

/// Kalorienverbrauch einer Cardio-Einheit aus MET, Körpergewicht und Dauer.
/// Formel: kcal = MET * 3.5 * kg / 200 * Minuten.
double cardioKcal({
  required String typ,
  required double gewichtKg,
  required int dauerSek,
}) {
  if (dauerSek <= 0 || gewichtKg <= 0) return 0;
  final minuten = dauerSek / 60;
  return metFuer(typ) * 3.5 * gewichtKg / 200 * minuten;
}

/// Mifflin-St-Jeor-Basisumsatz. wieMann: +5 statt -161.
double bmr({
  required double gewichtKg,
  required double groesseCm,
  required int alter,
  required bool wieMann,
}) {
  return 10 * gewichtKg + 6.25 * groesseCm - 5 * alter + (wieMann ? 5 : -161);
}

/// TDEE mit Aktivitätsfaktor (1.2 sitzend bis 1.9 sehr aktiv).
double tdee({
  required double gewichtKg,
  required double groesseCm,
  required int alter,
  required bool wieMann,
  double aktivitaetsfaktor = 1.55,
}) {
  final faktor = aktivitaetsfaktor.clamp(1.2, 1.9);
  return bmr(
        gewichtKg: gewichtKg,
        groesseCm: groesseCm,
        alter: alter,
        wieMann: wieMann,
      ) *
      faktor;
}

/// Pace als Minuten je Kilometer.
double? paceMinProKm({required int dauerSek, required double distanzM}) {
  if (distanzM <= 0 || dauerSek <= 0) return null;
  return (dauerSek / 60) / (distanzM / 1000);
}

/// Sekunden je Kilometer als Grundlage für Pace-Bänder.
double? paceSekProKm({required int dauerSek, required double distanzM}) {
  final min = paceMinProKm(dauerSek: dauerSek, distanzM: distanzM);
  return min == null ? null : min * 60;
}

/// Geschwindigkeit in km/h.
double? kmh({required int dauerSek, required double distanzM}) {
  if (dauerSek <= 0 || distanzM <= 0) return null;
  return (distanzM / 1000) / (dauerSek / 3600);
}

/// Haversine-Distanz in Metern zwischen zwei Punkten.
double haversineM(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371000.0;
  final dLat = _rad(lat2 - lat1);
  final dLon = _rad(lon2 - lon1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_rad(lat1)) *
          math.cos(_rad(lat2)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  return 2 * r * math.asin(math.sqrt(a));
}

double _rad(double grad) => grad * math.pi / 180;

/// Gesamtstrecke einer Punktfolge in Metern (Punkte als [lat, lon]-Paare).
double streckeM(List<List<double>> punkte) {
  double summe = 0;
  for (var i = 1; i < punkte.length; i++) {
    final a = punkte[i - 1];
    final b = punkte[i];
    if (a.length < 2 || b.length < 2) continue;
    summe += haversineM(a[0], a[1], b[0], b[1]);
  }
  return summe;
}

/// Makro- und Kaloriensummen eines Tages.
class MakroSumme {
  final double kcal;
  final double eiweiss;
  final double kohlenhydrate;
  final double fett;
  const MakroSumme({
    required this.kcal,
    required this.eiweiss,
    required this.kohlenhydrate,
    required this.fett,
  });

  double get rest => kcal - (eiweiss * 4 + kohlenhydrate * 4 + fett * 9);
}

MakroSumme makroSumme(Iterable<Map<String, double?>> eintraege) {
  double kcal = 0, e = 0, k = 0, f = 0;
  for (final ein in eintraege) {
    kcal += ein['kcal'] ?? 0;
    e += ein['eiweiss'] ?? 0;
    k += ein['kohlenhydrate'] ?? 0;
    f += ein['fett'] ?? 0;
  }
  return MakroSumme(kcal: kcal, eiweiss: e, kohlenhydrate: k, fett: f);
}

/// Tagesform: gewichtete Mischung aus Schlaf-Score, Erholung (Body Battery),
/// Stress (invertiert) und Aktivität des Vortags. 0 bis 100.
double? tagesform({
  int? schlafScore,
  int? bodyBattery,
  int? stressAvg,
  int? schritte,
}) {
  double summe = 0;
  double gewichte = 0;
  void anteil(int? wert, double gewicht, {bool invertiert = false}) {
    if (wert == null || wert < 0) return;
    final n = invertiert
        ? 100 - wert.clamp(0, 100).toDouble()
        : wert.clamp(0, 100).toDouble();
    summe += n * gewicht;
    gewichte += gewicht;
  }

  anteil(schlafScore, 0.4);
  anteil(bodyBattery, 0.3);
  anteil(stressAvg, 0.15, invertiert: true);
  final schrittScore = schritte == null
      ? null
      : ((schritte / 10000) * 100).round();
  anteil(schrittScore, 0.15);
  if (gewichte == 0) return null;
  return (summe / gewichte).roundToDouble();
}

/// Kalorien je 100 g auf eine Portionsgröße umrechnen.
double portionsKcal({required double kcal100, required double gramm}) {
  if (gramm <= 0) return 0;
  return kcal100 * gramm / 100;
}

/// Progressive-Overload-Vorschlag: ein Satz mehr, ein Kilo mehr oder zwei
/// Wiederholungen mehr, je nach Lage der letzten Leistung.
String overloadVorschlag({
  required int letzteReps,
  required double letztesGewicht,
  int zielReps = 10,
}) {
  if (letzteReps < zielReps) {
    return '${letzteReps + 1} Wdh. bei $letztesGewicht kg';
  }
  if (letzteReps > zielReps + 2) {
    final neu = (letztesGewicht + 2.5).toStringAsFixed(1);
    return '$zielReps Wdh. bei $neu kg';
  }
  final neu = (letztesGewicht + 1.25).toStringAsFixed(2);
  return '$zielReps Wdh. bei $neu kg';
}

/// Gemeinsames Essensbudget fuer Dashboard, Ernaehrung und native Widgets.
/// Der Garmin-Gesamtverbrauch enthaelt bereits den Grundumsatz und wird
/// deshalb nicht zum Kalorienziel addiert.
class KalorienBudget {
  final double ziel;
  final double gegessen;

  const KalorienBudget({required this.ziel, required this.gegessen});

  double get rest => ziel - gegessen;

  double get anteil =>
      ziel <= 0 ? 0 : (gegessen / ziel).clamp(0.0, 1.0).toDouble();
}
