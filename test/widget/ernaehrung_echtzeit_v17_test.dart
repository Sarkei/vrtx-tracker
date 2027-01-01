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
import 'package:permission_handler/permission_handler.dart';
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
  final quellen = <ImageSource>[];
  int? abbrechenBeiAufruf;
  bool fehler = false;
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
    quellen.add(source);
    if (abbrechenBeiAufruf == aufrufe) return null;
    if (fehler) throw StateError('Kamera verweigert');
    return XFile.fromData(bytes, name: 'foto.jpg', mimeType: 'image/jpeg');
  }
}

class _NavHost extends StatefulWidget {
  final Widget Function() ziel;

  const _NavHost({required this.ziel});

  @override
  State<_NavHost> createState() => _NavHostState();
}

class _NavHostState extends State<_NavHost> {
  bool? ergebnis;

  Future<void> _oeffnen() async {
    final wert = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => widget.ziel()));
    if (mounted) setState(() => ergebnis = wert);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(ergebnis == null ? 'Kein Ergebnis' : 'Ergebnis: $ergebnis'),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _oeffnen,
              child: const Text('Erfassung öffnen'),
            ),
          ],
        ),
      ),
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

http.Response _fotoAntwort() => http.Response(
  jsonEncode({
    'gerichte': [
      {
        'name': 'Ofengemüse mit Kartoffeln und Kräuterquark',
        'menge_g': 350,
        'kcal': 420,
        'eiweiss_g': 18,
        'kohlenhydrate_g': 45,
        'fett_g': 16,
        'ballaststoffe_g': 9,
        'zucker_g': 8,
        'salz_g': 1.2,
      },
    ],
    'hinweis': 'Die Nährwerte sind eine Schätzung.',
  }),
  200,
);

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
      final fotoBody = jsonDecode(anfragen.single.body) as Map<String, dynamic>;
      expect(fotoBody['mimeType'], 'image/jpeg');
      await tester.pump();
      expect(picker.aufrufe, 1);
      expect(
        find.textContaining('Auf dem Foto wurde kein Gericht erkannt'),
        findsOneWidget,
      );
      expect(find.text('Foto aufnehmen'), findsOneWidget);

      picker.fehler = true;
      await tester.tap(find.text('Foto aufnehmen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(picker.aufrufe, 2);
      expect(
        find.textContaining('Das Foto konnte nicht verarbeitet werden'),
        findsOneWidget,
      );
      expect(find.textContaining('Kamera verweigert'), findsNothing);
      expect(find.text('Foto aufnehmen'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _aufraeumen(tester);
    },
  );

  testWidgets(
    'Foto speichert Nährwerte im Tagebuch und meldet das Ergebnis zurück',
    (tester) async {
      final db = AppDb(NativeDatabase.memory());
      addTearDown(db.close);
      final anfragen = <http.Request>[];
      final api = _api((request) async {
        anfragen.add(request);
        if (request.url.path == '/api/ernaehrung/foto') return _fotoAntwort();
        if (request.url.path == '/api/sync/ernaehrung') {
          return http.Response('{}', 200);
        }
        return http.Response('{}', 404);
      });
      addTearDown(api.dispose);
      final picker = _FakeImagePicker();
      await _pumpen(
        tester,
        _NavHost(
          ziel: () => HinzufuegenScreen(
            weg: 'foto',
            mahlzeit: 'abendessen',
            datum: DateTime.utc(2026, 12, 27),
            imagePicker: picker,
          ),
        ),
        db,
        api,
        settle: false,
      );

      await tester.tap(find.text('Erfassung öffnen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump();
      expect(
        find.text('Ofengemüse mit Kartoffeln und Kräuterquark'),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Prüfen'));
      await tester.pumpAndSettle();
      expect(find.textContaining('KI-Fotoschätzung'), findsWidgets);
      await tester.tap(find.widgetWithText(FilledButton, 'Hinzufügen'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(find.text('Ergebnis: true'), findsOneWidget);
      final eintraege = await db.select(db.diaryEntries).get();
      expect(eintraege, hasLength(1));
      final eintrag = eintraege.single;
      expect(eintrag.name, 'Ofengemüse mit Kartoffeln und Kräuterquark');
      expect(eintrag.mahlzeit, 'abendessen');
      expect(eintrag.tagYmd, '2026-12-27');
      expect(eintrag.gramm, 350);
      expect(eintrag.kcal, 420);
      expect(eintrag.eiweiss, 18);
      expect(eintrag.kohlenhydrate, 45);
      expect(eintrag.fett, 16);
      expect(eintrag.ballaststoffe, 9);
      expect(eintrag.zucker, 8);
      expect(eintrag.salz, 1.2);
      expect(eintrag.quelle, 'ki-foto');
      expect(eintrag.synced, isTrue);
      expect(
        anfragen.map((r) => r.url.path),
        containsAll(['/api/ernaehrung/foto', '/api/sync/ernaehrung']),
      );
      expect(tester.takeException(), isNull);
      await _aufraeumen(tester);
    },
  );

  testWidgets('Kameraabbruch erlaubt die Wiederholung über die Galerie', (
    tester,
  ) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final anfragen = <http.Request>[];
    final api = _api((request) async {
      anfragen.add(request);
      return _fotoAntwort();
    });
    addTearDown(api.dispose);
    final picker = _FakeImagePicker()..abbrechenBeiAufruf = 1;
    await _pumpen(
      tester,
      _NavHost(
        ziel: () => HinzufuegenScreen(
          weg: 'foto',
          mahlzeit: 'mittagessen',
          imagePicker: picker,
        ),
      ),
      db,
      api,
      settle: false,
    );

    await tester.tap(find.text('Erfassung öffnen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(picker.quellen, [ImageSource.camera]);
    expect(anfragen, isEmpty);
    expect(find.text('Aus Galerie'), findsOneWidget);

    await tester.tap(find.text('Aus Galerie'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();
    expect(picker.quellen, [ImageSource.camera, ImageSource.gallery]);
    expect(anfragen, hasLength(1));
    expect(
      find.text('Ofengemüse mit Kartoffeln und Kräuterquark'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });

  testWidgets(
    'Barcode speichert die geänderte Portion und schließt die Erfassung',
    (tester) async {
      final db = AppDb(NativeDatabase.memory());
      addTearDown(db.close);
      final anfragen = <http.Request>[];
      final api = _api((request) async {
        anfragen.add(request);
        if (request.url.path.contains('/api/ernaehrung/barcode/')) {
          return http.Response(
            jsonEncode({
              'lebensmittel': {
                'name': 'Riegel',
                'kcal100': 450,
                'eiweiss100': 20,
                'kohlen100': 60,
                'fett100': 15,
                'portionG': 50,
              },
            }),
            200,
          );
        }
        if (request.url.path == '/api/sync/ernaehrung') {
          return http.Response('{}', 200);
        }
        return http.Response('{}', 404);
      });
      addTearDown(api.dispose);
      final controller = _FakeScannerController();
      addTearDown(() {
        if (!controller.disposed) controller.dispose();
      });
      await _pumpen(
        tester,
        _NavHost(
          ziel: () => HinzufuegenScreen(
            weg: 'scan',
            mahlzeit: 'snack',
            datum: DateTime.utc(2026, 12, 27),
            scannerController: controller,
          ),
        ),
        db,
        api,
        settle: false,
      );

      await tester.tap(find.text('Erfassung öffnen'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 30));
      final scanner = tester.widget<MobileScanner>(
        find.byKey(const Key('barcode_scanner')),
      );
      scanner.onDetect!(
        const BarcodeCapture(barcodes: [Barcode(rawValue: '4006381333931')]),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump();
      expect(find.text('Riegel'), findsOneWidget);
      expect(controller.stops, 1);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Menge in Gramm'),
        '75',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Hinzufügen'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(find.text('Ergebnis: true'), findsOneWidget);
      final eintraege = await db.select(db.diaryEntries).get();
      expect(eintraege, hasLength(1));
      expect(eintraege.single.name, 'Riegel');
      expect(eintraege.single.gramm, 75);
      expect(eintraege.single.kcal, 337.5);
      expect(eintraege.single.eiweiss, 15);
      expect(eintraege.single.kohlenhydrate, 45);
      expect(eintraege.single.fett, 11.25);
      expect(eintraege.single.quelle, 'off');
      expect(eintraege.single.synced, isTrue);
      expect(controller.starts, 1);
      expect(controller.stops, 1);
      expect(
        anfragen.map((r) => r.url.path),
        containsAll([
          '/api/ernaehrung/barcode/4006381333931',
          '/api/sync/ernaehrung',
        ]),
      );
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
          // Generischer Startfehler, keine Berechtigungsfrage:
          kameraBerechtigungStatus: () async => PermissionStatus.granted,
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
          // Generischer Startfehler, keine Berechtigungsfrage:
          kameraBerechtigungStatus: () async => PermissionStatus.granted,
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
        kameraBerechtigungStatus: () async => PermissionStatus.granted,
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

  testWidgets(
    'Foto mit unbekanntem Format wird vor dem Serveraufruf abgelehnt',
    (tester) async {
      final db = AppDb(NativeDatabase.memory());
      addTearDown(db.close);
      final anfragen = <http.Request>[];
      final api = _api((request) async {
        anfragen.add(request);
        return http.Response(jsonEncode({'gerichte': []}), 200);
      });
      addTearDown(api.dispose);
      final picker = _FakeImagePicker()..bytes = Uint8List.fromList([1, 2, 3]);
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
      expect(anfragen, isEmpty);
      expect(find.textContaining('JPEG, PNG oder WebP'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _aufraeumen(tester);
    },
  );

  testWidgets(
    'Scanner sperrt Doppel-Detection und scannt nach Abbruch erneut',
    (tester) async {
      final db = AppDb(NativeDatabase.memory());
      addTearDown(db.close);
      final gate = Completer<http.Response>();
      final anfragen = <http.Request>[];
      final api = _api((request) async {
        anfragen.add(request);
        return gate.future;
      });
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
          // Generischer Startfehler, keine Berechtigungsfrage:
          kameraBerechtigungStatus: () async => PermissionStatus.granted,
        ),
        db,
        api,
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 50));
      final scanner = tester.widget<MobileScanner>(
        find.byKey(const Key('barcode_scanner')),
      );
      void detect() {
        scanner.onDetect!(
          const BarcodeCapture(barcodes: [Barcode(rawValue: '4006381333931')]),
        );
      }

      detect();
      detect();
      await tester.pump();
      expect(anfragen, hasLength(1));
      expect(controller.stops, 1);
      expect(controller.starts, 1);

      gate.complete(
        http.Response(
          jsonEncode({
            'lebensmittel': {'name': 'Riegel', 'kcal100': 450, 'portionG': 50},
          }),
          200,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump();
      expect(find.text('Riegel'), findsOneWidget);
      expect(controller.starts, 1);

      detect();
      await tester.pump();
      expect(anfragen, hasLength(1));
      expect(controller.starts, 1);

      await tester.tap(find.text('Abbrechen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(controller.starts, 2);

      detect();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump();
      expect(anfragen, hasLength(2));
      expect(controller.stops, 2);
      expect(find.text('Riegel'), findsOneWidget);
      await tester.tap(find.text('Abbrechen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(controller.starts, 3);
      expect(tester.takeException(), isNull);
      await _aufraeumen(tester);
    },
  );

  testWidgets(
    'Text-KI: Schaetzung wird markiert und Menge ist in der Karte korrigierbar',
    (tester) async {
      final db = AppDb(NativeDatabase.memory());
      addTearDown(db.close);
      final api = _api((request) async {
        if (request.url.path == '/api/ernaehrung/text') {
          return http.Response(
            jsonEncode({
              'lebensmittel': [
                {
                  'name': 'Spaghetti Bolognese',
                  'gramm': 380,
                  'kcal': 640,
                  'eiweiss': 28,
                  'kohlenhydrate': 78,
                  'fett': 22,
                  'quelle': 'ki-text',
                  'konfidenz': 0.45,
                  'geschaetzt': true,
                  'mengeGeschaetzt': true,
                },
              ],
              'hinweis': null,
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });
      addTearDown(api.dispose);
      await _pumpen(
        tester,
        const HinzufuegenScreen(weg: 'text', mahlzeit: 'mittag'),
        db,
        api,
        settle: false,
      );
      await tester.enterText(
        find.byKey(const Key('ernaehrung_text_eingabe')),
        'Spaghetti Bolognese und ein Salat',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Entwürfe erstellen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(find.text('Spaghetti Bolognese'), findsOneWidget);
      expect(find.text('Menge geschätzt'), findsOneWidget);
      expect(find.textContaining('640 kcal'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('menge_feld_Spaghetti Bolognese')),
        '190',
      );
      await tester.tap(find.widgetWithText(OutlinedButton, 'Anpassen'));
      await tester.pumpAndSettle();

      // Halbierte Menge: kcal skaliert mit, Schaetz-Markierung entfaellt.
      expect(find.textContaining('320 kcal'), findsOneWidget);
      expect(find.text('Menge geschätzt'), findsNothing);
      expect(tester.takeException(), isNull);
      await _aufraeumen(tester);
    },
  );

  testWidgets('Foto: Nach 502 bietet die App Wiederholung mit demselben Bild an', (
    tester,
  ) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    var fotoAufrufe = 0;
    final api = _api((request) async {
      if (request.url.path == '/api/ernaehrung/foto') {
        fotoAufrufe++;
        if (fotoAufrufe == 1) {
          return http.Response(
            jsonEncode({
              'meldung': 'Vision-Modell antwortete mit 503. Bitte versuche es später erneut.',
            }),
            502,
          );
        }
        return _fotoAntwort();
      }
      return http.Response('{}', 404);
    });
    addTearDown(api.dispose);
    final picker = _FakeImagePicker();
    await _pumpen(
      tester,
      _NavHost(
        ziel: () => HinzufuegenScreen(
          weg: 'foto',
          mahlzeit: 'abendessen',
          datum: DateTime.utc(2026, 12, 27),
          imagePicker: picker,
        ),
      ),
      db,
      api,
      settle: false,
    );
    await tester.tap(find.text('Erfassung öffnen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();

    expect(find.textContaining('antwortete mit 503'), findsOneWidget);
    expect(find.byKey(const Key('foto_erneut_versuchen')), findsOneWidget);

    await tester.tap(find.byKey(const Key('foto_erneut_versuchen')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();

    expect(fotoAufrufe, 2);
    expect(
      find.text('Ofengemüse mit Kartoffeln und Kräuterquark'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await _aufraeumen(tester);
  });

  testWidgets(
    'Scanner: Dauerhaft verweigerte Berechtigung zeigt Einstellungen-Button',
    (tester) async {
      final db = AppDb(NativeDatabase.memory());
      addTearDown(db.close);
      final api = _api((request) async => http.Response('{}', 200));
      addTearDown(api.dispose);
      final controller = _FakeScannerController()..fehler = true;
      addTearDown(() {
        if (!controller.disposed) controller.dispose();
      });
      var einstellungenGeoeffnet = false;
      await _pumpen(
        tester,
        HinzufuegenScreen(
          weg: 'scan',
          mahlzeit: 'snack',
          scannerController: controller,
          kameraBerechtigungStatus: () async =>
              PermissionStatus.permanentlyDenied,
          appEinstellungenOeffnen: () async {
            einstellungenGeoeffnet = true;
            return true;
          },
        ),
        db,
        api,
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.textContaining('Kamera-Berechtigung fehlt'), findsOneWidget);
      expect(find.text('App-Einstellungen öffnen'), findsOneWidget);

      await tester.tap(find.text('App-Einstellungen öffnen'));
      await tester.pump();
      expect(einstellungenGeoeffnet, isTrue);
      expect(tester.takeException(), isNull);
      await _aufraeumen(tester);
    },
  );
}
