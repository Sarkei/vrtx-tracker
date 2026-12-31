import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/cardio/cardio_screen.dart';
import 'package:vrtx_tracker/ui/cardio/tracking_screen.dart';
import 'package:vrtx_tracker/ui/common.dart';

import '../../test/widget/test_harness.dart';

const _breiten = [320, 375, 768, 1024, 1440];
const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'onboarding_version': 1,
  'display_name': 'Tim Test',
  'gewicht_kg': 80.0,
};
const _weissesTile =
    'iVBORw0KGgoAAAANSUhEUgAAAQAAAAEAAQMAAABmvDolAAAAAXNSR0IB2cksfwAAAAlwSFlzAAALEwAACxMBAJqcGAAAAANQTFRF////p8QbyAAAAB9JREFUeJztwQENAAAAwqD3T20ON6AAAAAAAAAAAL4NIQAAAfFnIe4AAAAASUVORK5CYII=';

double _hoehe(int breite) {
  return breite == 320
      ? 800
      : breite == 375
      ? 812
      : breite == 768
      ? 1024
      : 900;
}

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

  @override
  Future<LocationPermission> checkPermission() async => berechtigung;

  @override
  Future<LocationPermission> requestPermission() async => berechtigung;

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      positionen.stream;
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

Future<void> _pump(
  WidgetTester tester,
  Widget home,
  AppDb db,
  int breite,
  bool dunkel,
) async {
  final api = mockApi([], <http.Request>[]);
  addTearDown(api.dispose);
  await pumpMitEinstellungen(
    tester,
    home,
    einstellungen: _lokal,
    overrides: [
      dbProvider.overrideWithValue(db),
      apiClientProvider.overrideWithValue(api),
    ],
    dunkel: dunkel,
    groesse: Size(breite.toDouble(), _hoehe(breite)),
    settle: false,
    debugBanner: false,
  );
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

Widget _trackingHost([_TestTiles? tiles]) => Builder(
  builder: (context) => Scaffold(
    body: Center(
      child: FilledButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<bool>(
            builder: (_) => TrackingScreen(
              typ: 'laufen',
              tileProvider: tiles ?? _TestTiles(),
            ),
          ),
        ),
        child: const Text('Tracking öffnen'),
      ),
    ),
  ),
);

Future<void> _kachelnVorbereiten(WidgetTester tester, _TestTiles tiles) async {
  final context = tester.element(find.byType(Scaffold).first);
  await tester.runAsync(() => precacheImage(tiles._bild, context));
  await tester.pump();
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

      testWidgets('cardio_detail_${breite}_$theme', (tester) async {
        await withClock(Clock.fixed(DateTime.utc(2026, 12, 27, 9)), () async {
          final db = AppDb(NativeDatabase.memory());
          addTearDown(db.close);
          await db
              .into(db.cardioActivities)
              .insert(
                CardioActivitiesCompanion.insert(
                  clientId: 'visual-cardio-detail',
                  typ: 'laufen',
                  startedAt: DateTime.utc(2026, 12, 26, 17, 30),
                  dauerS: 1800,
                  distanzM: 5000,
                  kcal: const Value(320),
                ),
              );
          await _pump(tester, const CardioScreen(), db, breite, dunkel);
          await tester.pump(const Duration(milliseconds: 350));
          await tester.pumpAndSettle();
          final eintrag = find.textContaining('5.00 km');
          await tester.ensureVisible(eintrag);
          await tester.tap(eintrag);
          await tester.pumpAndSettle();
          final detail = find.byKey(const Key('cardio_detail_page'));
          expect(detail, findsOneWidget);
          expect(find.byType(BackButton), findsOneWidget);
          await _bild(tester, detail, 'cardio_detail_${breite}_$theme');
          await _ende(tester);
        });
      });

      testWidgets('gps_tracking_${breite}_$theme', (tester) async {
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
          final tilesProvider = _TestTiles();
          await _pump(tester, _trackingHost(tilesProvider), db, breite, dunkel);
          await _kachelnVorbereiten(tester, tilesProvider);
          await tester.tap(find.text('Tracking öffnen'));
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pump(const Duration(milliseconds: 30));
          final page = find.byKey(const Key('gps_tracking_page'));
          expect(page, findsOneWidget);
          await tester.pumpAndSettle();
          final context = tester.element(page);
          final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
          expect(
            map.options.backgroundColor,
            Theme.of(context).colorScheme.surface,
          );
          final controls = tester.getRect(
            find.byKey(const Key('gps_tracking_controls')),
          );
          final expectedControlsWidth = breite < 768 ? breite - 32 : 720;
          expect(controls.width, expectedControlsWidth.toDouble());
          expect(controls.center.dx, breite / 2);
          final tiles = tester.widget<TileLayer>(find.byType(TileLayer));
          if (dunkel) {
            expect(tiles.tileBuilder, darkModeTileBuilder);
          } else {
            expect(tiles.tileBuilder, isNull);
          }
          await _bild(tester, page, 'gps_tracking_bereit_${breite}_$theme');
          final speichern = find.widgetWithText(FilledButton, 'Speichern');
          expect(tester.widget<FilledButton>(speichern).onPressed, isNull);

          await tester.tap(find.widgetWithText(FilledButton, 'Start'));
          await tester.pump(const Duration(milliseconds: 60));
          fake.positionen.add(_position(50.110, 8.680));
          await tester.pump();
          final mapNachErstemFix = tester.widget<FlutterMap>(
            find.byType(FlutterMap),
          );
          expect(mapNachErstemFix.mapController!.camera.zoom, 15);
          fake.positionen.add(
            _position(
              50.111,
              8.681,
              timestamp: DateTime.utc(2026, 12, 27, 9, 1),
            ),
          );
          await tester.pump(const Duration(milliseconds: 60));
          expect(find.byType(PolylineLayer), findsOneWidget);
          final trackingLayer = tester.widget<PolylineLayer>(
            find.byType(PolylineLayer),
          );
          expect(trackingLayer.polylines, hasLength(1));
          expect(trackingLayer.polylines.single.points, hasLength(2));
          await tester.pumpAndSettle();
          await _bild(tester, page, 'gps_tracking_${breite}_$theme');

          await tester.tap(find.widgetWithText(FilledButton, 'Pause'));
          await tester.pump(const Duration(milliseconds: 60));
          expect(
            find.widgetWithText(FilledButton, 'Fortsetzen'),
            findsOneWidget,
          );
          await tester.pumpAndSettle();
          await _bild(tester, page, 'gps_tracking_pause_${breite}_$theme');
          await tester.tap(find.widgetWithText(FilledButton, 'Fortsetzen'));
          await tester.pump(const Duration(milliseconds: 60));

          await tester.tap(find.byIcon(Icons.close));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          expect(find.byType(VrtxAlertDialog), findsOneWidget);
          await tester.pumpAndSettle();
          await _bild(
            tester,
            find.byType(Dialog),
            'gps_tracking_dialog_${breite}_$theme',
          );
          await tester.tap(find.widgetWithText(TextButton, 'Abbrechen'));
          await tester.pump(const Duration(milliseconds: 350));
          expect(find.byType(TrackingScreen), findsOneWidget);
          await _ende(tester);
        });
      });

      testWidgets('gps_tracking_fehler_${breite}_$theme', (tester) async {
        final alt = GeolocatorPlatform.instance;
        final fake = _FakeGeolocator()
          ..berechtigung = LocationPermission.denied;
        GeolocatorPlatform.instance = fake;
        addTearDown(() {
          GeolocatorPlatform.instance = alt;
          fake.positionen.close();
        });
        final db = AppDb(NativeDatabase.memory());
        addTearDown(db.close);
        final tilesProvider = _TestTiles();
        await _pump(tester, _trackingHost(tilesProvider), db, breite, dunkel);
        await _kachelnVorbereiten(tester, tilesProvider);
        await tester.tap(find.text('Tracking öffnen'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 30));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Start'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final meldung = find.ancestor(
          of: find.text('Standortberechtigung ist nötig.'),
          matching: find.byType(SnackBar),
        );
        expect(meldung, findsOneWidget);
        expect(find.widgetWithText(FilledButton, 'Start'), findsOneWidget);
        final bildschirm = find.byType(View);
        expect(bildschirm, findsOneWidget);
        final bereich = tester.getRect(meldung);
        expect(bereich.width, greaterThan(0));
        expect(bereich.height, greaterThan(0));
        expect(bereich.top, greaterThanOrEqualTo(0));
        expect(bereich.bottom, lessThanOrEqualTo(_hoehe(breite).toDouble()));
        await _bild(tester, bildschirm, 'gps_tracking_fehler_${breite}_$theme');
        await _ende(tester);
      });
    }
  }
}
