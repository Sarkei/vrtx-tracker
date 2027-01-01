import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/backup.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/backup_sync.dart';

import '../widget/test_harness.dart';

void main() {
  late WidgetRef refErfasst;

  Future<void> aufbau(WidgetTester tester, AppDb db) async {
    await pumpMitEinstellungen(
      tester,
      Consumer(
        builder: (context, ref, _) {
          refErfasst = ref;
          return const SizedBox.shrink();
        },
      ),
      einstellungen: const {
        'auth_mode': 'lokal',
        'onboarding_completed': true,
      },
      overrides: [dbProvider.overrideWithValue(db)],
    );
  }

  Future<void> quelleFuellen(AppDb db) async {
    final uebungId = await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            clientId: const Value('ex-bank'),
            name: 'Bankdrücken',
            muscleGroup: 'Brust',
            equipment: 'Langhantel',
            isCustom: const Value(true),
            updatedAt: Value(DateTime.utc(2026, 12, 20, 10)),
          ),
        );
    final planId = await db
        .into(db.workoutPlans)
        .insert(
          WorkoutPlansCompanion.insert(
            clientId: const Value('plan-1'),
            name: 'Push/Pull',
            ziel: const Value('Muskelaufbau'),
            createdAt: Value(DateTime.utc(2026, 12, 20, 10)),
            updatedAt: Value(DateTime.utc(2026, 12, 20, 10)),
          ),
        );
    final tagId = await db
        .into(db.planDays)
        .insert(
          PlanDaysCompanion.insert(
            planId: planId,
            weekday: 1,
            label: const Value('Push'),
          ),
        );
    await db
        .into(db.planExercises)
        .insert(
          PlanExercisesCompanion.insert(
            dayId: tagId,
            exerciseId: Value(uebungId),
            name: 'Bankdrücken',
            sortIndex: 0,
            sets: const Value(4),
            reps: const Value(8),
          ),
        );
    await db
        .into(db.einstellungen)
        .insert(
          EinstellungenCompanion.insert(
            schluessel: 'akzent_farbe',
            wert: 'blau',
          ),
        );
    await db
        .into(db.einstellungen)
        .insert(
          EinstellungenCompanion.insert(
            schluessel: 'api_token_geheim',
            wert: 'darf-nicht-exportiert-werden',
          ),
        );
  }

  testWidgets('Roundtrip v2: Pläne, Bibliothek und Einstellungen', (
    tester,
  ) async {
    final db1 = AppDb(NativeDatabase.memory());
    addTearDown(db1.close);
    await quelleFuellen(db1);
    await aufbau(tester, db1);
    final json = await backupExportieren(refErfasst);

    final inhalt = backupParsen(json);
    expect(inhalt.version, 2);
    expect(inhalt.daten.keys, contains('trainingsplaene'));
    expect(inhalt.daten.keys, contains('uebungsbibliothek'));
    final einstellungenJson = jsonEncode(inhalt.daten['einstellungen']);
    expect(einstellungenJson, contains('akzent_farbe'));
    expect(
      einstellungenJson,
      isNot(contains('api_token_geheim')),
      reason: 'Sensible Schlüssel werden nie exportiert',
    );
    expect(json, isNot(contains('darf-nicht-exportiert-werden')));

    final db2 = AppDb(NativeDatabase.memory());
    addTearDown(db2.close);
    await aufbau(tester, db2);
    final ergebnis = await backupImportieren(refErfasst, json);
    expect(ergebnis.uebernommen, greaterThanOrEqualTo(3));

    final plaene = await db2.select(db2.workoutPlans).get();
    expect(plaene.single.name, 'Push/Pull');
    expect(plaene.single.clientId, 'plan-1');
    final tage = await db2.select(db2.planDays).get();
    expect(tage.single.weekday, 1);
    final planUebungen = await db2.select(db2.planExercises).get();
    expect(planUebungen.single.name, 'Bankdrücken');
    expect(planUebungen.single.sets, 4);
    final bibliothek = await db2.select(db2.exercises).get();
    expect(bibliothek.single.name, 'Bankdrücken');
    expect(
      planUebungen.single.exerciseId,
      bibliothek.single.id,
      reason: 'Plan-Übungs-Verweis löst auf die lokale Bibliotheks-ID auf',
    );
    final einstellungen = await db2.select(db2.einstellungen).get();
    expect(einstellungen.single.schluessel, 'akzent_farbe');
    expect(einstellungen.single.wert, 'blau');
  });

  testWidgets('neuerer lokaler Plan wird vom älteren Backup nicht ersetzt', (
    tester,
  ) async {
    final db1 = AppDb(NativeDatabase.memory());
    addTearDown(db1.close);
    await quelleFuellen(db1);
    await aufbau(tester, db1);
    final json = await backupExportieren(refErfasst);

    final db2 = AppDb(NativeDatabase.memory());
    addTearDown(db2.close);
    await db2
        .into(db2.workoutPlans)
        .insert(
          WorkoutPlansCompanion.insert(
            clientId: const Value('plan-1'),
            name: 'Lokaler neuerer Name',
            createdAt: Value(DateTime.utc(2026, 12, 28, 10)),
            updatedAt: Value(DateTime.utc(2026, 12, 28, 10)),
          ),
        );
    await aufbau(tester, db2);
    await backupImportieren(refErfasst, json);
    final plaene = await db2.select(db2.workoutPlans).get();
    expect(plaene.single.name, 'Lokaler neuerer Name');
    expect(await db2.select(db2.planDays).get(), isEmpty);
  });

  testWidgets('v1-Backup ohne Zusatzgruppen bleibt importierbar', (
    tester,
  ) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    await aufbau(tester, db);
    final v1 = jsonEncode({
      'format': 'vrtx-backup',
      'version': 1,
      'exportiertAm': '2026-12-31T10:00:00.000Z',
      'daten': {'sessions': <Object>[], 'tombstones': <Object>[]},
    });
    final ergebnis = await backupImportieren(refErfasst, v1);
    expect(ergebnis.uebernommen, 0);
  });

  test('Parser akzeptiert v1 und v2, lehnt v3 und kaputtes JSON ab', () {
    expect(
      backupParsen(
        '{"format":"vrtx-backup","version":1,"daten":{}}',
      ).version,
      1,
    );
    expect(
      backupParsen(
        '{"format":"vrtx-backup","version":2,"daten":{}}',
      ).version,
      2,
    );
    expect(
      () => backupParsen('{"format":"vrtx-backup","version":3,"daten":{}}'),
      throwsA(isA<BackupFormatException>()),
    );
    expect(
      () => backupParsen('{kaputt'),
      throwsA(isA<BackupFormatException>()),
    );
    expect(einstellungIstSensibel('vrtx_jwt_token'), isTrue);
    expect(einstellungIstSensibel('garmin_passwort'), isTrue);
    expect(einstellungIstSensibel('akzent_farbe'), isFalse);
  });
}
