import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/util.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';

void main() {
  test('Verletzungsfilter prueft Bereich, Zeitraum und Loeschung', () async {
    final db = AppDb(NativeDatabase.memory());
    await db.into(db.verletzungen).insert(VerletzungenCompanion.insert(
        clientId: 'a', bereich: 'Brust', vonYmd: '2026-12-01'));
    await db.into(db.verletzungen).insert(VerletzungenCompanion.insert(
        clientId: 'b',
        bereich: 'beine',
        vonYmd: '2026-12-20',
        bisYmd: const Value('2026-12-25')));
    await db.into(db.verletzungen).insert(VerletzungenCompanion.insert(
        clientId: 'c',
        bereich: 'Alle',
        vonYmd: '2026-12-26',
        deletedAt: Value(clock.now())));
    await db.into(db.verletzungen).insert(VerletzungenCompanion.insert(
        clientId: 'd', bereich: 'Schulter', vonYmd: '2026-12-27'));

    final liste = await db.select(db.verletzungen).get();
    expect(verletzt(liste, 'Brust', '2026-12-28'), isTrue);
    expect(verletzt(liste, 'brust', '2026-12-28'), isTrue);
    expect(verletzt(liste, 'Bizeps', '2026-12-28'), isFalse);
    expect(verletzt(liste, 'Beine', '2026-12-23'), isTrue);
    expect(verletzt(liste, 'Beine', '2026-12-26'), isFalse);
    expect(verletzt(liste, 'Schulter', '2026-12-28'), isTrue);
    expect(verletzt(liste, 'Schulter', '2026-12-26'), isFalse);
    await db.close();
  });

  test('Momentum zaehlt Tage und Streak korrekt', () async {
    final db = AppDb(NativeDatabase.memory());
    final heute = clock.now();
    final gestern = heute.subtract(const Duration(days: 1));
    await db.into(db.workoutSessions).insert(WorkoutSessionsCompanion.insert(
        clientId: 's1',
        name: 'Kraft',
        startedAt: gestern,
        endedAt: Value(gestern.add(const Duration(hours: 1)))));
    await db.into(db.diaryEntries).insert(DiaryEntriesCompanion.insert(
        clientId: 'e1',
        tagYmd: ymd(gestern),
        mahlzeit: 'fruehstueck',
        name: 'Haferflocken',
        kcal: 300));
    await db.into(db.diaryEntries).insert(DiaryEntriesCompanion.insert(
        clientId: 'e2',
        tagYmd: ymd(heute),
        mahlzeit: 'fruehstueck',
        name: 'Haferflocken',
        kcal: 300));
    final supId = await db.into(db.supplements).insert(
        SupplementsCompanion.insert(clientId: 'sup1', name: 'Vitamin D'));
    await db.into(db.supplementLogs).insert(SupplementLogsCompanion.insert(
        supplementId: supId, tagYmd: ymd(heute), genommen: const Value(true)));

    final container =
        ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);
    final m = await container.read(momentumProvider.future);
    expect(m.trainingsTage7, 1);
    expect(m.ernaehrungsTage7, 2);
    expect(m.supplementTage7, 1);
    expect(m.streak, 2);
    await db.close();
  });
}
