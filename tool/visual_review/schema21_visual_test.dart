import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/core/recipe_scaling.dart';
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/services/ernaehrung_ki_dienst.dart';
import 'package:vrtx_tracker/services/sprachausgabe.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/state/sprachausgabe_provider.dart';
import 'package:vrtx_tracker/ui/cardio/cardio_plan_editor.dart';
import 'package:vrtx_tracker/ui/cardio/route_detail_screen.dart';
import 'package:vrtx_tracker/ui/cardio/route_editor_screen.dart';
import 'package:vrtx_tracker/ui/einstellungen/funktionen_karte.dart';
import 'package:vrtx_tracker/ui/ernaehrung/rezept_editor_screen.dart';
import 'package:vrtx_tracker/ui/gesundheit/readiness_screen.dart';
import 'package:vrtx_tracker/ui/training/guided_session_screen.dart';

import '../../test/widget/test_harness.dart';

const _breiten = [320, 375, 768, 1024, 1440];
const _screens = [
  'guided',
  'readiness',
  'route_editor',
  'route_detail',
  'rezept_editor',
  'cardio_plan',
  'funktionen',
];
const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'onboarding_version': 1,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
};
final _jetzt = DateTime.utc(2026, 12, 27, 9);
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

class _FakeSprachausgabe implements Sprachausgabe {
  @override
  bool get initialisiert => true;
  @override
  String? get letzterFehler => null;
  @override
  Future<bool> initialisieren() async => true;
  @override
  Future<bool> ansagen(String text) async => true;
  @override
  Future<bool> wiederholen() async => true;
  @override
  Future<void> stoppen() async {}
  @override
  Future<void> dispose() async {}
}

class _Fixture {
  final Widget home;
  final List<Override> overrides;
  final bool mitKarte;

  const _Fixture(this.home, {this.overrides = const [], this.mitKarte = false});
}

AppDb _db() => AppDb(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

Future<int> _guidedTemplate(AppDb db) async {
  final templateId = await db
      .into(db.workoutTemplates)
      .insert(
        WorkoutTemplatesCompanion.insert(
          clientId: 'template-visual-21',
          name: 'Push Tag',
        ),
      );
  final rows = [
    TemplateExercisesCompanion.insert(
      templateId: templateId,
      name: 'Bankdrücken',
      sortIndex: 0,
      targetSets: const Value(3),
      repsMin: const Value(8),
      repsMax: const Value(10),
      weightKg: const Value(60),
      restSec: const Value(90),
      blockClientId: const Value('block-visual'),
      blockTyp: const Value('supersatz'),
      blockPosition: const Value(0),
    ),
    TemplateExercisesCompanion.insert(
      templateId: templateId,
      name: 'Rudern',
      sortIndex: 1,
      targetSets: const Value(3),
      repsMin: const Value(10),
      repsMax: const Value(12),
      weightKg: const Value(40),
      restSec: const Value(0),
      blockClientId: const Value('block-visual'),
      blockTyp: const Value('supersatz'),
      blockPosition: const Value(1),
    ),
  ];
  for (final row in rows) {
    await db.into(db.templateExercises).insert(row);
  }
  return templateId;
}

Future<CardioRoute> _route(AppDb db) async {
  await db
      .into(db.cardioRoutes)
      .insert(
        CardioRoutesCompanion.insert(
          clientId: 'route-visual-21',
          name: 'Feierabendrunde',
          profil: 'gravel',
          startUndZielKoordinaten: Value(
            jsonEncode({
              'start': {'lat': 50.110, 'lon': 8.680},
              'ziel': {'lat': 50.125, 'lon': 8.705},
              'datenStand': '2026-12-30T21:21:26Z',
              'quelle': 'Valhalla/OpenStreetMap',
            }),
          ),
          waypointsJson: const Value('[]'),
          zielDistanzM: const Value(5000),
          tatsaechlicheDistanzM: const Value(5120),
          dauerS: const Value(1500),
          shape: Value(
            jsonEncode({
              'encodedShape': '',
              'shape': [
                {'lat': 50.110, 'lon': 8.680},
                {'lat': 50.115, 'lon': 8.690},
                {'lat': 50.125, 'lon': 8.705},
              ],
            }),
          ),
          manoeverJson: Value(
            jsonEncode([
              {
                'instruction': 'Starte auf dem Feldbergweg',
                'distanzM': 250,
                'dauerS': 60,
                'position': {'lat': 50.110, 'lon': 8.680},
              },
              {
                'instruction': 'Biege rechts auf den Waldweg ab',
                'distanzM': 1200,
                'dauerS': 240,
                'position': {'lat': 50.115, 'lon': 8.690},
              },
            ]),
          ),
          attribution: const Value('© OpenStreetMap-Mitwirkende, ODbL'),
          createdAt: Value(_jetzt),
          updatedAt: Value(_jetzt),
        ),
      );
  return db.select(db.cardioRoutes).getSingle();
}

Future<_Fixture> _fixture(String name, AppDb db, _TestTiles tiles) async {
  switch (name) {
    case 'guided':
      final id = await _guidedTemplate(db);
      return _Fixture(
        GuidedSessionScreen(templateId: id),
        overrides: [
          sprachausgabeProvider.overrideWithValue(_FakeSprachausgabe()),
        ],
      );
    case 'readiness':
      await db
          .into(db.readinessChecks)
          .insert(
            ReadinessChecksCompanion.insert(
              clientId: 'readiness-visual-21',
              tagYmd: '2026-12-27',
              schlafDauerS: const Value(4 * 3600),
              schlafQualitaet: const Value(2),
              symptomeJson: const Value('[]'),
              stress: const Value(3),
              muskelkater: const Value(2),
              score: const Value(65),
              empfehlung: const Value('reduzieren'),
              erklaerung: const Value(
                'Die Schlafdauer liegt unter fünf Stunden.\nReduiere die Belastung und bestätige die Empfehlung ausdrücklich.',
              ),
              updatedAt: Value(_jetzt),
            ),
          );
      return const _Fixture(ReadinessScreen());
    case 'route_editor':
      return const _Fixture(RouteEditorScreen());
    case 'route_detail':
      final route = await _route(db);
      return _Fixture(
        RouteDetailScreen(zeile: route, tileProvider: tiles),
        mitKarte: true,
      );
    case 'rezept_editor':
      return const _Fixture(
        RezeptEditorScreen(
          kiErgebnis: RezeptKiErgebnis(
            rezept: Rezept(
              clientId: 'rezept-visual-21',
              name: 'Haferbowl mit Beeren',
              mahlzeit: 'fruehstueck',
              portionen: 2,
              anleitung: 'Alle Zutaten vermengen und die Beeren erst vor dem Servieren zugeben.',
              quelle: 'ki-rezept',
              kiKonfidenz: 0.82,
              kiHinweis: 'Alle Mengen und Nährwerte vor dem Speichern prüfen.',
              zutaten: [
                RezeptZutat(
                  name: 'Haferflocken',
                  gramm: 80,
                  portionAmount: 80,
                  portionUnit: 'g',
                  kcal: 296,
                  eiweiss: 10,
                  kohlenhydrate: 48,
                  fett: 6,
                  quelle: 'ki-rezept',
                  kiKonfidenz: 0.82,
                  sortIndex: 0,
                ),
                RezeptZutat(
                  name: 'Beeren',
                  gramm: 150,
                  portionAmount: 150,
                  portionUnit: 'g',
                  kcal: 75,
                  eiweiss: 1,
                  kohlenhydrate: 18,
                  fett: 0,
                  quelle: 'ki-rezept',
                  kiKonfidenz: 0.76,
                  sortIndex: 1,
                ),
              ],
            ),
            warnungen: [
              'Die Nährwerte sind ein KI-Entwurf und müssen vor dem Tracking geprüft werden.',
            ],
          ),
        ),
      );
    case 'cardio_plan':
      await db
          .into(db.cardioPlans)
          .insert(
            CardioPlansCompanion.insert(
              clientId: 'plan-visual-21',
              name: 'Lockerer Dauerlauf',
              typ: 'laufen',
              tagYmd: const Value('2026-12-27'),
              zieldistanzM: const Value(10000),
              zieldauerS: const Value(3600),
              intensitaetJson: const Value('{"stufe":"moderat"}'),
              status: const Value('geplant'),
              quelle: const Value('readiness'),
              readinessHinweis: const Value(
                'Reduzieren: Die Schlafdauer liegt unter fünf Stunden.',
              ),
              createdAt: Value(_jetzt),
              updatedAt: Value(_jetzt),
            ),
          );
      final plan = await db.select(db.cardioPlans).getSingle();
      return _Fixture(CardioPlanEditorScreen(plan: plan));
    case 'funktionen':
      return _Fixture(
        Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: const FunktionenKarte(),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    default:
      throw StateError('Unbekanntes Visual-Fixture: $name');
  }
}

Future<void> _pump(
  WidgetTester tester,
  _Fixture fixture,
  AppDb db,
  ApiClient api,
  int breite,
  bool dunkel,
) async {
  await pumpMitEinstellungen(
    tester,
    fixture.home,
    einstellungen: _lokal,
    overrides: [
      dbProvider.overrideWithValue(db),
      apiClientProvider.overrideWithValue(api),
      ...fixture.overrides,
    ],
    dunkel: dunkel,
    groesse: Size(breite.toDouble(), _hoehe(breite)),
    settle: false,
    debugBanner: false,
  );
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump(const Duration(milliseconds: 30));
  if (fixture.mitKarte) {
    final tiles = fixture.home is RouteDetailScreen
        ? (fixture.home as RouteDetailScreen).tileProvider! as _TestTiles
        : null;
    if (tiles != null) {
      final context = tester.element(find.byType(Scaffold).first);
      await tester.runAsync(() => precacheImage(tiles._bild, context));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

Future<void> _scrollGolden(
  WidgetTester tester,
  Finder target,
  String datei,
) async {
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      target,
      250,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 50,
    );
  }
  expect(target, findsOneWidget);
  await tester.ensureVisible(target);
  await tester.pump(const Duration(milliseconds: 100));
  final page = find.byType(Scaffold).first;
  expect(tester.takeException(), isNull);
  await expectLater(page, matchesGoldenFile('goldens/$datei.png'));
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

  for (final name in _screens) {
    for (final breite in _breiten) {
      for (final dunkel in [false, true]) {
        final theme = dunkel ? 'dunkel' : 'hell';
        testWidgets('schema21_${name}_${breite}_$theme', (tester) async {
          await withClock(Clock.fixed(_jetzt), () async {
            final db = _db();
            addTearDown(db.close);
            final api = mockApi([], <http.Request>[]);
            addTearDown(api.dispose);
            final tiles = _TestTiles();
            final fixture = await _fixture(name, db, tiles);
            await _pump(tester, fixture, db, api, breite, dunkel);
            final page = find.byType(Scaffold).first;
            expect(page, findsOneWidget);
            expect(tester.takeException(), isNull);
            if (name == 'route_detail') {
              final mapFinder = find.byType(FlutterMap);
              final map = tester.widget<FlutterMap>(mapFinder);
              final context = tester.element(mapFinder);
              expect(
                map.options.backgroundColor,
                Theme.of(context).colorScheme.surface,
              );
            }
            if (name == 'route_editor') {
              final field = tester.widget<TextField>(
                find.byKey(const Key('route_distanz')),
              );
              expect(field.decoration?.helperMaxLines, 3);
            }
            await expectLater(
              page,
              matchesGoldenFile(
                'goldens/schema21_${name}_${breite}_$theme.png',
              ),
            );
            final scrollName = 'schema21_${name}_${breite}_$theme';
            switch (name) {
              case 'guided':
                await _scrollGolden(
                  tester,
                  find.textContaining('Die verfügbare deutsche Systemstimme'),
                  '${scrollName}_scroll_tts',
                );
                break;
              case 'readiness':
                await _scrollGolden(
                  tester,
                  find.byKey(const Key('readiness_empfehlung_bestaetigen')),
                  '${scrollName}_scroll_bestaetigen',
                );
                break;
              case 'route_editor':
                await _scrollGolden(
                  tester,
                  find.byKey(const Key('route_berechnen')),
                  '${scrollName}_scroll_berechnen',
                );
                break;
              case 'route_detail':
                await _scrollGolden(
                  tester,
                  find.text('Biege rechts auf den Waldweg ab'),
                  '${scrollName}_scroll_manoever',
                );
                break;
              case 'rezept_editor':
                await _scrollGolden(
                  tester,
                  find.text('Beeren'),
                  '${scrollName}_scroll_zutat',
                );
                break;
              case 'cardio_plan':
                await _scrollGolden(
                  tester,
                  find.textContaining('Reduzieren:'),
                  '${scrollName}_scroll_readiness',
                );
                break;
              case 'funktionen':
                await _scrollGolden(
                  tester,
                  find.textContaining('Android-Home-Screen-Widgets'),
                  '${scrollName}_scroll_grenzen',
                );
                break;
            }
            await _ende(tester);
            expect(tester.takeException(), isNull);
          });
        });
      }
    }
  }
}
