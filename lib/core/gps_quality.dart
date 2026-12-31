import 'calc.dart';

class GpsPunkt {
  final double latitude;
  final double longitude;
  final double? altitudeM;
  final double? accuracyM;
  final double? speedMps;
  final DateTime timestamp;

  const GpsPunkt({
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    this.altitudeM,
    this.accuracyM,
    this.speedMps,
  });
}

class GpsFilterErgebnis {
  final List<GpsPunkt> punkte;
  final int verworfenGenauigkeit;
  final int verworfenDuplikat;
  final int verworfenSprung;
  final int verworfenTempo;
  final double distanzM;

  const GpsFilterErgebnis({
    required this.punkte,
    required this.verworfenGenauigkeit,
    required this.verworfenDuplikat,
    required this.verworfenSprung,
    required this.verworfenTempo,
    required this.distanzM,
  });

  int get verworfenGesamt =>
      verworfenGenauigkeit +
      verworfenDuplikat +
      verworfenSprung +
      verworfenTempo;
}

/// Filtert messbare Ausreißer, ohne fehlende Punkte zu erfinden oder zu
/// glätten. Die Grenzwerte sind für Sport-Tracking konservativ gewählt.
GpsFilterErgebnis filterGpsPunkte(
  List<GpsPunkt> input, {
  double maxAccuracyM = 50,
  double maxJumpM = 150,
  double maxSpeedKmh = 80,
  Duration minInterval = const Duration(seconds: 2),
}) {
  final accepted = <GpsPunkt>[];
  var inaccurate = 0;
  var duplicates = 0;
  var jumps = 0;
  var speedRejects = 0;
  var distance = 0.0;

  for (final punkt in input) {
    if (!punkt.latitude.isFinite ||
        !punkt.longitude.isFinite ||
        punkt.latitude < -90 ||
        punkt.latitude > 90 ||
        punkt.longitude < -180 ||
        punkt.longitude > 180) {
      inaccurate++;
      continue;
    }
    final accuracy = punkt.accuracyM;
    if (accuracy != null && (!accuracy.isFinite || accuracy > maxAccuracyM)) {
      inaccurate++;
      continue;
    }
    if (accepted.isEmpty) {
      accepted.add(punkt);
      continue;
    }
    final vorher = accepted.last;
    final zeitDifferenz = punkt.timestamp.difference(vorher.timestamp);
    final distanz = haversineM(
      vorher.latitude,
      vorher.longitude,
      punkt.latitude,
      punkt.longitude,
    );
    if (zeitDifferenz < Duration.zero) {
      duplicates++;
      continue;
    }
    if (zeitDifferenz < minInterval && distanz < 3) {
      duplicates++;
      continue;
    }
    if (distanz < 1.5) {
      duplicates++;
      continue;
    }
    final stunden = zeitDifferenz.inMicroseconds / Duration.microsecondsPerHour;
    final tempoKmh = stunden > 0 ? distanz / 1000 / stunden : double.infinity;
    final gemeldetesTempo = punkt.speedMps == null
        ? null
        : punkt.speedMps! * 3.6;
    if (distanz > maxJumpM &&
        (tempoKmh > maxSpeedKmh ||
            zeitDifferenz < const Duration(seconds: 30))) {
      jumps++;
      continue;
    }
    if ((tempoKmh > maxSpeedKmh * 1.5 && distanz > 20) ||
        (gemeldetesTempo != null &&
            gemeldetesTempo.isFinite &&
            gemeldetesTempo > maxSpeedKmh * 1.5)) {
      speedRejects++;
      continue;
    }
    accepted.add(punkt);
    distance += distanz;
  }
  return GpsFilterErgebnis(
    punkte: List.unmodifiable(accepted),
    verworfenGenauigkeit: inaccurate,
    verworfenDuplikat: duplicates,
    verworfenSprung: jumps,
    verworfenTempo: speedRejects,
    distanzM: distance,
  );
}

double? currentSpeedKmh(GpsPunkt? punkt) {
  if (punkt == null) return null;
  final speed = punkt.speedMps;
  if (speed == null || !speed.isFinite || speed < 0) return null;
  return speed * 3.6;
}
