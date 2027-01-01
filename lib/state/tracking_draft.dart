import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;

import '../core/gps_draft.dart';
import '../data/db.dart';

/// Persistenz des GPS-Tracking-Drafts (Paket 2.4, F8a).
///
/// Es gibt höchstens einen offenen Draft: [trackingDraftSpeichern]
/// ersetzt den Bestand vollständig, [trackingDraftLoeschen] entfernt
/// ihn (normales Speichern/Verwerfen einer Aufzeichnung und nach einer
/// Wiederherstellung-Entscheidung gegen den Draft).

/// Schreibt den Draft (ersetzt einen vorhandenen vollständig).
Future<void> trackingDraftSpeichern(AppDb db, GpsDraft draft) async {
  await db.transaction(() async {
    await db.delete(db.trackingDrafts).go();
    await db
        .into(db.trackingDrafts)
        .insert(
          TrackingDraftsCompanion.insert(
            typ: draft.typ,
            startedAt: draft.startedAt,
            punkteJson: gpsPunkteJson(draft.punkte),
            segmentStartsJson: Value(
              gpsSegmentStartsJson(draft.segmentStarts),
            ),
            distanzM: Value(draft.distanzM),
            pausiertSek: Value(draft.pausiertSek),
            routeClientId: Value(draft.routeClientId),
            updatedAt: clock.now(),
          ),
        );
  });
}

/// Liest den offenen Draft, falls vorhanden.
Future<GpsDraft?> trackingDraftLesen(AppDb db) async {
  final zeile = await (db.select(
    db.trackingDrafts,
  )..limit(1)).getSingleOrNull();
  if (zeile == null) return null;
  return GpsDraft(
    typ: zeile.typ,
    startedAt: zeile.startedAt,
    punkte: gpsPunkteParsen(zeile.punkteJson),
    segmentStarts: gpsSegmentStartsParsen(zeile.segmentStartsJson),
    distanzM: zeile.distanzM,
    pausiertSek: zeile.pausiertSek,
    routeClientId: zeile.routeClientId,
  );
}

/// Entfernt den offenen Draft.
Future<void> trackingDraftLoeschen(AppDb db) async {
  await db.delete(db.trackingDrafts).go();
}
