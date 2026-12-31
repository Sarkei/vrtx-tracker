import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:drift/native.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/cardio/tracking_screen.dart';
import 'package:vrtx_tracker/ui/common.dart';

import 'test_harness.dart';

const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'display_name': 'Tim Test',
  'gewicht_kg': 80.0,
};

const _weissesTile =
    'iVBORw0KGgoAAAANSUhEUgAAAQAAAAEAAQMAAABmvDolAAAAAXNSR0IB2cksfwAAAAlwSFlzAAALEwAACxMBAJqcGAAAAANQTFRF////p8QbyAAAAB9JREFUeJztwQENAAAAwqD3T20ON6AAAAAAAAAAAL4NIQAAAfFnIe4AAAAASUVORK5CYII=';

class _TestTiles extends TileProvider {
  final _bild = MemoryImage(base64Decode(_weissesTile));

  @override
  ImageProvider<Object> getImage(
    TileCoordinates coordinates,
    TileLayer options,
  ) => _bild;
}

class _FakeGeolocator extends GeolocatorPlatform {
  final positionen = StreamController<Position>.broadcast();
  LocationPermission berechtigung = LocationPermission.whileInUse;
  int streamAufrufe = 0;

  @override
  Future<LocationPermission> checkPermission() async => berechtigung;

  @override
  Future<LocationPermission> requestPermission() async => berechtigung;

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    streamAufrufe++;
    return positionen.stream;
  }
}

Position _position(double lat, double lon, {DateTime? timestamp}) => Position(
  longitude: lon,
  latitude: lat,
  timestamp: timestamp ?? DateTime.utc(2026, 12, 27, 9),
  accuracy: 5,
  altitude: 100,
  altitudeAccuracy: 5,
  heading: 0,
  headingAccuracy: 5,
  speed: 0,
  speedAccuracy: 0,
);

Widget _host(TileProvider tiles) => Builder(
  builder: (context) => Scaffold(
    body: Center(
      child: FilledButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<bool>(
            builder: (_) => TrackingScreen(typ: 'laufen', tileProvider: tiles),
          ),
        ),
        child: const Text('Tracking öffnen'),
      ),
    ),
  ),
);

Future<void> _oeffnen(WidgetTester tester) async {
  await tester.tap(find.text('Tracking öffnen'));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 30));
}

Future<void> _starten(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, 'Start'));
  await tester.pump(const Duration(milliseconds: 60));
}

Future<void> _dialog(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.close));
  await tester.pump(const Duration(milliseconds: 350));
  expect(find.byType(VrtxAlertDialog), findsOneWidget);
}

String _statWert(WidgetTester tester, String titel) {
  final spalte = find
      .ancestor(of: find.text(titel), matching: find.byType(Column))
      .first;
  final werte = find.descendant(of: spalte, matching: find.byType(Text));
  return tester.widget<Text>(werte.first).data!;
}

Future<void> _ende(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 30));
}

Future<void> _pruefeLayout(WidgetTester tester, int breite, bool dunkel) async {
  final alt = GeolocatorPlatform.instance;
  final fake = _FakeGeolocator();
  GeolocatorPlatform.instance = fake;
  addTearDown(() {
    GeolocatorPlatform.instance = alt;
    fake.positionen.close();
  });
  final db = AppDb(NativeDatabase.memory());
  addTearDown(db.close);
  final api = mockApi([], <http.Request>[]);
  addTearDown(api.dispose);
  final hoehe = breite == 320
      ? 800.0
      : breite == 375
      ? 812.0
      : 900.0;
  await pumpMitEinstellungen(
    tester,
    _host(_TestTiles()),
    einstellungen: _lokal,
    overrides: [
      dbProvider.overrideWithValue(db),
      apiClientProvider.overrideWithValue(api),
    ],
    dunkel: dunkel,
    groesse: Size(breite.toDouble(), hoehe),
    settle: false,
    debugBanner: false,
  );
  await _oeffnen(tester);
  await tester.pumpAndSettle();
  final page = find.byKey(const Key('gps_tracking_page'));
  final context = tester.element(page);
  final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
  expect(map.options.backgroundColor, Theme.of(context).colorScheme.surface);
  final controls = find.byKey(const Key('gps_tracking_controls'));
  expect(controls, findsOneWidget);
  final rect = tester.getRect(controls);
  final expectedWidth = breite < 768 ? breite - 32 : 720;
  expect(rect.width, expectedWidth.toDouble());
  expect(rect.center.dx, breite / 2);
  expect(rect.left, greaterThanOrEqualTo(16));
  expect(rect.right, lessThanOrEqualTo(breite - 16));
  expect(tester.takeException(), isNull);
  await _ende(tester);
}

void main() {
  for (final dunkel in [false, true]) {
    for (final breite in [320, 375, 1440]) {
      testWidgets(
        'GPS Layout ${breite}px ${dunkel ? 'dunkel' : 'hell'}',
        (tester) async => _pruefeLayout(tester, breite, dunkel),
      );
    }
  }

  testWidgets(
    'Fehlende Standortfreigabe bleibt erklärable und startet keinen Stream',
    (tester) async {
      final alt = GeolocatorPlatform.instance;
      final fake = _FakeGeolocator()..berechtigung = LocationPermission.denied;
      GeolocatorPlatform.instance = fake;
      addTearDown(() {
        GeolocatorPlatform.instance = alt;
        fake.positionen.close();
      });
      final db = AppDb(NativeDatabase.memory());
      addTearDown(db.close);
      final api = mockApi([], <http.Request>[]);
      addTearDown(api.dispose);
      await pumpMitEinstellungen(
        tester,
        _host(_TestTiles()),
        einstellungen: _lokal,
        overrides: [
          dbProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(api),
        ],
        groesse: const Size(375, 812),
        settle: false,
      );
      await _oeffnen(tester);
      await _starten(tester);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Standortberechtigung ist nötig.'), findsWidgets);
      expect(find.widgetWithText(FilledButton, 'Start'), findsOneWidget);
      expect(fake.streamAufrufe, 0);
      expect(tester.takeException(), isNull);
      await _ende(tester);
    },
  );

  testWidgets(
    'Pause ignoriert weitere Positionen und Fortsetzen reaktiviert sie',
    (tester) async {
      await withClock(Clock.fixed(DateTime.utc(2026, 12, 27, 9)), () async {
        final alt = GeolocatorPlatform.instance;
        final fake = _FakeGeolocator();
        GeolocatorPlatform.instance = fake;
        addTearDown(() {
          GeolocatorPlatform.instance = alt;
          fake.positionen.close();
        });
        final db = AppDb(NativeDatabase.memory());
        addTearDown(db.close);
        final api = mockApi([], <http.Request>[]);
        addTearDown(api.dispose);
        await pumpMitEinstellungen(
          tester,
          _host(_TestTiles()),
          einstellungen: _lokal,
          overrides: [
            dbProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(api),
          ],
          groesse: const Size(375, 812),
          settle: false,
        );
        await _oeffnen(tester);
        await _starten(tester);
        fake.positionen.add(_position(50.110, 8.680));
        await tester.pump();
        fake.positionen.add(
          _position(
            50.111,
            8.681,
            timestamp: DateTime.utc(2026, 12, 27, 9, 0, 20),
          ),
        );
        await tester.pump(const Duration(milliseconds: 60));
        expect(find.byType(PolylineLayer), findsOneWidget);
        final distanz = _statWert(tester, 'Distanz');
        expect(distanz, isNot('0 m'));

        await tester.tap(find.widgetWithText(FilledButton, 'Pause'));
        await tester.pump(const Duration(milliseconds: 60));
        expect(find.widgetWithText(FilledButton, 'Fortsetzen'), findsOneWidget);
        fake.positionen.add(
          _position(
            50.120,
            8.690,
            timestamp: DateTime.utc(2026, 12, 27, 9, 0, 40),
          ),
        );
        await tester.pump(const Duration(milliseconds: 60));
        expect(_statWert(tester, 'Distanz'), distanz);

        await tester.tap(find.widgetWithText(FilledButton, 'Fortsetzen'));
        await tester.pump(const Duration(milliseconds: 60));
        fake.positionen.add(
          _position(
            50.121,
            8.691,
            timestamp: DateTime.utc(2026, 12, 27, 9, 1, 0),
          ),
        );
        await tester.pump(const Duration(milliseconds: 60));
        // Der erste Punkt nach der Pause beginnt ein neues Segment und darf
        // die während der Pause zurückgelegte Strecke nicht hinzufügen.
        expect(_statWert(tester, 'Distanz'), distanz);
        fake.positionen.add(
          _position(
            50.122,
            8.692,
            timestamp: DateTime.utc(2026, 12, 27, 9, 1, 20),
          ),
        );
        await tester.pump(const Duration(milliseconds: 60));
        expect(_statWert(tester, 'Distanz'), isNot(distanz));
        expect(tester.takeException(), isNull);
        await _ende(tester);
      });
    },
  );

  testWidgets('Abbrechen und Dialog-Dismiss beenden die Aufzeichnung nicht', (
    tester,
  ) async {
    await withClock(Clock.fixed(DateTime.utc(2026, 12, 27, 9)), () async {
      final alt = GeolocatorPlatform.instance;
      final fake = _FakeGeolocator();
      GeolocatorPlatform.instance = fake;
      addTearDown(() {
        GeolocatorPlatform.instance = alt;
        fake.positionen.close();
      });
      final db = AppDb(NativeDatabase.memory());
      addTearDown(db.close);
      final api = mockApi([], <http.Request>[]);
      addTearDown(api.dispose);
      await pumpMitEinstellungen(
        tester,
        _host(_TestTiles()),
        einstellungen: _lokal,
        overrides: [
          dbProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(api),
        ],
        groesse: const Size(375, 812),
        settle: false,
      );
      await _oeffnen(tester);
      await _starten(tester);

      await _dialog(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Abbrechen'));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(TrackingScreen), findsOneWidget);
      expect(find.byType(VrtxAlertDialog), findsNothing);

      await _dialog(tester);
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(TrackingScreen), findsOneWidget);
      expect(find.byType(VrtxAlertDialog), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Pause'), findsOneWidget);
      expect(await db.select(db.cardioActivities).get(), isEmpty);
      expect(tester.takeException(), isNull);
      await _ende(tester);
    });
  });

  testWidgets('Nur ausdrückliches Verwerfen schließt ohne Datensatz', (
    tester,
  ) async {
    await withClock(Clock.fixed(DateTime.utc(2026, 12, 27, 9)), () async {
      final alt = GeolocatorPlatform.instance;
      final fake = _FakeGeolocator();
      GeolocatorPlatform.instance = fake;
      addTearDown(() {
        GeolocatorPlatform.instance = alt;
        fake.positionen.close();
      });
      final db = AppDb(NativeDatabase.memory());
      addTearDown(db.close);
      final api = mockApi([], <http.Request>[]);
      addTearDown(api.dispose);
      await pumpMitEinstellungen(
        tester,
        _host(_TestTiles()),
        einstellungen: _lokal,
        overrides: [
          dbProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(api),
        ],
        groesse: const Size(375, 812),
        settle: false,
      );
      await _oeffnen(tester);
      await _starten(tester);
      await _dialog(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Verwerfen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.text('Tracking öffnen'), findsOneWidget);
      expect(find.byType(TrackingScreen), findsNothing);
      expect(await db.select(db.cardioActivities).get(), isEmpty);
      expect(tester.takeException(), isNull);
      await _ende(tester);
    });
  });

  testWidgets(
    'Speichern übernimmt Strecke und kehrt zur Ausgangsseite zurück',
    (tester) async {
      await withClock(Clock.fixed(DateTime.utc(2026, 12, 27, 9)), () async {
        final alt = GeolocatorPlatform.instance;
        final fake = _FakeGeolocator();
        GeolocatorPlatform.instance = fake;
        addTearDown(() {
          GeolocatorPlatform.instance = alt;
          fake.positionen.close();
        });
        final db = AppDb(NativeDatabase.memory());
        addTearDown(db.close);
        final anfragen = <http.Request>[];
        final api = mockApi([], anfragen);
        addTearDown(api.dispose);
        await pumpMitEinstellungen(
          tester,
          _host(_TestTiles()),
          einstellungen: _lokal,
          overrides: [
            dbProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(api),
          ],
          groesse: const Size(375, 812),
          settle: false,
        );
        await _oeffnen(tester);
        await _starten(tester);
        fake.positionen.add(_position(50.110, 8.680));
        await tester.pump();
        fake.positionen.add(
          _position(
            50.111,
            8.681,
            timestamp: DateTime.utc(2026, 12, 27, 9, 0, 20),
          ),
        );
        await tester.pump(const Duration(milliseconds: 60));
        await _dialog(tester);
        final speichern = find.descendant(
          of: find.byType(VrtxAlertDialog),
          matching: find.widgetWithText(FilledButton, 'Speichern'),
        );
        await tester.tap(speichern);
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('Tracking öffnen'), findsOneWidget);
        final eintraege = await db.select(db.cardioActivities).get();
        expect(eintraege, hasLength(1));
        expect(eintraege.single.typ, 'laufen');
        expect(eintraege.single.distanzM, greaterThan(0));
        expect(eintraege.single.trackJson, contains('50.111'));
        expect(anfragen, isEmpty);
        expect(tester.takeException(), isNull);
        await _ende(tester);
      });
    },
  );
}
