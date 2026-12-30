import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/core/util.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/gesundheit/garmin_detail.dart';

import '../../test/widget/test_harness.dart';

const _breiten = [320, 375, 768, 1024, 1440];
const _einstellungen = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'display_name': 'Tim Test',
};

Future<AppDb> _db() async {
  final db = AppDb(NativeDatabase.memory());
  final heute = DateTime.utc(2026, 12, 28);
  for (var i = 9; i >= 0; i--) {
    final tag = heute.subtract(Duration(days: i));
    final aktuell = i == 0;
    await db
        .into(db.healthDays)
        .insert(
          HealthDaysCompanion.insert(
            tagYmd: ymd(tag),
            schlafDauerS: Value(25200 + i * 300),
            schlafScore: Value(78 + i % 7),
            schlafQualitaet: const Value('Gut'),
            tiefS: Value(5400 + i * 60),
            leichtS: Value(13200 + i * 120),
            remS: aktuell ? const Value.absent() : Value(5400 + i * 90),
            wachS: const Value(1200),
            schlafHf: const Value(52),
            spo2Nacht: const Value(96.5),
            atemNacht: const Value(14.5),
            aktualisiert: tag,
          ),
        );
  }
  return db;
}

Size _groesse(int breite) =>
    Size(breite.toDouble(), breite == 320 ? 900 : _hoehe(breite));

double _hoehe(int breite) => breite == 375 ? 1000 : 1100;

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
      testWidgets('schlaf_detail_${breite}_$theme', (tester) async {
        await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 9)), () async {
          final db = await _db();
          addTearDown(db.close);
          final anfragen = <http.Request>[];
          final api = mockApi([], anfragen);
          addTearDown(api.dispose);
          await pumpMitEinstellungen(
            tester,
            const GarminDetailSeite(messart: GarminMessart.schlaf),
            einstellungen: _einstellungen,
            overrides: [
              dbProvider.overrideWithValue(db),
              apiClientProvider.overrideWithValue(api),
            ],
            dunkel: dunkel,
            groesse: _groesse(breite),
            settle: false,
          );
          await tester.pump(const Duration(milliseconds: 500));
          await tester.pump(const Duration(seconds: 2));
          expect(
            find.byKey(const Key('schlaf_dauer_hauptwert')),
            findsOneWidget,
          );
          expect(find.text('REM-Schlaf: Nicht gespeichert'), findsOneWidget);
          expect(find.text('Verlauf'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byKey(const Key('garmin_detail_page')),
            matchesGoldenFile('goldens/schlaf_detail_${breite}_$theme.png'),
          );
          expect(anfragen, isEmpty);

          if (breite == 320) {
            await tester.drag(
              find.byType(SingleChildScrollView).first,
              const Offset(0, -1400),
            );
            await tester.pump(const Duration(milliseconds: 300));
            await tester.pump(const Duration(seconds: 1));
            expect(find.text('Historie'), findsOneWidget);
            await expectLater(
              find.byKey(const Key('garmin_detail_page')),
              matchesGoldenFile('goldens/schlaf_historie_320_$theme.png'),
            );
          }
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 20));
        });
      });
    }
  }
}
