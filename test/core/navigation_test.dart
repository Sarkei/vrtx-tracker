import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/navigation.dart';
import 'package:vrtx_tracker/core/route_models.dart';

void main() {
  final shape = [
    const RoutePunkt(47, 11),
    const RoutePunkt(47, 11.001),
    const RoutePunkt(47, 11.002),
    const RoutePunkt(47, 11.003),
  ];
  final manoever = [
    RouteManaver(
      instruction: 'Rechts abbiegen',
      position: shape[1],
      distanzM: 50,
    ),
    RouteManaver(
      instruction: 'Ziel erreichen',
      position: shape[3],
      distanzM: 50,
    ),
  ];

  test('Navigation findet nächstes Manöver und Distanz entlang der Shape', () {
    final status = navigationStand(
      shape: shape,
      manoever: manoever,
      position: const RoutePunkt(47.00001, 11.00001),
    );
    expect(status.shapeIndex, 0);
    expect(status.naechstesManoever?.instruction, 'Rechts abbiegen');
    expect(status.distanzZumNaechstenM, greaterThan(60));
    expect(status.distanzZumNaechstenM, lessThan(90));
    expect(status.distanzZumZielM, greaterThan(status.distanzZumNaechstenM));
    expect(status.zielErreicht, isFalse);
  });

  test('Passiertes Manöver wird nicht erneut angesagt', () {
    final status = navigationStand(
      shape: shape,
      manoever: manoever,
      position: const RoutePunkt(47, 11.0015),
    );
    expect(status.naechstesManoever?.instruction, 'Ziel erreichen');
  });

  test('Zielradius und Routenabweichung verwenden die echte GPS-Position', () {
    final amZiel = navigationStand(
      shape: shape,
      manoever: manoever,
      position: const RoutePunkt(47, 11.003),
    );
    expect(amZiel.zielErreicht, isTrue);
    final daneben = navigationStand(
      shape: shape,
      manoever: manoever,
      position: const RoutePunkt(47.01, 11.001),
    );
    expect(daneben.abweichungVonRouteM, greaterThan(1000));
    expect(daneben.zielErreicht, isFalse);
  });

  test('Leere Shape und ungültiger Zielradius werden abgelehnt', () {
    expect(
      () => navigationStand(
        shape: const [],
        manoever: const [],
        position: const RoutePunkt(47, 11),
      ),
      throwsArgumentError,
    );
    expect(
      () => navigationStand(
        shape: shape,
        manoever: manoever,
        position: const RoutePunkt(47, 11),
        zielRadiusM: 0,
      ),
      throwsArgumentError,
    );
  });
}
