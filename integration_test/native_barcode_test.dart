// ignore_for_file: avoid_print
// Begruendung: Der Integrationstest meldet seine Ergebnisse bewusst per
// print an den Testtreiber; ein Logging-Framework gibt es hier nicht.
import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/ernaehrung/hinzufuegen_screen.dart';

import '../test/widget/test_harness.dart';

const _online = {
  'auth_mode': 'passwort',
  'onboarding_completed': true,
  'onboarding_version': 1,
  'display_name': 'Native Test',
  'server_url': 'https://vrtx.test',
};

const _barcode = '4006381333931';
const _bildPfad = '/data/local/tmp/vrtx_barcode.png';

Future<void> _warteBis(
  WidgetTester tester,
  bool Function() bedingung, {
  String meldung = 'Bedingung nicht erfüllt',
}) async {
  for (var i = 0; i < 120; i++) {
    if (bedingung()) return;
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(bedingung(), isTrue, reason: meldung);
}

Map<String, dynamic> _produkt() => {
  'lebensmittel': {
    'name': 'Vollkornriegel',
    'kcal100': 450,
    'eiweiss100': 10,
    'kohlen100': 60,
    'fett100': 18,
    'portionG': 50,
  },
};

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Native EAN-Erkennung und Scanner-Ablauf', (tester) async {
    final decoder = MobileScannerController(autoStart: false);
    final capture = await decoder.analyzeImage(_bildPfad);
    await decoder.dispose();
    expect(capture, isNotNull);
    expect(
      capture!.barcodes.any((barcode) => barcode.rawValue == _barcode),
      isTrue,
      reason: 'Der native Android-Decoder muss die EAN-13-Datei erkennen.',
    );
    print('NATIVE_DECODE_OK=$_barcode');

    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final ersteAntwort = Completer<http.Response>();
    final anfragen = <http.Request>[];
    var barcodeAufrufe = 0;
    final api = ApiClient(
      client: MockClient((request) async {
        anfragen.add(request);
        if (request.url.path.contains('/api/ernaehrung/barcode/')) {
          barcodeAufrufe++;
          if (barcodeAufrufe == 1) return ersteAntwort.future;
          return http.Response(jsonEncode(_produkt()), 200);
        }
        return http.Response(jsonEncode({}), 200);
      }),
    );
    api.konfiguriere(url: 'https://vrtx.test');
    addTearDown(api.dispose);
    final controller = MobileScannerController(autoStart: false);
    addTearDown(controller.dispose);

    await pumpMitEinstellungen(
      tester,
      HinzufuegenScreen(
        weg: 'scan',
        mahlzeit: 'snack',
        scannerController: controller,
      ),
      einstellungen: _online,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
      ],
      settle: false,
    );
    await _warteBis(
      tester,
      () => controller.value.isRunning,
      meldung: 'Die reale Emulator-Kamera wurde nicht gestartet.',
    );
    expect(find.byKey(const Key('barcode_scanner')), findsOneWidget);
    print('NATIVE_CAMERA_START_OK');

    var scanner = tester.widget<MobileScanner>(
      find.byKey(const Key('barcode_scanner')),
    );
    scanner.onDetect!(capture);
    scanner.onDetect!(capture);
    await _warteBis(tester, () => barcodeAufrufe == 1);
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      barcodeAufrufe,
      1,
      reason: 'Doppel-Detection muss ignoriert werden.',
    );
    await _warteBis(
      tester,
      () => !controller.value.isRunning,
      meldung: 'Die Kamera wurde vor der Produktsuche nicht gestoppt.',
    );
    print('NATIVE_DOUBLE_DETECTION_AND_STOP_OK');

    ersteAntwort.complete(http.Response(jsonEncode(_produkt()), 200));
    await _warteBis(
      tester,
      () => find.text('Vollkornriegel').evaluate().isNotEmpty,
      meldung: 'Der Portionsdialog wurde nach der Suche nicht geöffnet.',
    );
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('Menge in Gramm'), findsOneWidget);
    expect(controller.value.isRunning, isFalse);
    print('NATIVE_PORTION_DIALOG_OK');

    await tester.tap(find.widgetWithText(TextButton, 'Abbrechen'));
    await _warteBis(
      tester,
      () => controller.value.isRunning,
      meldung: 'Der Scanner startete nach dem Abbruch nicht erneut.',
    );
    await tester.pump(const Duration(milliseconds: 300));
    print('NATIVE_CANCEL_RESTART_OK');

    scanner = tester.widget<MobileScanner>(
      find.byKey(const Key('barcode_scanner')),
    );
    scanner.onDetect!(capture);
    await _warteBis(
      tester,
      () =>
          barcodeAufrufe == 2 &&
          find.text('Vollkornriegel').evaluate().isNotEmpty,
      meldung: 'Der erneute Scan öffnete keinen zweiten Portionsdialog.',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Hinzufügen'));
    await tester.pump(const Duration(milliseconds: 500));
    final eintraege = await db.select(db.diaryEntries).get();
    expect(eintraege, hasLength(1));
    expect(eintraege.single.name, 'Vollkornriegel');
    expect(eintraege.single.gramm, 50);
    expect(eintraege.single.kcal, 225);
    expect(barcodeAufrufe, 2);
    print('NATIVE_RESCAN_SAVE_OK');
    print('NATIVE_BARCODE_ACCEPTANCE_OK');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  });
}
