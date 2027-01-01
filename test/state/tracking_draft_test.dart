import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/gps_draft.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/tracking_draft.dart';

void main() {
  late AppDb db;

  setUp(() {
    db = AppDb(NativeDatabase.memory());
  });
  tearDown(() => db.close());

  GpsDraft beispiel() => GpsDraft(
    typ: 'laufen',
    startedAt: DateTime(2027, 1, 1, 9, 30),
    punkte: const [
      [47.1, 11.1, 500.0],
      [47.2, 11.2, 505.0],
    ],
    segmentStarts: const [0],
    distanzM: 210.5,
    pausiertSek: 42,
    routeClientId: 'route-1',
  );

  test('Schreiben, Lesen und Löschen des Drafts', () async {
    expect(await trackingDraftLesen(db), isNull);

    await trackingDraftSpeichern(db, beispiel());
    final gelesen = await trackingDraftLesen(db);
    expect(gelesen, isNotNull);
    expect(gelesen!.typ, 'laufen');
    expect(gelesen.startedAt, DateTime(2027, 1, 1, 9, 30));
    expect(gelesen.punkte, hasLength(2));
    expect(gelesen.punkte[1], [47.2, 11.2, 505.0]);
    expect(gelesen.distanzM, 210.5);
    expect(gelesen.pausiertSek, 42);
    expect(gelesen.routeClientId, 'route-1');

    await trackingDraftLoeschen(db);
    expect(await trackingDraftLesen(db), isNull);
  });

  test('erneutes Speichern ersetzt den Draft vollständig (Singleton)', () async {
    await trackingDraftSpeichern(db, beispiel());
    await trackingDraftSpeichern(
      db,
      GpsDraft(
        typ: 'radfahren',
        startedAt: DateTime(2027, 1, 1, 10),
        punkte: const [
          [48.0, 12.0, 400.0],
        ],
        segmentStarts: const [0, 1],
      ),
    );
    final zeilen = await db.select(db.trackingDrafts).get();
    expect(zeilen, hasLength(1));
    final gelesen = await trackingDraftLesen(db);
    expect(gelesen!.typ, 'radfahren');
    expect(gelesen.punkte, hasLength(1));
    expect(gelesen.segmentStarts, [0, 1]);
  });
}
