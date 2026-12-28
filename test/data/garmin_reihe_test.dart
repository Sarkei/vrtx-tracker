import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vrtx_tracker/core/util.dart';
import 'package:vrtx_tracker/data/api.dart';
import 'package:vrtx_tracker/data/db.dart';
import 'package:vrtx_tracker/state/app_state.dart';
import 'package:vrtx_tracker/state/dienste.dart';
import 'package:vrtx_tracker/state/settings.dart';

import '../widget/test_harness.dart';

void main() {
  test('datumKurz akzeptiert Kalendertage und ISO-Zeitstempel streng', () {
    expect(datumKurz('2026-12-28'), '2026-12-28');
    expect(datumKurz('2026-12-28T00:00:00.000Z'), '2026-12-28');
    expect(datumKurz('2026-02-30'), isNull);
    expect(datumKurz('28.12.2026'), isNull);
    expect(datumKurz('2026-12-28ungueltig'), isNull);
    expect(datumKurz('2026-12-28T25:00:00Z'), isNull);
    expect(datumKurz(null), isNull);
  });

  test('healthTagAusServer normalisiert das API-Datum', () {
    final tag = healthTagAusServer(
      {
        'datum': '2026-12-28T00:00:00.000Z',
        'schritte': 1234,
        'kcal_gesamt': '2400',
      },
      {'datum': '2026-12-28T00:00:00.000Z', 'dauer_s': 25200},
      DateTime.utc(2026, 12, 28, 12),
    );
    expect(tag.tagYmd.value, '2026-12-28');
    expect(tag.schritte.value, 1234);
    expect(tag.kcalGesamt.value, 2400);
    expect(tag.schlafDauerS.value, 25200);
  });

  test('Beim Import überschreiben leere Felder keine Bestandswerte', () async {
    final db = AppDb(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    addTearDown(db.close);
    final alt = DateTime.utc(2026, 12, 28, 8);
    final neu = DateTime.utc(2026, 12, 28, 9);
    await db
        .into(db.healthDays)
        .insert(
          HealthDaysCompanion.insert(
            tagYmd: '2026-12-28',
            schritte: const Value(1000),
            hfRuhe: const Value(52),
            aktualisiert: alt,
          ),
        );
    await db.gesundheitTagSpeichern(
      HealthDaysCompanion.insert(
        tagYmd: '2026-12-28T00:00:00.000Z',
        schritte: const Value(null),
        hfRuhe: const Value(51),
        aktualisiert: neu,
      ),
    );
    final tag = await (db.select(
      db.healthDays,
    )..where((t) => t.tagYmd.equals('2026-12-28'))).getSingle();
    expect(tag.schritte, 1000);
    expect(tag.hfRuhe, 51);
    expect(tag.aktualisiert.microsecondsSinceEpoch, neu.microsecondsSinceEpoch);
    expect(await db.select(db.healthDays).get(), hasLength(1));
  });

  test(
    'Ein älterer Import übernimmt Nicht-null-Werte ohne Datenverlust',
    () async {
      final db = AppDb(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);
      final neuerLokalerStand = DateTime.utc(2026, 12, 28, 12);
      final aeltererServerStand = DateTime.utc(2026, 12, 28, 9);
      await db
          .into(db.healthDays)
          .insert(
            HealthDaysCompanion.insert(
              tagYmd: '2026-12-28',
              schritte: const Value(1000),
              hfRuhe: const Value(52),
              aktualisiert: neuerLokalerStand,
            ),
          );
      await db.gesundheitTagSpeichern(
        HealthDaysCompanion.insert(
          tagYmd: '2026-12-28',
          schritte: const Value(null),
          hfRuhe: const Value(51),
          aktualisiert: aeltererServerStand,
        ),
      );
      final tag = await db.select(db.healthDays).getSingle();
      expect(tag.schritte, 1000);
      expect(tag.hfRuhe, 51);
      expect(
        tag.aktualisiert.microsecondsSinceEpoch,
        neuerLokalerStand.microsecondsSinceEpoch,
      );
    },
  );

  testWidgets('Serverreihe mit ISO-Daten wird vollständig lokal übernommen', (
    tester,
  ) async {
    final db = AppDb(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    final anfragen = <http.Request>[];
    final api = ApiClient(
      client: MockClient((request) async {
        anfragen.add(request);
        expect(request.method, 'GET');
        expect(request.url.path, '/api/garmin/reihe');
        return http.Response(
          jsonEncode({
            'tage': [
              {
                'datum': '2026-12-27T00:00:00.000Z',
                'schritte': 8000,
                'hf_ruhe': 52,
              },
              {
                'datum': '2026-12-28T00:00:00.000Z',
                'schritte': 9000,
                'hf_ruhe': 51,
              },
            ],
            'schlaf': [
              {
                'datum': '2026-12-27T00:00:00.000Z',
                'dauer_s': 23400,
                'score': 81,
              },
              {
                'datum': '2026-12-28T00:00:00.000Z',
                'dauer_s': 25200,
                'score': 84,
              },
              {
                'datum': '2026-12-26T00:00:00.000Z',
                'dauer_s': 22000,
                'score': 78,
              },
            ],
          }),
          200,
        );
      }),
    )..konfiguriere(url: 'https://vrtx.test', token: 'test-token');
    addTearDown(api.dispose);

    await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 12)), () async {
      late WidgetRef widgetRef;
      await pumpMitEinstellungen(
        tester,
        Consumer(
          builder: (context, ref, child) {
            widgetRef = ref;
            return const Scaffold(body: SizedBox.shrink());
          },
        ),
        einstellungen: const {
          'auth_mode': 'passwort',
          'onboarding_completed': true,
          'garmin_verbunden': true,
          'server_url': 'https://vrtx.test',
        },
        overrides: [
          dbProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(api),
        ],
      );

      final ergebnis = await tester.runAsync(
        () => garminReiheUebernehmen(widgetRef),
      );
      expect(ergebnis, isNotNull);
      expect(ergebnis!.tage, 3);
      expect(ergebnis.schlafTage, 3);
      expect(ergebnis.erstesDatum, '2026-12-26');
      expect(ergebnis.letztesDatum, '2026-12-28');

      final tage = await (db.select(
        db.healthDays,
      )..orderBy([(t) => OrderingTerm.asc(t.tagYmd)])).get();
      expect(tage.map((tag) => tag.tagYmd), [
        '2026-12-26',
        '2026-12-27',
        '2026-12-28',
      ]);
      expect(tage[0].schlafDauerS, 22000);
      expect(tage[0].schritte, isNull);
      expect(tage[1].schlafDauerS, 23400);
      expect(tage[2].schlafDauerS, 25200);
      final heute = await (db.select(
        db.healthDays,
      )..where((t) => t.tagYmd.equals('2026-12-28'))).getSingle();
      expect(heute.schritte, 9000);
      expect(anfragen, hasLength(1));
    });

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await db.close();
  });
}
