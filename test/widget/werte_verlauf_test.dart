import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/ui/widgets/werte_verlauf.dart';

void main() {
  for (final breite in [240.0, 320.0, 375.0, 768.0]) {
    testWidgets('Datumsachse ohne Ueberlappung bei $breite px', (tester) async {
      final werte = [
        for (var tag = 0; tag < 10; tag++)
          (DateTime(2026, 12, 19 + tag), 7.0 + tag / 10),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: breite,
                child: WerteVerlaufDiagramm(werte: werte, einheit: 'h'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('19.12.'), findsOneWidget);
      expect(find.text('28.12.'), findsOneWidget);
      final labels = find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            RegExp(r'^\d{2}\.\d{2}\.$').hasMatch(widget.data ?? ''),
      );
      final rects =
          labels
              .evaluate()
              .map(
                (element) => tester.getRect(
                  find.byElementPredicate((candidate) => candidate == element),
                ),
              )
              .toList()
            ..sort((a, b) => a.left.compareTo(b.left));
      expect(rects.length, greaterThanOrEqualTo(2));
      for (var i = 1; i < rects.length; i++) {
        expect(
          rects[i].left,
          greaterThanOrEqualTo(rects[i - 1].right - 0.5),
          reason: 'Datumsmarken $i und ${i + 1} ueberlappen bei $breite px.',
        );
      }
    });
  }
}
