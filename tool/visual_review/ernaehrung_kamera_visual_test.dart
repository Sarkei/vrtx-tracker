import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/ernaehrung/hinzufuegen_screen.dart';

import '../../test/widget/test_harness.dart';

const _breiten = [320, 375, 768, 1024, 1440];
const _online = {
  'auth_mode': 'passwort',
  'onboarding_completed': true,
  'onboarding_version': 1,
  'display_name': 'Tim Test',
  'server_url': 'https://vrtx.test',
};

double _hoehe(int breite) {
  return breite == 320
      ? 800
      : breite == 375
      ? 812
      : breite == 768
      ? 1024
      : 900;
}

double _maxBreite(int breite, double maximum) =>
    breite > maximum ? maximum : breite.toDouble();

class _FakeImagePicker extends ImagePicker {
  int aufrufe = 0;
  ImageSource? quelle;
  bool abbrechen = false;
  Uint8List bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0]);

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    aufrufe++;
    quelle = source;
    if (abbrechen) return null;
    return XFile.fromData(bytes, name: 'foto.jpg', mimeType: 'image/jpeg');
  }
}

class _FakeScannerController extends MobileScannerController {
  _FakeScannerController() : super(autoStart: false);

  int starts = 0;
  int stops = 0;
  bool fehler = false;
  bool disposed = false;

  @override
  Future<void> start({CameraFacing? cameraDirection}) async {
    starts++;
    if (fehler) throw StateError('Scanner fehlgeschlagen');
  }

  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    super.dispose();
  }
}

ApiClient _api(Future<http.Response> Function(http.Request) handler) {
  final api = ApiClient(client: MockClient(handler));
  api.konfiguriere(url: 'https://vrtx.test');
  return api;
}

Future<void> _pump(
  WidgetTester tester,
  Widget home,
  AppDb db,
  ApiClient api,
  int breite,
  bool dunkel,
) async {
  await pumpMitEinstellungen(
    tester,
    home,
    einstellungen: _online,
    overrides: [
      dbProvider.overrideWithValue(db),
      apiClientProvider.overrideWithValue(api),
    ],
    dunkel: dunkel,
    groesse: Size(breite.toDouble(), _hoehe(breite)),
    settle: false,
  );
}

Future<void> _warteAuf(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 40; i++) {
    if (finder.evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 20));
      return;
    }
    await tester.pump(const Duration(milliseconds: 25));
  }
  expect(finder, findsOneWidget);
}

Future<void> _bild(WidgetTester tester, Finder finder, String name) async {
  expect(tester.takeException(), isNull);
  await expectLater(finder, matchesGoldenFile('goldens/' + name + '.png'));
}

Future<void> _ende(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 30));
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('IBMPlexSans');
    for (final datei in [
      'IBMPlexSans-Regular.ttf',
      'IBMPlexSans-Medium.ttf',
      'IBMPlexSans-SemiBold.ttf',
      'IBMPlexSans-Bold.ttf',
    ]) {
      loader.addFont(rootBundle.load('assets/fonts/$datei'));
    }
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  for (final breite in _breiten) {
    for (final dunkel in [false, true]) {
      final theme = dunkel ? 'dunkel' : 'hell';
      final suffix = breite.toString() + '_' + theme;

      testWidgets('ernaehrung_foto_laden_erfolg_' + suffix, (tester) async {
        final db = AppDb(NativeDatabase.memory());
        addTearDown(db.close);
        final gate = Completer<http.Response>();
        final anfragen = <http.Request>[];
        final api = _api((request) {
          anfragen.add(request);
          return gate.future;
        });
        addTearDown(api.dispose);
        final picker = _FakeImagePicker();
        await _pump(
          tester,
          HinzufuegenScreen(
            weg: 'foto',
            mahlzeit: 'mittagessen',
            imagePicker: picker,
          ),
          db,
          api,
          breite,
          dunkel,
        );
        await _warteAuf(
          tester,
          find.text('Foto wird geladen und analysiert …'),
        );
        expect(anfragen, hasLength(1));
        expect(anfragen.single.url.path, '/api/ernaehrung/foto');
        expect(
          tester.getRect(find.byKey(const Key('foto_start_inhalt'))).width,
          _maxBreite(breite, 720),
        );
        await _bild(
          tester,
          find.byType(Scaffold).first,
          'ernaehrung_foto_laden_' + suffix,
        );

        gate.complete(
          http.Response(
            jsonEncode({
              'gerichte': [
                {
                  'name': 'Haferflocken mit Beeren',
                  'menge_g': 320,
                  'kcal': 420,
                  'eiweiss_g': 12,
                  'kohlenhydrate_g': 58,
                  'fett_g': 10,
                },
                {
                  'name': 'Rührei mit Vollkornbrot',
                  'menge_g': 280,
                  'kcal': 390,
                  'eiweiss_g': 24,
                  'kohlenhydrate_g': 31,
                  'fett_g': 18,
                },
              ],
              'hinweis': 'Bitte prüfe die erkannten Gerichte und Portionen vor dem Übernehmen.',
            }),
            200,
          ),
        );
        await _warteAuf(tester, find.text('Haferflocken mit Beeren'));
        expect(find.text('Rührei mit Vollkornbrot'), findsOneWidget);
        expect(
          tester.getRect(find.byKey(const Key('foto_ergebnis_liste'))).width,
          _maxBreite(breite, 720),
        );
        final karte = find
            .ancestor(
              of: find.text('Haferflocken mit Beeren'),
              matching: find.byType(Card),
            )
            .first;
        final button = find.descendant(
          of: karte,
          matching: find.widgetWithText(FilledButton, 'Hinzufügen'),
        );
        final kartenRect = tester.getRect(karte);
        final buttonRect = tester.getRect(button);
        if (breite < 600) {
          expect(
            buttonRect.width,
            moreOrLessEquals(kartenRect.width - 32, epsilon: 0.01),
          );
          expect(
            buttonRect.top,
            greaterThan(
              tester.getRect(find.text('Haferflocken mit Beeren')).bottom,
            ),
          );
        } else {
          expect(buttonRect.width, lessThan(kartenRect.width / 2));
          expect(buttonRect.left, greaterThan(kartenRect.center.dx));
        }
        await _bild(
          tester,
          find.byType(Scaffold).first,
          'ernaehrung_foto_erfolg_' + suffix,
        );
        await _ende(tester);
      });

      testWidgets('ernaehrung_foto_fehler_' + suffix, (tester) async {
        final db = AppDb(NativeDatabase.memory());
        addTearDown(db.close);
        final api = _api(
          (request) async => http.Response(
            jsonEncode({
              'fehler': 'Die Fotoanalyse ist derzeit nicht verfügbar.',
            }),
            503,
          ),
        );
        addTearDown(api.dispose);
        await _pump(
          tester,
          HinzufuegenScreen(
            weg: 'foto',
            mahlzeit: 'mittagessen',
            imagePicker: _FakeImagePicker(),
          ),
          db,
          api,
          breite,
          dunkel,
        );
        await _warteAuf(
          tester,
          find.textContaining('Fotoanalyse ist derzeit nicht verfügbar'),
        );
        expect(find.text('Foto aufnehmen'), findsOneWidget);
        expect(find.text('Aus Galerie'), findsOneWidget);
        expect(
          tester.getRect(find.byKey(const Key('foto_start_inhalt'))).width,
          _maxBreite(breite, 720),
        );
        await _bild(
          tester,
          find.byType(Scaffold).first,
          'ernaehrung_foto_fehler_' + suffix,
        );
        await _ende(tester);
      });

      testWidgets('ernaehrung_foto_abbruch_' + suffix, (tester) async {
        final db = AppDb(NativeDatabase.memory());
        addTearDown(db.close);
        final anfragen = <http.Request>[];
        final api = _api((request) async {
          anfragen.add(request);
          return http.Response(jsonEncode({'gerichte': []}), 200);
        });
        addTearDown(api.dispose);
        final picker = _FakeImagePicker()..abbrechen = true;
        await _pump(
          tester,
          HinzufuegenScreen(
            weg: 'foto',
            mahlzeit: 'mittagessen',
            imagePicker: picker,
          ),
          db,
          api,
          breite,
          dunkel,
        );
        await _warteAuf(tester, find.text('Foto aufnehmen'));
        expect(anfragen, isEmpty);
        await _bild(
          tester,
          find.byType(Scaffold).first,
          'ernaehrung_foto_abbruch_' + suffix,
        );

        picker.abbrechen = false;
        await tester.tap(find.text('Aus Galerie'));
        await tester.pump(const Duration(milliseconds: 50));
        expect(picker.quelle, ImageSource.gallery);
        expect(anfragen, hasLength(1));
        await _warteAuf(
          tester,
          find.textContaining('Auf dem Foto wurde kein Gericht erkannt'),
        );
        await _bild(
          tester,
          find.byType(Scaffold).first,
          'ernaehrung_foto_leer_' + suffix,
        );
        await _ende(tester);
      });

      testWidgets('ernaehrung_scanner_suche_portion_' + suffix, (tester) async {
        final db = AppDb(NativeDatabase.memory());
        addTearDown(db.close);
        final gate = Completer<http.Response>();
        final anfragen = <http.Request>[];
        final api = _api((request) {
          anfragen.add(request);
          return gate.future;
        });
        addTearDown(api.dispose);
        final controller = _FakeScannerController();
        addTearDown(() {
          if (!controller.disposed) controller.dispose();
        });
        await _pump(
          tester,
          HinzufuegenScreen(
            weg: 'scan',
            mahlzeit: 'snack',
            scannerController: controller,
          ),
          db,
          api,
          breite,
          dunkel,
        );
        await _warteAuf(tester, find.byKey(const Key('barcode_scanner')));
        expect(controller.starts, 1);
        await _bild(
          tester,
          find.byType(Scaffold).first,
          'ernaehrung_scanner_kamera_' + suffix,
        );

        final scanner = tester.widget<MobileScanner>(
          find.byKey(const Key('barcode_scanner')),
        );
        void detect() {
          scanner.onDetect!(
            const BarcodeCapture(
              barcodes: [Barcode(rawValue: '4006381333931')],
            ),
          );
        }

        detect();
        detect();
        await tester.pump();
        expect(anfragen, hasLength(1));
        expect(
          anfragen.single.url.path,
          '/api/ernaehrung/barcode/4006381333931',
        );
        expect(controller.stops, 1);
        await _bild(
          tester,
          find.byType(Scaffold).first,
          'ernaehrung_scanner_suche_' + suffix,
        );

        gate.complete(
          http.Response(
            jsonEncode({
              'lebensmittel': {
                'name': 'Vollkornriegel',
                'kcal100': 450,
                'eiweiss100': 10,
                'kohlen100': 60,
                'fett100': 18,
                'portionG': 50,
              },
            }),
            200,
          ),
        );
        await _warteAuf(tester, find.text('Vollkornriegel'));
        expect(find.byType(Dialog), findsOneWidget);
        expect(find.text('Menge in Gramm'), findsOneWidget);
        expect(controller.starts, 1);
        await _bild(
          tester,
          find.byType(Dialog),
          'ernaehrung_scanner_portion_' + suffix,
        );
        await tester.tap(find.widgetWithText(TextButton, 'Abbrechen'));
        await tester.pump(const Duration(milliseconds: 350));
        expect(controller.starts, 2);
        await _ende(tester);
      });

      testWidgets('ernaehrung_scanner_fehler_' + suffix, (tester) async {
        final db = AppDb(NativeDatabase.memory());
        addTearDown(db.close);
        final api = _api((request) async => http.Response('{}', 200));
        addTearDown(api.dispose);
        final controller = _FakeScannerController()..fehler = true;
        addTearDown(() {
          if (!controller.disposed) controller.dispose();
        });
        await _pump(
          tester,
          HinzufuegenScreen(
            weg: 'scan',
            mahlzeit: 'snack',
            scannerController: controller,
          ),
          db,
          api,
          breite,
          dunkel,
        );
        await _warteAuf(
          tester,
          find.textContaining('Kamera konnte nicht gestartet werden'),
        );
        expect(
          tester.getRect(find.byKey(const Key('scanner_fehler_inhalt'))).width,
          _maxBreite(breite, 520),
        );
        await _bild(
          tester,
          find.byType(Scaffold).first,
          'ernaehrung_scanner_fehler_' + suffix,
        );

        controller.fehler = false;
        await tester.tap(find.text('Kamera erneut starten'));
        await tester.pump(const Duration(milliseconds: 50));
        expect(controller.starts, 2);
        expect(
          find.textContaining('Kamera konnte nicht gestartet werden'),
          findsNothing,
        );
        await _ende(tester);
      });
    }
  }
}
