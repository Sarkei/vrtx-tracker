import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/services/sprachausgabe.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/sprachausgabe_provider.dart';
import 'package:vrtx_tracker/state/settings.dart';
import 'package:vrtx_tracker/ui/training/guided_session_screen.dart';
import 'package:vrtx_tracker/ui/training/structured_template_editor_screen.dart';

import 'test_harness.dart';

const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
};

class _FakeSprachausgabe implements Sprachausgabe {
  final List<String> texte = [];
  bool _initialisiert = false;
  String? _fehler;

  @override
  bool get initialisiert => _initialisiert;
  @override
  String? get letzterFehler => _fehler;
  @override
  Future<bool> initialisieren() async {
    _initialisiert = true;
    return true;
  }

  @override
  Future<bool> ansagen(String text) async {
    texte.add(text);
    _initialisiert = true;
    return true;
  }

  @override
  Future<bool> wiederholen() async => false;

  @override
  Future<void> stoppen() async {}
  @override
  Future<void> dispose() async {}
}

AppDb _db() => AppDb(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

Future<int> _template(
  AppDb db,
  List<TemplateExercisesCompanion> exercises,
) async {
  final id = await db
      .into(db.workoutTemplates)
      .insert(
        WorkoutTemplatesCompanion.insert(
          clientId: 'template-guided',
          name: 'Geführt',
        ),
      );
  for (var i = 0; i < exercises.length; i++) {
    await db
        .into(db.templateExercises)
        .insert(
          exercises[i].copyWith(templateId: Value(id), sortIndex: Value(i)),
        );
  }
  return id;
}

Future<void> _cleanup(WidgetTester tester, ApiClient api) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 30));
  api.dispose();
}

void main() {
  testWidgets('Editor speichert EMOM-Intervall und Runden', (tester) async {
    final db = _db();
    addTearDown(db.close);
    final api = mockApi([], <http.Request>[]);
    await pumpMitEinstellungen(
      tester,
      const StructuredTemplateEditorScreen(),
      einstellungen: _lokal,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
      ],
      groesse: const Size(390, 844),
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Name der Vorlage'),
      'EMOM Test',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Übung'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Übungsname'),
      'Kniebeuge',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Sätze/Runden'), '1');
    await tester.tap(find.text('Einzelübung').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('EMOM').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Intervall in Sekunden'),
      '60',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Arbeitszeit in Sekunden'),
      '30',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Runden, optional bei Dauer'),
      '2',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Übernehmen'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Vorlage speichern'));
    await tester.pumpAndSettle();

    final row = await db.select(db.templateExercises).getSingle();
    expect(row.name, 'Kniebeuge');
    expect(row.blockTyp, 'emom');
    expect(row.intervalSec, 60);
    expect(row.workSec, 30);
    expect(row.rounds, 2);
    await _cleanup(tester, api);
  });

  testWidgets(
    'Supersatz ansagt Folgeübung, speichert Satz und Resume ohne Duplikat',
    (tester) async {
      final db = _db();
      addTearDown(db.close);
      final templateId = await _template(db, [
        TemplateExercisesCompanion.insert(
          templateId: 0,
          name: 'Bankdrücken',
          sortIndex: 0,
          targetSets: const Value(1),
          repsMin: const Value(8),
          repsMax: const Value(10),
          weightKg: const Value(60),
          restSec: const Value(30),
          blockClientId: const Value('block-a'),
          blockTyp: const Value('supersatz'),
          blockPosition: const Value(0),
        ),
        TemplateExercisesCompanion.insert(
          templateId: 0,
          name: 'Rudern',
          sortIndex: 1,
          targetSets: const Value(1),
          repsMin: const Value(10),
          repsMax: const Value(12),
          weightKg: const Value(40),
          restSec: const Value(0),
          blockClientId: const Value('block-a'),
          blockTyp: const Value('supersatz'),
          blockPosition: const Value(1),
        ),
      ]);
      final api = mockApi([], <http.Request>[]);
      final tts = _FakeSprachausgabe();
      await pumpMitEinstellungen(
        tester,
        GuidedSessionScreen(templateId: templateId),
        einstellungen: _lokal,
        overrides: [
          dbProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(api),
          sprachausgabeProvider.overrideWithValue(tts),
        ],
        groesse: const Size(390, 844),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Bankdrücken'), findsOneWidget);
      expect(find.textContaining('Rudern, Supersatz'), findsOneWidget);
      expect(tts.texte.join(' '), contains('Jetzt: Bankdrücken'));
      expect(tts.texte.join(' '), contains('Danach: Rudern'));
      expect(tts.texte.join(' '), contains('60 Kilogramm'));

      await tester.tap(find.byKey(const Key('guided-complete')));
      await tester.pump(const Duration(milliseconds: 600));
      var sets = await db.select(db.sessionSets).get();
      expect(sets, hasLength(1));
      expect(sets.single.done, isTrue);
      expect(sets.single.reps, 8);
      expect(sets.single.weightKg, 60);
      expect(sets.single.blockTyp, 'supersatz');
      expect(sets.single.blockClientId, 'block-a');
      expect(sets.single.runde, 1);
      expect(find.text('Pause'), findsOneWidget);

      final session = await db.select(db.workoutSessions).getSingle();
      await _cleanup(tester, api);
      final resumeApi = mockApi([], <http.Request>[]);
      final resumeTts = _FakeSprachausgabe();
      await pumpMitEinstellungen(
        tester,
        GuidedSessionScreen(sessionId: session.id),
        einstellungen: _lokal,
        overrides: [
          dbProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(resumeApi),
          sprachausgabeProvider.overrideWithValue(resumeTts),
        ],
        groesse: const Size(390, 844),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Pause'), findsOneWidget);
      sets = await db.select(db.sessionSets).get();
      expect(sets, hasLength(1));

      await tester.tap(find.widgetWithText(FilledButton, 'Pause überspringen'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Rudern'), findsOneWidget);
      await tester.tap(find.byKey(const Key('guided-complete')));
      await tester.pump(const Duration(milliseconds: 600));
      sets = await db.select(db.sessionSets).get();
      expect(sets, hasLength(2));
      expect(sets.last.exercise, 'Rudern');
      expect(sets.last.reps, 10);
      await _cleanup(tester, resumeApi);
    },
  );

  testWidgets('EMOM speichert automatisch abgelaufenes Intervall mit Dauer', (
    tester,
  ) async {
    final db = _db();
    addTearDown(db.close);
    final templateId = await _template(db, [
      TemplateExercisesCompanion.insert(
        templateId: 0,
        name: 'Kniebeuge',
        sortIndex: 0,
        targetSets: const Value(1),
        repsMin: const Value(12),
        repsMax: const Value(12),
        restSec: const Value(0),
        blockClientId: const Value('emom-a'),
        blockTyp: const Value('emom'),
        workSec: const Value(1),
        intervalSec: const Value(1),
        rounds: const Value(1),
      ),
    ]);
    final api = mockApi([], <http.Request>[]);
    final tts = _FakeSprachausgabe();
    await pumpMitEinstellungen(
      tester,
      GuidedSessionScreen(templateId: templateId),
      einstellungen: _lokal,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
        sprachausgabeProvider.overrideWithValue(tts),
      ],
      groesse: const Size(390, 844),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 600));

    final sets = await db.select(db.sessionSets).get();
    expect(sets, hasLength(1));
    expect(sets.single.done, isTrue);
    expect(sets.single.durationS, 1);
    expect(sets.single.reps, 12);
    expect(find.textContaining('Alle geplanten Schritte'), findsOneWidget);
    await _cleanup(tester, api);
  });

  testWidgets('AMRAP speichert die tatsächliche Runde statt immer Runde 1', (
    tester,
  ) async {
    final db = _db();
    addTearDown(db.close);
    final templateId = await _template(db, [
      TemplateExercisesCompanion.insert(
        templateId: 0,
        name: 'Burpees',
        sortIndex: 0,
        targetSets: const Value(1),
        repsMin: const Value(5),
        repsMax: const Value(5),
        restSec: const Value(0),
        blockClientId: const Value('amrap-a'),
        blockTyp: const Value('amrap'),
        durationMin: const Value(10),
      ),
    ]);
    final api = mockApi([], <http.Request>[]);
    final tts = _FakeSprachausgabe();
    await pumpMitEinstellungen(
      tester,
      GuidedSessionScreen(templateId: templateId),
      einstellungen: _lokal,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
        sprachausgabeProvider.overrideWithValue(tts),
      ],
      groesse: const Size(390, 844),
    );
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.byKey(const Key('guided-complete')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('Runde 2'), findsWidgets);
    await tester.tap(find.byKey(const Key('guided-complete')));
    await tester.pump(const Duration(milliseconds: 600));

    final sets = await db.select(db.sessionSets).get();
    expect(sets, hasLength(2));
    expect(sets.map((set) => set.runde).toList(), [1, 2]);
    expect(sets.map((set) => set.reps).toList(), [5, 5]);
    expect(tester.takeException(), isNull);
    await _cleanup(tester, api);
  });

  testWidgets('Fehlender Satz-Insert rollt den automatischen Tick zurück', (
    tester,
  ) async {
    final db = _db();
    var dbGeschlossen = false;
    addTearDown(() async {
      if (!dbGeschlossen) await db.close();
    });
    final templateId = await _template(db, [
      TemplateExercisesCompanion.insert(
        templateId: 0,
        name: 'Kniebeuge',
        sortIndex: 0,
        targetSets: const Value(1),
        repsMin: const Value(12),
        repsMax: const Value(12),
        restSec: const Value(0),
        blockClientId: const Value('emom-fehler'),
        blockTyp: const Value('emom'),
        workSec: const Value(1),
        intervalSec: const Value(1),
        rounds: const Value(2),
      ),
    ]);
    final api = mockApi([], <http.Request>[]);
    final tts = _FakeSprachausgabe();
    await pumpMitEinstellungen(
      tester,
      GuidedSessionScreen(templateId: templateId),
      einstellungen: _lokal,
      overrides: [
        dbProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
        sprachausgabeProvider.overrideWithValue(tts),
      ],
      groesse: const Size(390, 844),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.textContaining('Intervall: 1 s'), findsOneWidget);

    await db.close();
    dbGeschlossen = true;
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 600));

    expect(
      find.text('Der automatische Schritt konnte nicht gespeichert werden.'),
      findsOneWidget,
    );
    expect(find.textContaining('Intervall: 1 s'), findsOneWidget);
    expect(find.textContaining('Runde 1'), findsWidgets);
    expect(tester.takeException(), isNull);
    await _cleanup(tester, api);
    expect(tester.takeException(), isNull);
  });
}
