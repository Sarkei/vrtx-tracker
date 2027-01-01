import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/data/tagesvorlagen.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/settings.dart';

import 'test_harness.dart';

const _lokal = {
  'auth_mode': 'lokal',
  'onboarding_completed': true,
  'display_name': 'Tim Test',
  'kalorien_ziel': 2400,
  'server_url': 'https://vrtx.example.de',
};

ApiClient _api(List<http.Request> anfragen, int tagesStatus) {
  final api = ApiClient(
    client: MockClient((request) async {
      anfragen.add(request);
      if (request.url.path == '/api/sync/tagesvorlagen') {
        return http.Response(
          jsonEncode(
            tagesStatus == 404
                ? {'fehler': 'Endpunkt nicht vorhanden'}
                : {'gespeichert': 1, 'geloescht': 1},
          ),
          tagesStatus,
        );
      }
      return http.Response('{}', 200);
    }),
  );
  api.konfiguriere(url: 'https://vrtx.example.de', token: 'test-token');
  return api;
}

Future<DiaryEntry> _eintrag(AppDb db, String name) async {
  final id = await db
      .into(db.diaryEntries)
      .insert(
        DiaryEntriesCompanion.insert(
          clientId: 'diary-${name}',
          tagYmd: '2026-12-28',
          mahlzeit: 'fruehstueck',
          name: name,
          kcal: 300,
          portionAmount: const Value(1),
          portionUnit: const Value('Portion'),
        ),
      );
  return (db.select(
    db.diaryEntries,
  )..where((t) => t.id.equals(id))).getSingle();
}

Future<void> _pumpUndSync(WidgetTester tester, AppDb db, ApiClient api) async {
  late Future<void> syncFuture;
  await pumpMitEinstellungen(
    tester,
    Consumer(
      builder: (context, ref, _) {
        final status = ref.watch(syncStatusProvider);
        return Scaffold(
          body: Column(
            children: [
              Text(status, key: const Key('sync_status')),
              FilledButton(
                key: const Key('sync_start'),
                onPressed: () => syncFuture = pushUngesichert(ref),
                child: const Text('Sync starten'),
              ),
            ],
          ),
        );
      },
    ),
    einstellungen: _lokal,
    overrides: [
      dbProvider.overrideWithValue(db),
      apiClientProvider.overrideWithValue(api),
    ],
  );
  await tester.tap(find.byKey(const Key('sync_start')));
  await syncFuture;
  await tester.pumpAndSettle();
}

Future<void> _bestand(AppDb db) async {
  final quelle = await _eintrag(db, 'aktiv');
  await tagesvorlageSpeichern(
    db,
    name: 'Aktive Tagesvorlage',
    eintraege: [quelle],
  );
  final geloeschteId = await tagesvorlageSpeichern(
    db,
    name: 'Gelöschte Tagesvorlage',
    eintraege: [quelle],
  );
  final geloeschte = await (db.select(
    db.dayTemplates,
  )..where((t) => t.id.equals(geloeschteId))).getSingle();
  await tagesvorlageLoeschen(db, geloeschte);
  await db.tombstone('diary', 'diary-delete-0001');
}

void main() {
  testWidgets(
    'Tagesvorlagen-Sync markiert Upsert und eigenen Tombstone nach Erfolg',
    (tester) async {
      final db = AppDb(NativeDatabase.memory());
      addTearDown(db.close);
      final anfragen = <http.Request>[];
      final api = _api(anfragen, 200);
      addTearDown(api.dispose);
      await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 12)), () async {
        await _bestand(db);
        await _pumpUndSync(tester, db, api);

        final aktiv = await (db.select(
          db.dayTemplates,
        )..where((t) => t.deletedAt.isNull())).getSingle();
        expect(aktiv.synced, isTrue);
        final tombstones = await db.select(db.syncTombstones).get();
        expect(
          tombstones.singleWhere((t) => t.entityType == 'day_template').synced,
          isTrue,
        );
        expect(
          tombstones.singleWhere((t) => t.entityType == 'diary').synced,
          isTrue,
        );
        expect((await db.select(db.diaryEntries).getSingle()).synced, isTrue);
        expect(find.text('Lokale Daten sind synchronisiert.'), findsOneWidget);

        final generisch = anfragen.singleWhere(
          (r) => r.url.path == '/api/sync/loeschungen',
        );
        final generischBody =
            jsonDecode(generisch.body) as Map<String, dynamic>;
        expect(generischBody['loeschungen'], hasLength(1));
        expect(generischBody['loeschungen'][0]['entityType'], 'diary');
        final tagesRequest = anfragen.singleWhere(
          (r) => r.url.path == '/api/sync/tagesvorlagen',
        );
        final tagesBody = jsonDecode(tagesRequest.body) as Map<String, dynamic>;
        expect(tagesBody['vorlagen'], hasLength(1));
        expect(tagesBody['loeschungen'], hasLength(1));
        expect(tagesBody['vorlagen'][0]['items'][0]['mahlzeit'], 'fruehstueck');
        expect(
          anfragen.indexOf(generisch) < anfragen.indexOf(tagesRequest),
          isTrue,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });
    },
  );

  testWidgets(
    '404 haelt nur Tagesvorlagen lokal und laesst andere Sync-Bereiche erfolgreich',
    (tester) async {
      final db = AppDb(NativeDatabase.memory());
      addTearDown(db.close);
      final anfragen = <http.Request>[];
      final api = _api(anfragen, 404);
      addTearDown(api.dispose);
      await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 12)), () async {
        await _bestand(db);
        await _pumpUndSync(tester, db, api);

        const warnung =
            'Tagesvorlagen bleiben lokal, weil das Backend sie noch nicht unterstützt.';
        expect(find.text(warnung), findsOneWidget);
        expect(find.text('Lokale Daten sind synchronisiert.'), findsNothing);
        final aktiv = await (db.select(
          db.dayTemplates,
        )..where((t) => t.deletedAt.isNull())).getSingle();
        expect(aktiv.synced, isFalse);
        expect(aktiv.deletedAt, isNull);
        expect(await db.select(db.dayTemplateItems).get(), hasLength(1));
        final tombstones = await db.select(db.syncTombstones).get();
        expect(
          tombstones.singleWhere((t) => t.entityType == 'day_template').synced,
          isFalse,
        );
        expect(
          tombstones.singleWhere((t) => t.entityType == 'diary').synced,
          isTrue,
        );
        expect((await db.select(db.diaryEntries).getSingle()).synced, isTrue);
        final generisch = anfragen.singleWhere(
          (r) => r.url.path == '/api/sync/loeschungen',
        );
        final generischBody =
            jsonDecode(generisch.body) as Map<String, dynamic>;
        expect(generischBody['loeschungen'][0]['entityType'], 'diary');
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });
    },
  );
}
