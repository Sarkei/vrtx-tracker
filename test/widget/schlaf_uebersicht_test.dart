import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/theme.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/ui/gesundheit/schlaf_uebersicht.dart';

Future<HealthDay> _tag(AppDb db, {bool vollstaendig = true}) async {
  await db
      .into(db.healthDays)
      .insert(
        HealthDaysCompanion.insert(
          tagYmd: '2026-12-28',
          schlafDauerS: vollstaendig
              ? const Value(27000)
              : const Value.absent(),
          schlafScore: const Value(84),
          schlafQualitaet: const Value('Gut'),
          tiefS: const Value(5400),
          leichtS: const Value(14400),
          remS: vollstaendig ? const Value(5400) : const Value.absent(),
          wachS: const Value(1800),
          schlafHf: const Value(52),
          aktualisiert: DateTime.utc(2026, 12, 28, 8),
        ),
      );
  return (db.select(
    db.healthDays,
  )..where((t) => t.tagYmd.equals('2026-12-28'))).getSingle();
}

Future<void> _pumpen(
  WidgetTester tester,
  HealthDay tag,
  Brightness helligkeit,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 1000);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: vrtxThemeLight(),
      darkTheme: vrtxThemeDark(),
      themeMode: helligkeit == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: SchlafUebersicht(tag: tag, mitNachtwerten: true),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Schlafansicht beschriftet fehlende Phasen bei 320 px', (
    tester,
  ) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final tag = await _tag(db, vollstaendig: false);
    await _pumpen(tester, tag, Brightness.light);

    expect(find.text('Schlafdauer'), findsOneWidget);
    expect(find.text('Nicht gespeichert'), findsOneWidget);
    expect(find.text('84 / 100'), findsOneWidget);
    expect(find.text('Tiefschlaf: 90 min'), findsOneWidget);
    expect(find.text('Leichtschlaf: 240 min'), findsOneWidget);
    expect(find.text('REM-Schlaf: Nicht gespeichert'), findsOneWidget);
    expect(find.text('Wachzeit: 30 min'), findsOneWidget);
    expect(
      find.textContaining('nur die tatsächlich gemeldeten Phasen'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Dunkelansicht bleibt ohne Overflow und mit echten Nullwerten nutzbar',
    (tester) async {
      final db = AppDb(NativeDatabase.memory());
      addTearDown(db.close);
      final tag = await _tag(db);
      await db
          .into(db.healthDays)
          .insert(
            HealthDaysCompanion.insert(
              tagYmd: '2026-12-27',
              schlafDauerS: const Value(0),
              tiefS: const Value(0),
              aktualisiert: DateTime.utc(2026, 12, 27, 8),
            ),
          );
      await _pumpen(tester, tag, Brightness.dark);

      expect(find.text('7 h 30 min'), findsOneWidget);
      expect(find.text('REM-Schlaf: 90 min'), findsOneWidget);
      expect(find.text('Herzfrequenz: 52,0 bpm'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(SchlafUebersicht)).width,
        lessThanOrEqualTo(288),
      );
    },
  );
}
