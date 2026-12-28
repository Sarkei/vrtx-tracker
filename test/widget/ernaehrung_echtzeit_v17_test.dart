import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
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

import 'test_harness.dart';

const _online = {
  'auth_mode': 'passwort',
  'onboarding_completed': true,
  'server_url': 'https://vrtx.test',
};

class _FakeImagePicker extends ImagePicker {
  int aufrufe = 0;
  ImageSource? quelle;
  bool fehler = false;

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
    if (fehler) throw StateError('Kamera verweigert');
    return XFile.fromData(
      Uint8List.fromList([1, 2, 3]),
      name: 'foto.jpg',
      mimeType: 'image/jpeg',
    );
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

Future<void> _pumpen(
  WidgetTester tester,
  Widget home,
  AppDb db,
  ApiClient api, {
  bool settle = true,
}) async {
  await pumpMitEinstellungen(
    tester,
    home,
    einstellungen: _online,
    overrides: [
      dbProvider.overrideWithValue(db),
      apiClientProvider.overrideWithValue(api),
    ],
    groesse: const Size(375, 812),
    settle: settle,
  );
}

ApiClient _api(Future<http.Response> Function(http.Request) handler) {
  final api = ApiClient(client: MockClient(handler));
  api.konfiguriere(url: 'https://vrtx.test', token: 'test-token');
  return api;
}

http.Response _suchAntwort(String name) => http.Response(
  jsonEncode({
    'eigene': [
      {'name': name, 'kcal100': 200, 'portion_g': 50},
    ],
    'off': [],
  }),
  200,
);

Future<void> _aufraeumen(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 20));
}

void main() {
  testWidgets('Suche entprellt, zeigt lokale Treffer zuerst und lädt nach', (
    tester,
  ) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db.lebensmittelSpeichern(
      name: 'Lokaler Hafer',
      kcal100: 370,
      portionG: 40,
    );
    final onlineGate = Completer<http.Response>();
    final anfragen = <http.Request>[];
    final api = _api((request) async {
      anfragen.add(request);
      return onlineGate.future;
    });
    addTearDown(api.dispose);
    await _pumpen(
      tester,
      const HinzufuegenScreen(weg: 'suche', mahlzeit: 'fruehstueck'),
      db,
      api,
    );

    await tester.enterText(find.byType(TextField), 'Ha');
    await tester.pump(const Duration(milliseconds: 299));
    expect(anfragen, isEmpty);
    await tester.pump(const Duration(milliseconds: 30));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(anfragen, hasLength(1));
    expect(anfragen.single.url.queryParameters['q'], 'Ha');
    expect(find.text('Lokaler Hafer'), findsOneWidget);

    onlineGate.complete(_suchAntwort('Online Hafer'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('Lokaler Hafer'), findsOneWidget);
    expect(find.text('Online Hafer'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });

  testWidgets('Numerische Eingabe nutzt die Barcode-Route', (tester) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final anfragen = <http.Request>[];
    final api = _api((request) async {
      anfragen.add(request);
      return http.Response(
        jsonEncode({
          'quelle': 'off',
          'lebensmittel': {'name': 'Riegel', 'kcal100': 450, 'portionG': 50},
        }),
        200,
      );
    });
    addTearDown(api.dispose);
    await _pumpen(
      tester,
      const HinzufuegenScreen(weg: 'suche', mahlzeit: 'snack'),
      db,
      api,
    );

    await tester.enterText(find.byType(TextField), '4006381333931');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(anfragen, hasLength(1));
    expect(anfragen.single.url.path, '/api/ernaehrung/barcode/4006381333931');
    expect(find.text('Riegel'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });

  testWidgets('Veraltete Suchantworten überschreiben neuere Ergebnisse nicht', (
    tester,
  ) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final gates = <String, Completer<http.Response>>{};
    final api = _api((request) {
      final begriff = request.url.queryParameters['q']!;
      final gate = Completer<http.Response>();
      gates[begriff] = gate;
      return gate.future;
    });
    addTearDown(api.dispose);
    await _pumpen(
      tester,
      const HinzufuegenScreen(weg: 'suche', mahlzeit: 'fruehstueck'),
      db,
      api,
    );

    await tester.enterText(find.byType(TextField), 'Ha');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    expect(gates.containsKey('Ha'), isTrue);
    await tester.enterText(find.byType(TextField), 'Haf');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    expect(gates.containsKey('Haf'), isTrue);

    gates['Haf']!.complete(_suchAntwort('Neuer Treffer'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('Neuer Treffer'), findsOneWidget);
    gates['Ha']!.complete(_suchAntwort('Alter Treffer'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('Neuer Treffer'), findsOneWidget);
    expect(find.text('Alter Treffer'), findsNothing);
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });

  testWidgets(
    'Foto öffnet direkt die Kamera und zeigt Fehler mit Wiederholung',
    (tester) async {
      final db = AppDb(NativeDatabase.memory());
      addTearDown(db.close);
      final anfragen = <http.Request>[];
      final api = _api((request) async {
        anfragen.add(request);
        return http.Response(jsonEncode({'gerichte': []}), 200);
      });
      addTearDown(api.dispose);
      final picker = _FakeImagePicker();
      await _pumpen(
        tester,
        HinzufuegenScreen(
          weg: 'foto',
          mahlzeit: 'mittagessen',
          imagePicker: picker,
        ),
        db,
        api,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(picker.aufrufe, 1);
      expect(picker.quelle, ImageSource.camera);
      expect(anfragen.single.url.path, '/api/ernaehrung/foto');
      await tester.pump();
      expect(picker.aufrufe, 1);

      picker.fehler = true;
      await tester.tap(find.text('Foto aufnehmen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(picker.aufrufe, 2);
      expect(find.textContaining('Kamera verweigert'), findsOneWidget);
      expect(find.text('Foto aufnehmen'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _aufraeumen(tester);
    },
  );

  testWidgets(
    'Scanner startet einmal, reagiert auf Lifecycle und bleibt injizierbar',
    (tester) async {
      final db = AppDb(NativeDatabase.memory());
      addTearDown(db.close);
      final api = _api((request) async => http.Response('{}', 200));
      addTearDown(api.dispose);
      final controller = _FakeScannerController();
      addTearDown(() {
        if (!controller.disposed) controller.dispose();
      });
      await _pumpen(
        tester,
        HinzufuegenScreen(
          weg: 'scan',
          mahlzeit: 'snack',
          scannerController: controller,
        ),
        db,
        api,
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(controller.starts, 1);
      expect(find.byKey(const Key('barcode_scanner')), findsOneWidget);
      await tester.pump();
      expect(controller.starts, 1);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(controller.stops, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(controller.starts, 2);
      expect(tester.takeException(), isNull);
      await _aufraeumen(tester);
      expect(controller.disposed, isFalse);
    },
  );

  testWidgets(
    'Scanner zeigt Startfehler und wiederholt auf ausdrücklichen Wunsch',
    (tester) async {
      final db = AppDb(NativeDatabase.memory());
      addTearDown(db.close);
      final api = _api((request) async => http.Response('{}', 200));
      addTearDown(api.dispose);
      final controller = _FakeScannerController()..fehler = true;
      addTearDown(() {
        if (!controller.disposed) controller.dispose();
      });
      await _pumpen(
        tester,
        HinzufuegenScreen(
          weg: 'scan',
          mahlzeit: 'snack',
          scannerController: controller,
        ),
        db,
        api,
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(controller.starts, 1);
      expect(
        find.textContaining('Kamera konnte nicht gestartet werden'),
        findsOneWidget,
      );

      controller.fehler = false;
      await tester.tap(find.text('Kamera erneut starten'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(controller.starts, 2);
      expect(
        find.textContaining('Kamera konnte nicht gestartet werden'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await _aufraeumen(tester);
    },
  );

  testWidgets('Scanner startet nicht im hidden Lifecycle', (tester) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final api = _api((request) async => http.Response('{}', 200));
    addTearDown(api.dispose);
    final controller = _FakeScannerController();
    addTearDown(() {
      if (!controller.disposed) controller.dispose();
    });
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    addTearDown(() {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });

    await _pumpen(
      tester,
      HinzufuegenScreen(
        weg: 'scan',
        mahlzeit: 'snack',
        scannerController: controller,
      ),
      db,
      api,
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(controller.starts, 0);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(controller.starts, 1);
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });

  testWidgets('Eigener Scanner Controller wird bei Wiederholung echt ersetzt', (
    tester,
  ) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final api = _api((request) async => http.Response('{}', 200));
    addTearDown(api.dispose);
    final erster = _FakeScannerController()..fehler = true;
    final zweiter = _FakeScannerController();
    final controller = [erster, zweiter];
    var index = 0;
    addTearDown(() {
      for (final item in controller) {
        if (!item.disposed) item.dispose();
      }
    });

    await _pumpen(
      tester,
      HinzufuegenScreen(
        weg: 'scan',
        mahlzeit: 'snack',
        scannerControllerFactory: () => controller[index++],
      ),
      db,
      api,
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(erster.starts, 1);
    expect(index, 1);
    expect(
      find.textContaining('Kamera konnte nicht gestartet werden'),
      findsOneWidget,
    );

    await tester.tap(find.text('Kamera erneut starten'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(erster.disposed, isTrue);
    expect(index, 2);
    expect(zweiter.starts, 1);
    final dynamic scannerState = tester.state(find.byType(MobileScanner));
    expect(scannerState.controller, same(zweiter));
    expect(
      find.textContaining('Kamera konnte nicht gestartet werden'),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });
}
