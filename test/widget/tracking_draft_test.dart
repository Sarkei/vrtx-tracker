import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:drift/native.dart';
import 'package:vrtx_tracker/core/gps_draft.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/state/tracking_draft.dart';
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

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<LocationPermission> requestPermission() async =>
      LocationPermission.whileInUse;

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      positionen.stream;
}

Widget _host() => Builder(
  builder: (context) => Scaffold(
    body: Center(
      child: FilledButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<bool>(
            builder: (_) =>
                TrackingScreen(typ: 'laufen', tileProvider: _TestTiles()),
          ),
        ),
        child: const Text('Tracking öffnen'),
      ),
    ),
  ),
);

void main() {
  late AppDb db;
  late _FakeGeolocator fake;

  Future<void> aufbau(
    WidgetTester tester, {
    required bool mitDraft,
    Size groesse = const Size(375, 812),
  }) async {
    final alt = GeolocatorPlatform.instance;
    fake = _FakeGeolocator();
    GeolocatorPlatform.instance = fake;
    addTearDown(() {
      GeolocatorPlatform.instance = alt;
      fake.positionen.close();
    });
    db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    if (mitDraft) {
      await trackingDraftSpeichern(
        db,
        GpsDraft(
          typ: 'laufen',
          startedAt: DateTime.now().subtract(const Duration(minutes: 10)),
          punkte: const [
            [47.1, 11.1, 500.0],
            [47.2, 11.2, 505.0],
            [47.3, 11.3, 510.0],
          ],
          distanzM: 350,
        ),
      );
    }
    final api = mockApi([], <http.Request>[]);
    addTearDown(api.dispose);
    await pumpMitEinstellungen(
      tester,
      _host(),
      einstellungen: _lokal,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
      ],
      groesse: groesse,
      settle: false,
    );
    await tester.tap(find.text('Tracking öffnen'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('offener Draft wird angeboten und Verwerfen löscht ihn', (
    tester,
  ) async {
    await aufbau(tester, mitDraft: true);
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(VrtxAlertDialog), findsOneWidget);
    expect(
      find.textContaining('nicht gespeicherte Aufzeichnung'),
      findsOneWidget,
    );
    await tester.tap(find.text('Verwerfen'));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(await trackingDraftLesen(db), isNull);
    // Keine Wiederherstellung: Start-Button wie bei einer neuen Einheit.
    expect(find.widgetWithText(FilledButton, 'Start'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Wiederherstellen übernimmt Punkte und zeigt Fortsetzen', (
    tester,
  ) async {
    // Breiteres Format: Die Test-Schrift ist 1em breit, die Statistik-
    // Zeile (Zeit/Distanz/Pace) braucht hier mehr Platz als auf Geräten.
    await aufbau(tester, mitDraft: true, groesse: const Size(800, 812));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('Wiederherstellen'));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    // Draft ist entschieden und aus der DB entfernt.
    expect(await trackingDraftLesen(db), isNull);
    // Pausenmodus: Fortsetzen statt Start, Distanz aus dem Draft (350 m).
    expect(find.widgetWithText(FilledButton, 'Fortsetzen'), findsOneWidget);
    expect(find.text('350 m'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('ohne Draft erscheint kein Wiederherstellen-Dialog', (
    tester,
  ) async {
    await aufbau(tester, mitDraft: false);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.byType(VrtxAlertDialog), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Start'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
