import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/akzent.dart';
import 'package:vrtx_tracker/ui/einstellungen/akzent_karte.dart';

double _luminanz(Color farbe) {
  double kanal(double wert) => wert <= 0.04045
      ? wert / 12.92
      : math.pow((wert + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * kanal(farbe.r) +
      0.7152 * kanal(farbe.g) +
      0.0722 * kanal(farbe.b);
}

double _kontrast(Color a, Color b) {
  final l1 = _luminanz(a);
  final l2 = _luminanz(b);
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
}

double _farbtonAbstand(Color a, Color b) {
  final differenz = (HSLColor.fromColor(a).hue - HSLColor.fromColor(b).hue)
      .abs();
  return math.min(differenz, 360 - differenz);
}

void main() {
  test('Orange und Rot sind in beiden Designs deutlich unterscheidbar', () {
    for (final helligkeit in [Brightness.light, Brightness.dark]) {
      final orange = VrtxAkzent.orange.farbe(helligkeit);
      final rot = VrtxAkzent.rot.farbe(helligkeit);
      expect(orange, isNot(rot));
      expect(_farbtonAbstand(orange, rot), greaterThanOrEqualTo(20));
    }
  });

  test('Orange und Rot erfüllen Textkontraste von mindestens 4,5 zu 1', () {
    for (final akzent in [VrtxAkzent.orange, VrtxAkzent.rot]) {
      for (final helligkeit in [Brightness.light, Brightness.dark]) {
        final schema = akzent.akzentAnwenden(
          ColorScheme.fromSeed(
            seedColor: akzent.farbe(helligkeit),
            brightness: helligkeit,
          ),
        );
        expect(
          _kontrast(schema.primary, schema.onPrimary),
          greaterThanOrEqualTo(4.5),
          reason: '${akzent.name} primary bei $helligkeit',
        );
        expect(
          _kontrast(schema.primaryContainer, schema.onPrimaryContainer),
          greaterThanOrEqualTo(4.5),
          reason: '${akzent.name} container bei $helligkeit',
        );
      }
    }
  });

  testWidgets('Akzent Auswahl besitzt ein Touch-Ziel von 48 zu 48 Pixeln', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: AkzentKreis(
              akzent: VrtxAkzent.rot,
              gewaehlt: false,
              onWahl: () {},
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(InkWell)), const Size(48, 48));
  });
}
