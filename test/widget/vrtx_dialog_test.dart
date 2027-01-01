import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/akzent.dart';
import 'package:vrtx_tracker/core/theme.dart';
import 'package:vrtx_tracker/ui/common.dart';

Future<void> _dialogOeffnen(
  WidgetTester tester, {
  required Size groesse,
  required Widget inhalt,
  List<Widget>? aktionen,
  ThemeData? theme,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = groesse;
  addTearDown(tester.view.reset);
  addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? vrtxThemeLight(VrtxAkzent.gruen),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () {
              showDialog<void>(
                context: context,
                builder: (_) => VrtxAlertDialog(
                  title: const Text('Dialog titel'),
                  content: inhalt,
                  actions:
                      aktionen ??
                      [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Abbrechen'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Speichern'),
                        ),
                      ],
                ),
              );
            },
            child: const Text('Öffnen'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Öffnen'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('320 px stapelt Aktionen und scrollt nur den Inhalt', (
    tester,
  ) async {
    await _dialogOeffnen(
      tester,
      groesse: const Size(320, 812),
      inhalt: SizedBox(
        height: 900,
        child: Column(
          children: [
            const Text('Anfang'),
            for (var i = 0; i < 30; i++) Text('Zeile $i'),
            const Text('Ende'),
          ],
        ),
      ),
    );

    expect(find.byType(VrtxAlertDialog), findsOneWidget);
    final dialog = find.byType(Dialog);
    final material = find.descendant(
      of: dialog,
      matching: find.byType(Material),
    );
    final abbrechen = find.widgetWithText(TextButton, 'Abbrechen');
    final speichern = find.widgetWithText(FilledButton, 'Speichern');
    final dialogGroesse = tester.getSize(material.first);
    final abbrechenGroesse = tester.getSize(abbrechen);
    expect(abbrechenGroesse.width, dialogGroesse.width - 32);
    expect(abbrechenGroesse.height, greaterThanOrEqualTo(48));
    expect(
      tester.getTopLeft(speichern).dy,
      greaterThan(tester.getBottomLeft(abbrechen).dy),
    );

    final titelY = tester.getTopLeft(find.text('Dialog titel')).dy;
    final aktionY = tester.getTopLeft(abbrechen).dy;
    final scroll = find.descendant(
      of: find.byType(VrtxAlertDialog),
      matching: find.byType(SingleChildScrollView),
    );
    await tester.drag(scroll, const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Dialog titel')).dy, titelY);
    expect(tester.getTopLeft(abbrechen).dy, aktionY);
    expect(find.text('Ende'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('375 px hält kurze Aktionen nebeneinander', (tester) async {
    await _dialogOeffnen(
      tester,
      groesse: const Size(375, 812),
      inhalt: const Text('Kurzer bestätigender Hinweis.'),
      aktionen: [
        TextButton(onPressed: () {}, child: const Text('Zurück')),
        FilledButton(onPressed: () {}, child: const Text('OK')),
      ],
    );
    final abbrechen = find.widgetWithText(TextButton, 'Zurück');
    final speichern = find.widgetWithText(FilledButton, 'OK');
    expect(
      (tester.getCenter(abbrechen).dy - tester.getCenter(speichern).dy).abs(),
      lessThan(1),
    );
    expect(tester.getSize(abbrechen).width, lessThan(200));
    expect(tester.takeException(), isNull);
  });

  testWidgets('375 px bricht lange Aktionen bei Platzmangel um', (
    tester,
  ) async {
    await _dialogOeffnen(
      tester,
      groesse: const Size(375, 812),
      inhalt: const Text('Kurzer bestätigender Hinweis.'),
    );
    final abbrechen = find.widgetWithText(TextButton, 'Abbrechen');
    final speichern = find.widgetWithText(FilledButton, 'Speichern');
    expect(
      tester.getTopLeft(speichern).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(abbrechen).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Dialog begrenzt breite Inhalte auf 560 px und nutzt den Dark-Lab-Rand',
    (tester) async {
      await _dialogOeffnen(
        tester,
        groesse: const Size(1440, 900),
        theme: vrtxThemeDark(VrtxAkzent.gruen),
        inhalt: const SizedBox(
          width: 900,
          child: Text('Ein längerer Inhalt mit realer Breite.'),
        ),
      );
      final dialogFinder = find.byType(Dialog);
      final material = find.descendant(
        of: dialogFinder,
        matching: find.byType(Material),
      );
      expect(tester.getSize(material.first).width, 560);
      final dialog = tester.widget<Dialog>(dialogFinder);
      final form = dialog.shape! as RoundedRectangleBorder;
      expect(form.borderRadius, BorderRadius.circular(10));
      expect(form.side.width, 1);
      expect(dialog.elevation, 0);
      expect(dialog.surfaceTintColor, Colors.transparent);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Kompaktes Statusband bleibt auf Inhaltshoehe und stapelt die Aktion',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(320, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: vrtxThemeLight(VrtxAkzent.gruen),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: VrtxStatusBand(
                art: VrtxStatusArt.fehler,
                text: 'Die Synchronisation wurde unterbrochen. Lokale Änderungen bleiben erhalten.',
                aktionsText: 'Erneut versuchen',
                onPressed: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final band = find.byType(VrtxStatusBand);
      final groesse = tester.getSize(band);
      expect(groesse.height, lessThan(300));
      final text = find.textContaining('Die Synchronisation');
      final aktion = find.widgetWithText(TextButton, 'Erneut versuchen');
      expect(
        tester.getTopLeft(aktion).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(text).dy),
      );
      expect(tester.getSize(aktion).height, greaterThanOrEqualTo(48));
      expect(tester.takeException(), isNull);
    },
  );
}
