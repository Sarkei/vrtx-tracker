import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/util.dart';
import '../data/db.dart';
import '../services/routing_dienst.dart';
import 'app_state.dart';
import 'settings.dart';

final routingDienstProvider = Provider<RoutingDienst>((ref) {
  return RoutingDienst(ref.watch(apiClientProvider));
});

/// Schema-21-Provider bleiben von den Bestands-Providern getrennt. Sie lesen
/// ausschließlich die identitätsspezifische lokale Datenbank.
final cardioPlaeneProvider = StreamProvider<List<CardioPlan>>((ref) {
  final db = ref.watch(dbProvider);
  final query = db.select(db.cardioPlans)
    ..where((t) => t.deletedAt.isNull())
    ..orderBy([
      (t) => OrderingTerm.asc(t.tagYmd),
      (t) => OrderingTerm.asc(t.id),
    ]);
  return query.watch();
});

final cardioRoutenProvider = StreamProvider<List<CardioRoute>>((ref) {
  final db = ref.watch(dbProvider);
  final query = db.select(db.cardioRoutes)
    ..where((t) => t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]);
  return query.watch();
});

final readinessVerlaufProvider = StreamProvider<List<ReadinessCheck>>((ref) {
  final db = ref.watch(dbProvider);
  final query = db.select(db.readinessChecks)
    ..where((t) => t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.desc(t.tagYmd)]);
  return query.watch();
});

final readinessHeuteProvider = StreamProvider<ReadinessCheck?>((ref) {
  final db = ref.watch(dbProvider);
  final heute = ymd(clock.now());
  final query = db.select(db.readinessChecks)
    ..where((t) => t.tagYmd.equals(heute) & t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.desc(t.id)])
    ..limit(1);
  return query.watch().map((liste) => liste.isEmpty ? null : liste.first);
});

final gesundheitTagProvider = StreamProvider.family<HealthDay?, String>((
  ref,
  tagYmd,
) {
  final db = ref.watch(dbProvider);
  final query = db.select(db.healthDays)..where((t) => t.tagYmd.equals(tagYmd));
  return query.watch().map((liste) => liste.isEmpty ? null : liste.first);
});
