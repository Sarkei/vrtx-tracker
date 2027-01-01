import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/util.dart';
import '../data/db.dart';
import 'app_state.dart';

/// Aus `app_state.dart` ausgelagert (Paket 2.5, C11): Supplements,
/// Körperumfänge, Verletzungen, Muskelkarte und Momentum. Öffentliche
/// Namen bleiben unverändert; `app_state.dart` re-exportiert diese
/// Datei, damit keine Aufrufer brechen.

/* -------------------------------------------------------- Supplements */

final supplementsProvider = StreamProvider<List<Supplement>>((ref) {
  final db = ref.watch(dbProvider);
  final query = db.select(db.supplements)
    ..where((t) => t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.asc(t.name)]);
  return query.watch();
});

final supplementLogsTagProvider =
    StreamProvider.family<List<SupplementLog>, String>((ref, tagYmd) {
      final db = ref.watch(dbProvider);
      final query = db.select(db.supplementLogs)
        ..where((t) => t.tagYmd.equals(tagYmd));
      return query.watch();
    });

String neueClientId(String praefix) => neueEindeutigeClientId(praefix);

Future<void> supplementAnlegen(
  WidgetRef ref, {
  required String name,
  double? dosisMg,
}) async {
  final db = ref.read(dbProvider);
  await db
      .into(db.supplements)
      .insert(
        SupplementsCompanion.insert(
          clientId: neueClientId('sup'),
          name: name,
          dosisMg: Value(dosisMg),
        ),
      );
}

Future<void> supplementLoeschen(WidgetRef ref, Supplement supplement) async {
  final db = ref.read(dbProvider);
  await (db.update(
    db.supplements,
  )..where((t) => t.id.equals(supplement.id))).write(
    SupplementsCompanion(
      deletedAt: Value(clock.now()),
      aktiv: const Value(false),
      synced: const Value(false),
      updatedAt: Value(clock.now()),
    ),
  );
  await db.tombstone('supplement', supplement.clientId);
}

/// Kehrt [supplementLoeschen] um (Undo, F15): Eintrag wird wieder aktiv,
/// der Tombstone entfällt und der Stand wird als unsynchronisiert markiert.
Future<void> supplementWiederherstellen(
  WidgetRef ref,
  Supplement supplement,
) async {
  final db = ref.read(dbProvider);
  await db.transaction(() async {
    await (db.update(
      db.supplements,
    )..where((t) => t.id.equals(supplement.id))).write(
      SupplementsCompanion(
        deletedAt: const Value(null),
        aktiv: const Value(true),
        synced: const Value(false),
        updatedAt: Value(clock.now()),
      ),
    );
    await db.tombstoneEntfernen('supplement', supplement.clientId);
  });
}

Future<void> supplementLogSetzen(
  WidgetRef ref, {
  required Supplement supplement,
  required String tagYmd,
  required bool genommen,
}) async {
  final db = ref.read(dbProvider);
  await db
      .into(db.supplementLogs)
      .insertOnConflictUpdate(
        SupplementLogsCompanion.insert(
          supplementId: supplement.id,
          tagYmd: tagYmd,
          genommen: Value(genommen),
          updatedAt: Value(clock.now()),
          synced: const Value(false),
        ),
      );
}

/* ----------------------------------------------------- Koerperumfange */

final umfangHeuteProvider = StreamProvider<KoerperUmfang?>((ref) {
  final db = ref.watch(dbProvider);
  final heute = ymd(clock.now());
  final query = db.select(db.koerperUmfange)
    ..where((t) => t.tagYmd.equals(heute));
  return query.watchSingleOrNull();
});

final umfangReiheProvider = StreamProvider<List<KoerperUmfang>>((ref) {
  final db = ref.watch(dbProvider);
  final von = ymd(clock.now().subtract(const Duration(days: 90)));
  final query = db.select(db.koerperUmfange)
    ..where((t) => t.tagYmd.isBiggerOrEqualValue(von))
    ..orderBy([(t) => OrderingTerm.asc(t.tagYmd)]);
  return query.watch();
});

Future<void> umfangSpeichern(
  WidgetRef ref, {
  required String tagYmd,
  double? bauchCm,
  double? brustCm,
  double? bizepsCm,
  double? oberschenkelCm,
  double? wadeCm,
  double? halsCm,
  double? kfaProzent,
}) async {
  final db = ref.read(dbProvider);
  await db
      .into(db.koerperUmfange)
      .insertOnConflictUpdate(
        KoerperUmfangeCompanion.insert(
          tagYmd: tagYmd,
          updatedAt: clock.now(),
          bauchCm: Value(bauchCm),
          brustCm: Value(brustCm),
          bizepsCm: Value(bizepsCm),
          oberschenkelCm: Value(oberschenkelCm),
          wadeCm: Value(wadeCm),
          halsCm: Value(halsCm),
          kfaProzent: Value(kfaProzent),
          synced: const Value(false),
        ),
      );
}

/* ------------------------------------------------------- Verletzungen */

final verletzungenProvider = StreamProvider<List<Verletzung>>((ref) {
  final db = ref.watch(dbProvider);
  final query = db.select(db.verletzungen)
    ..where((t) => t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.desc(t.vonYmd)]);
  return query.watch();
});

/// Wahr, wenn eine aktive Verletzung den Bereich abdeckt.
bool verletzt(List<Verletzung> liste, String bereich, String tagYmd) {
  for (final v in liste) {
    if (v.deletedAt != null) continue;
    final sollBereich = v.bereich.toLowerCase();
    if (sollBereich != bereich.toLowerCase() && sollBereich != 'alle') continue;
    if (tagYmd.compareTo(v.vonYmd) < 0) continue;
    if (v.bisYmd != null && tagYmd.compareTo(v.bisYmd!) > 0) continue;
    return true;
  }
  return false;
}

Future<void> verletzungSpeichern(
  WidgetRef ref, {
  Verletzung? bestehend,
  required String bereich,
  required String vonYmd,
  String? bisYmd,
  String? notiz,
}) async {
  final db = ref.read(dbProvider);
  final daten = VerletzungenCompanion.insert(
    clientId: bestehend?.clientId ?? neueClientId('ver'),
    bereich: bereich,
    vonYmd: vonYmd,
    bisYmd: Value(bisYmd),
    notiz: Value(notiz),
    updatedAt: Value(clock.now()),
    synced: const Value(false),
  );
  if (bestehend == null) {
    await db.into(db.verletzungen).insert(daten);
  } else {
    await (db.update(
      db.verletzungen,
    )..where((t) => t.id.equals(bestehend.id))).write(daten);
  }
}

Future<void> verletzungLoeschen(WidgetRef ref, Verletzung verletzung) async {
  final db = ref.read(dbProvider);
  await (db.update(
    db.verletzungen,
  )..where((t) => t.id.equals(verletzung.id))).write(
    VerletzungenCompanion(
      deletedAt: Value(clock.now()),
      synced: const Value(false),
      updatedAt: Value(clock.now()),
    ),
  );
  await db.tombstone('verletzung', verletzung.clientId);
}

/// Kehrt [verletzungLoeschen] um (Undo, F15): Eintrag wird wieder aktiv,
/// der Tombstone entfällt und der Stand wird als unsynchronisiert markiert.
Future<void> verletzungWiederherstellen(
  WidgetRef ref,
  Verletzung verletzung,
) async {
  final db = ref.read(dbProvider);
  await db.transaction(() async {
    await (db.update(
      db.verletzungen,
    )..where((t) => t.id.equals(verletzung.id))).write(
      VerletzungenCompanion(
        deletedAt: const Value(null),
        synced: const Value(false),
        updatedAt: Value(clock.now()),
      ),
    );
    await db.tombstoneEntfernen('verletzung', verletzung.clientId);
  });
}

/* -------------------------------------------------------- Muskelkarte */

final muskelkarteProvider = StreamProvider.family<Map<String, int>, int>((
  ref,
  tage,
) {
  final db = ref.watch(dbProvider);
  final sessions =
      ref.watch(sessionsVerlaufProvider).valueOrNull ??
      const <WorkoutSession>[];
  // Fenster wie bisher: nicht gelöschte Sessions mit Start ab
  // jetzt - (tage - 1) Tage, ohne Obergrenze. Drift speichert DateTime
  // sekundengenau; der auf die Sekunde abgerundete Fensterbeginn trifft
  // daher dieselben Sessions wie der bisherige SQL-Vergleich.
  final vonRoh = clock.now().subtract(Duration(days: tage - 1));
  final von = DateTime.fromMillisecondsSinceEpoch(
    (vonRoh.millisecondsSinceEpoch ~/ 1000) * 1000,
  );
  // Aufsteigende Session-ID wie bei der bisherigen ungeordneten
  // Sessions-Abfrage (Rowid-Reihenfolge), damit die Einfügereihenfolge
  // der Gruppen und damit die UI-Reihenfolge bei Gleichstand gleich
  // bleibt.
  final fensterSessions = [
    for (final session in sessions)
      if (!session.startedAt.isBefore(von)) session,
  ]..sort((a, b) => a.id.compareTo(b.id));
  final query = db.select(db.sessionSets);
  if (fensterSessions.isEmpty) {
    // Kein Treffer möglich; -1 ist keine vergebene Session-ID
    // (autoIncrement ab 1). isIn mit leerer Liste wird vermieden.
    query.where((t) => t.sessionId.equals(-1));
  } else {
    // F10: Alle erledigten Sätze des Fensters in EINER Abfrage statt
    // einer Abfrage je Session (vorher N+1).
    query.where(
      (t) =>
          t.sessionId.isIn(fensterSessions.map((s) => s.id)) &
          t.done.equals(true),
    );
  }
  return query.watch().asyncMap((saetze) async {
    final gruppen = <String, int>{};
    if (saetze.isEmpty) return gruppen;
    final uebungen = await db.select(db.exercises).get();
    final nameZuGruppe = {
      for (final u in uebungen) u.name.toLowerCase(): u.muscleGroup,
    };
    // Zählung in der bisherigen Reihenfolge: Sessions aufsteigend,
    // innerhalb der Session die Sätze in Abfrage Reihenfolge (der
    // gefilterte Gesamtzug behält je Session die bisherige Reihenfolge).
    final saetzeNachSession = <int, List<SessionSet>>{};
    for (final satz in saetze) {
      saetzeNachSession.putIfAbsent(satz.sessionId, () => []).add(satz);
    }
    for (final s in fensterSessions) {
      for (final satz in saetzeNachSession[s.id] ?? const <SessionSet>[]) {
        final gruppe = nameZuGruppe[satz.exercise.toLowerCase()] ?? 'Sonstiges';
        gruppen[gruppe] = (gruppen[gruppe] ?? 0) + 1;
      }
    }
    return gruppen;
  });
});

/* --------------------------------------------------- Momentum/Streak */

class MomentumDaten {
  final int trainingsTage7;
  final int ernaehrungsTage7;
  final int supplementTage7;
  final int streak;
  const MomentumDaten({
    required this.trainingsTage7,
    required this.ernaehrungsTage7,
    required this.supplementTage7,
    required this.streak,
  });
}

final momentumProvider = FutureProvider<MomentumDaten>((ref) async {
  final db = ref.watch(dbProvider);
  final heute = clock.now();
  final tage = [
    for (var i = 6; i >= 0; i--) ymd(heute.subtract(Duration(days: i))),
  ];
  var trainingsTage = 0;
  var ernaehrungsTage = 0;
  var supplementTage = 0;
  for (final tag in tage) {
    final session =
        await (db.select(db.workoutSessions)..where(
              (t) =>
                  t.deletedAt.isNull() &
                  t.startedAt.isBiggerOrEqualValue(DateTime.parse(tag)) &
                  t.startedAt.isSmallerOrEqualValue(
                    DateTime.parse(tag).add(const Duration(days: 1)),
                  ),
            ))
            .get();
    if (session.any((s) => s.endedAt != null)) trainingsTage += 1;
    final eintraege = await (db.select(
      db.diaryEntries,
    )..where((t) => t.tagYmd.equals(tag) & t.deletedAt.isNull())).get();
    if (eintraege.isNotEmpty) {
      ernaehrungsTage += 1;
      final logs = await (db.select(
        db.supplementLogs,
      )..where((t) => t.tagYmd.equals(tag) & t.genommen.equals(true))).get();
      if (logs.isNotEmpty) supplementTage += 1;
    }
  }
  var streak = 0;
  for (var i = 0; i < 90; i++) {
    final tag = ymd(heute.subtract(Duration(days: i)));
    final session =
        await (db.select(db.workoutSessions)..where(
              (t) =>
                  t.deletedAt.isNull() &
                  t.startedAt.isBiggerOrEqualValue(DateTime.parse(tag)) &
                  t.startedAt.isSmallerOrEqualValue(
                    DateTime.parse(tag).add(const Duration(days: 1)),
                  ),
            ))
            .get();
    final eintraege = await (db.select(
      db.diaryEntries,
    )..where((t) => t.tagYmd.equals(tag) & t.deletedAt.isNull())).get();
    final aktiv = session.any((s) => s.endedAt != null) || eintraege.isNotEmpty;
    if (aktiv) {
      streak += 1;
    } else if (i > 0) {
      break;
    }
  }
  return MomentumDaten(
    trainingsTage7: trainingsTage,
    ernaehrungsTage7: ernaehrungsTage,
    supplementTage7: supplementTage,
    streak: streak,
  );
});

