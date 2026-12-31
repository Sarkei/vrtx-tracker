import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/cardio/route_editor_screen.dart';

import 'test_harness.dart';

const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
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

Map<String, dynamic> _routeAntwort() => {
  'profil': 'gravel',
  'zielDistanzM': 5000,
  'tatsaechlicheDistanzM': 5120,
  'dauerS': 1500,
  'encodedShape': '',
  'shape': [
    {'lat': 50.110, 'lon': 8.680},
    {'lat': 50.115, 'lon': 8.690},
    {'lat': 50.125, 'lon': 8.705},
  ],
  'manoever': [
    {
      'instruction': 'Starte auf dem Feldbergweg',
      'distanzM': 250,
      'dauerS': 60,
      'position': {'lat': 50.110, 'lon': 8.680},
    },
  ],
  'attribution': '© OpenStreetMap-Mitwirkende, ODbL',
  'start': {'lat': 50.110, 'lon': 8.680},
  'ziel': {'lat': 50.125, 'lon': 8.705},
  'datenStand': '2026-12-30T21:21:26Z',
  'quelle': 'Valhalla/OpenStreetMap',
  'kandidatenGeprueft': 1,
  'kandidatenErfolgreich': 1,
};

void main() {
  for (final dunkel in [false, true]) {
    testWidgets(
      'Routing-Ergebnis nutzt Surface und vollstaendigen Hilfetext: dunkel=$dunkel',
      (tester) async {
        final db = AppDb(NativeDatabase.memory());
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(milliseconds: 30));
          await db.close();
        });
        final api = mockApi([_routeAntwort()], <http.Request>[]);
        api.konfiguriere(url: 'https://vrtx.test', token: 'test');
        addTearDown(api.dispose);
        await pumpMitEinstellungen(
          tester,
          RouteEditorScreen(tileProvider: _TestTiles()),
          einstellungen: _lokal,
          overrides: [
            dbProvider.overrideWithValue(db),
            apiClientProvider.overrideWithValue(api),
          ],
          dunkel: dunkel,
          groesse: const Size(390, 844),
          settle: false,
          debugBanner: false,
        );
        await tester.pump(const Duration(milliseconds: 350));

        final distanz = find.byKey(const Key('route_distanz'));
        final field = tester.widget<TextField>(distanz);
        expect(field.decoration?.helperMaxLines, 3);

        Future<void> eingabe(Key key, String text) async {
          final finder = find.byKey(key);
          await tester.ensureVisible(finder);
          await tester.enterText(finder, text);
        }

        await eingabe(const Key('route_start_lat'), '50.110');
        await eingabe(const Key('route_start_lon'), '8.680');
        await eingabe(const Key('route_ziel_lat'), '50.125');
        await eingabe(const Key('route_ziel_lon'), '8.705');
        final berechnen = find.byKey(const Key('route_berechnen'));
        await tester.ensureVisible(berechnen);
        await tester.tap(berechnen);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 30));

        final mapFinder = find.byType(FlutterMap);
        expect(mapFinder, findsOneWidget);
        final map = tester.widget<FlutterMap>(mapFinder);
        final context = tester.element(mapFinder);
        expect(
          map.options.backgroundColor,
          Theme.of(context).colorScheme.surface,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
