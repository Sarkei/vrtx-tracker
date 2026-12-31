import 'dart:math' as math;

import 'calc.dart';
import 'route_models.dart';

class NavigationStatus {
  final int shapeIndex;
  final RouteManaver? naechstesManoever;
  final double distanzZumNaechstenM;
  final double distanzZumZielM;
  final double abweichungVonRouteM;
  final bool zielErreicht;

  const NavigationStatus({
    required this.shapeIndex,
    required this.naechstesManoever,
    required this.distanzZumNaechstenM,
    required this.distanzZumZielM,
    required this.abweichungVonRouteM,
    required this.zielErreicht,
  });
}

class _RouteProjektion {
  final int shapeIndex;
  final double entlangM;
  final double querAbstandM;
  final double gesamtM;

  const _RouteProjektion({
    required this.shapeIndex,
    required this.entlangM,
    required this.querAbstandM,
    required this.gesamtM,
  });
}

/// Projiziert einen Messpunkt nur für Distanzberechnungen auf die vorhandene
/// Shape. Es werden keine zusätzlichen Routenpunkte erzeugt oder gespeichert.
_RouteProjektion _projizieren(List<RoutePunkt> shape, RoutePunkt position) {
  if (shape.length == 1) {
    return _RouteProjektion(
      shapeIndex: 0,
      entlangM: 0,
      querAbstandM: haversineM(
        position.latitude,
        position.longitude,
        shape.first.latitude,
        shape.first.longitude,
      ),
      gesamtM: 0,
    );
  }

  final prefix = List<double>.filled(shape.length, 0);
  for (var index = 1; index < shape.length; index += 1) {
    prefix[index] =
        prefix[index - 1] +
        haversineM(
          shape[index - 1].latitude,
          shape[index - 1].longitude,
          shape[index].latitude,
          shape[index].longitude,
        );
  }

  const meterProGrad = 111320.0;
  final longitudeFaktor = math.max(
    0.01,
    math.cos(position.latitude * math.pi / 180),
  );
  var besteQuerdistanz = double.infinity;
  var besteEntlang = 0.0;
  var besterIndex = 0;

  for (var index = 0; index < shape.length - 1; index += 1) {
    final a = shape[index];
    final b = shape[index + 1];
    final ax =
        (a.longitude - position.longitude) * meterProGrad * longitudeFaktor;
    final ay = (a.latitude - position.latitude) * meterProGrad;
    final bx =
        (b.longitude - position.longitude) * meterProGrad * longitudeFaktor;
    final by = (b.latitude - position.latitude) * meterProGrad;
    final dx = bx - ax;
    final dy = by - ay;
    final quadrat = dx * dx + dy * dy;
    final anteil = quadrat == 0
        ? 0.0
        : (-(ax * dx + ay * dy) / quadrat).clamp(0.0, 1.0);
    final quer = math.sqrt(
      math.pow(ax + anteil * dx, 2) + math.pow(ay + anteil * dy, 2),
    );
    if (quer >= besteQuerdistanz) continue;
    final segmentM = prefix[index + 1] - prefix[index];
    besteQuerdistanz = quer;
    besteEntlang = prefix[index] + segmentM * anteil;
    besterIndex = anteil < 0.5 ? index : index + 1;
  }

  return _RouteProjektion(
    shapeIndex: besterIndex,
    entlangM: besteEntlang,
    querAbstandM: besteQuerdistanz,
    gesamtM: prefix.last,
  );
}

/// Bestimmt den nächsten Schritt ausschließlich aus gespeicherter Shape,
/// Manövern und der gemessenen GPS-Position. Es werden keine Straßen oder
/// Positionen erfunden.
NavigationStatus navigationStand({
  required List<RoutePunkt> shape,
  required List<RouteManaver> manoever,
  required RoutePunkt position,
  double zielRadiusM = 25,
}) {
  if (shape.isEmpty) {
    throw ArgumentError(
      'Für die Navigation wird mindestens ein Shape-Punkt benötigt.',
    );
  }
  if (!zielRadiusM.isFinite || zielRadiusM <= 0) {
    throw ArgumentError('Der Zielradius muss positiv sein.');
  }
  final aktuell = _projizieren(shape, position);
  final ziel = shape.last;
  final zielDistanz = haversineM(
    position.latitude,
    position.longitude,
    ziel.latitude,
    ziel.longitude,
  );

  RouteManaver? naechstes;
  var naechsteDistanz = double.infinity;
  for (final maneuver in manoever) {
    final maneuverPosition = maneuver.position;
    if (maneuverPosition == null) continue;
    final maneuverProjektion = _projizieren(shape, maneuverPosition);
    final distanz = maneuverProjektion.entlangM - aktuell.entlangM;
    // Ein Manöver am aktuellen Punkt darf noch angesagt werden. Sobald die
    // projizierte Position messbar darüber liegt, gilt es als passiert.
    if (distanz < -1) continue;
    if (distanz < naechsteDistanz) {
      naechstes = maneuver;
      naechsteDistanz = distanz;
    }
  }

  final restlicheRoute = aktuell.entlangM >= aktuell.gesamtM
      ? zielDistanz
      : aktuell.gesamtM - aktuell.entlangM;
  return NavigationStatus(
    shapeIndex: aktuell.shapeIndex,
    naechstesManoever: naechstes,
    distanzZumNaechstenM: naechstes == null ? 0 : math.max(0, naechsteDistanz),
    distanzZumZielM: math.max(0, restlicheRoute),
    abweichungVonRouteM: aktuell.querAbstandM,
    zielErreicht: zielDistanz <= zielRadiusM,
  );
}
