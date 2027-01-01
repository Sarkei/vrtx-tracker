import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/backup.dart';
import 'package:vrtx_tracker/core/sync_pull.dart';

void main() {
  group('Lokales Backup: Erstellen und Parsen (Roundtrip)', () {
    final daten = <String, dynamic>{
      'lebensmittel': [
        {
          'id': 7,
          'name': 'Haferflocken',
          'marke': null,
          'barcode': '12345678',
          'kcal100': 372.0,
          'eiweiss100': 13.0,
          'kohlen100': 58.0,
          'fett100': 7.0,
          'ballaststoffe100': null,
          'zucker100': null,
          'salz100': null,
          'portion_g': 40.0,
          'portion_label': 'Portion',
          'quelle': 'manuell',
          'updated_at': '2026-12-30T10:00:00.000Z',
          'deleted_at': null,
        },
      ],
      'sessions': [
        {
          'client_id': 's-1',
          'name': 'Push',
          'plan_tag': null,
          'start_ts': '2026-12-30T09:00:00.000Z',
          'end_ts': '2026-12-30T10:00:00.000Z',
          'notizen': null,
          'feedback_json': null,
          'struktur_json': null,
          'updated_at': '2026-12-30T10:00:00.000Z',
          'deleted_at': null,
          'saetze': [
            {
              'client_id': 'satz-1',
              'uebung': 'Bankdrücken',
              'satz_nr': 1,
              'wiederholungen': 8,
              'gewicht_kg': 60.0,
              'erledigt': true,
            },
            {
              'client_id': 'satz-2',
              'uebung': 'Bankdrücken',
              'satz_nr': 2,
              'wiederholungen': 7,
              'gewicht_kg': 60.0,
              'erledigt': true,
            },
          ],
        },
      ],
      'cardio': <Map<String, dynamic>>[],
      'tombstones': [
        {
          'entity_type': 'cardio',
          'entity_id': 'c-alt',
          'deleted_at': '2026-12-29T10:00:00.000Z',
        },
      ],
    };

    test('Format-Kopf und Datenmenge bleiben erhalten', () {
      final json = backupJsonErstellen(
        daten: daten,
        exportiertAm: DateTime.utc(2027, 1, 1, 12),
      );
      final inhalt = backupParsen(json);
      expect(inhalt.format, backupFormat);
      expect(inhalt.version, backupVersion);
      expect(inhalt.exportiertAm, DateTime.utc(2027, 1, 1, 12));

      final lebensmittel = inhalt.daten['lebensmittel'] as List;
      expect(lebensmittel.single['name'], 'Haferflocken');
      expect(lebensmittel.single['portion_g'], 40.0);

      final sessions = inhalt.daten['sessions'] as List;
      final session = sessions.single as Map<String, dynamic>;
      expect(session['client_id'], 's-1');
      final saetze = session['saetze'] as List;
      expect(saetze, hasLength(2));
      expect(saetze.first['uebung'], 'Bankdrücken');

      // Gruppen zählen ohne Kindzeilen: 1 Lebensmittel + 1 Session
      // + 0 Cardio + 1 Tombstone.
      expect(backupDatensatzAnzahl(inhalt.daten), 3);
    });

    test('Server-Konto-Export wird als Importquelle akzeptiert', () {
      final inhalt = backupParsen(
        jsonEncode({
          'format': 'vrtx-konto-export',
          'version': 1,
          'exportiertAm': '2026-12-31T10:00:00.000Z',
          'daten': {'sessions': <Object>[]},
        }),
      );
      expect(inhalt.format, kontoExportFormat);
      expect(inhalt.daten['sessions'], isEmpty);
    });
  });

  group('Lokales Backup: Validierung lehnt Fremdes und Kaputtes ab', () {
    test('leerer Inhalt', () {
      expect(() => backupParsen('   '), throwsA(isA<BackupFormatException>()));
    });

    test('kein JSON', () {
      expect(
        () => backupParsen('das ist kein json'),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('JSON, aber kein Objekt', () {
      expect(
        () => backupParsen('[1, 2, 3]'),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('fremde Format-Kennung', () {
      expect(
        () => backupParsen(
          '{"format": "anderes-backup", "version": 1, "daten": {}}',
        ),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('nicht unterstützte Version', () {
      expect(
        () => backupParsen(
          '{"format": "vrtx-backup", "version": 99, "daten": {}}',
        ),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('fehlende Datenmenge', () {
      expect(
        () => backupParsen('{"format": "vrtx-backup", "version": 1}'),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('Gruppe ist keine Liste', () {
      expect(
        () => backupParsen(
          '{"format": "vrtx-backup", "version": 1, '
          '"daten": {"sessions": {"client_id": "x"}}}',
        ),
        throwsA(isA<BackupFormatException>()),
      );
    });
  });

  group('Konfliktregel beim Backup-Import', () {
    // Der Import spielt über pullDatenEinspielen ein; dort entscheidet
    // pro Zeile entscheideSyncKonflikt mit dem updated_at der Zeile.
    // Diese Tests bilden genau diese Entscheidung für Backup-Zeilen ab.
    final lokalNeu = DateTime.utc(2026, 12, 31, 12);

    test('älteres Backup überschreibt neuere lokale Zeile nicht', () {
      final backupZeile = {
        'client_id': 's-1',
        'updated_at': '2026-12-30T12:00:00.000Z',
      };
      expect(
        entscheideSyncKonflikt(
          eingehend: pullZeit(backupZeile['updated_at']),
          bestandUpdated: lokalNeu,
        ),
        SyncKonfliktErgebnis.bestandNeuer,
      );
    });

    test('gleich alter Backup-Stand überschreibt ebenfalls nicht', () {
      expect(
        entscheideSyncKonflikt(
          eingehend: pullZeit('2026-12-31T12:00:00.000Z'),
          bestandUpdated: lokalNeu,
        ),
        SyncKonfliktErgebnis.bestandNeuer,
      );
    });

    test('neueres Backup gewinnt gegen älteren lokalen Stand', () {
      expect(
        entscheideSyncKonflikt(
          eingehend: pullZeit('2027-01-01T12:00:00.000Z'),
          bestandUpdated: lokalNeu,
        ),
        SyncKonfliktErgebnis.speichern,
      );
    });

    test('Tombstone im Backup löscht eine ältere lokale Zeile', () {
      expect(
        entscheideSyncKonflikt(
          eingehend: pullZeit('2026-12-30T12:00:00.000Z'),
          bestandUpdated: DateTime.utc(2026, 12, 29, 12),
          tombstone: pullZeit('2026-12-31T12:00:00.000Z'),
        ),
        SyncKonfliktErgebnis.tombstone,
      );
    });

    test('lokale Löschung wird von älterem Backup nicht rückgängig gemacht', () {
      expect(
        entscheideSyncKonflikt(
          eingehend: pullZeit('2026-12-30T12:00:00.000Z'),
          bestandUpdated: DateTime.utc(2026, 12, 29, 12),
          bestandDeleted: pullZeit('2026-12-31T12:00:00.000Z'),
        ),
        SyncKonfliktErgebnis.tombstone,
      );
    });
  });

  group('GPX-Export', () {
    test('wohlgeformter Track mit korrekten Koordinaten', () {
      final gpx = gpxAusPunkten(
        name: 'Morgenrunde',
        punkte: const [
          GpxPunkt(47.1234567, 11.6543212),
          GpxPunkt(47.2, 11.7),
        ],
      );
      expect(gpx, startsWith('<?xml version="1.0" encoding="UTF-8"?>'));
      expect(gpx, contains('<gpx version="1.1"'));
      expect(gpx, contains('<name>Morgenrunde</name>'));
      expect(gpx, contains('<trkpt lat="47.123457" lon="11.654321"/>'));
      expect(gpx, contains('<trkpt lat="47.200000" lon="11.700000"/>'));
      expect(gpx, endsWith('</gpx>'));
      // Ohne Höhen-/Zeitangaben keine ele/time-Elemente.
      expect(gpx, isNot(contains('<ele>')));
      expect(gpx, isNot(contains('<time>')));
    });

    test('Höhe und Zeit werden mitgenommen, wenn vorhanden', () {
      final gpx = gpxAusPunkten(
        name: 'Bergtour',
        punkte: [
          GpxPunkt(
            47.1,
            11.2,
            hoeheM: 512.34,
            zeit: DateTime.utc(2027, 1, 1, 8, 30),
          ),
        ],
      );
      expect(gpx, contains('<ele>512.3</ele>'));
      expect(gpx, contains('<time>2027-01-01T08:30:00.000Z</time>'));
    });

    test('Sonderzeichen im Namen werden XML-escapet', () {
      final gpx = gpxAusPunkten(
        name: 'Runde & <See> "West"',
        punkte: const [GpxPunkt(47.1, 11.2)],
      );
      expect(
        gpx,
        contains('<name>Runde &amp; &lt;See&gt; &quot;West&quot;</name>'),
      );
      expect(xmlEscapen("a & b <c> 'd'"), 'a &amp; b &lt;c&gt; &apos;d&apos;');
    });

    test('ohne Punkte kein GPX', () {
      expect(
        () => gpxAusPunkten(name: 'Leer', punkte: const []),
        throwsArgumentError,
      );
    });
  });

  group('Punkte aus Track und Shape lesen', () {
    test('Track-JSON des Tracking-Screens ([lat, lng, hoehe])', () {
      final punkte = punkteAusTrack('[[47.1, 11.2, 0], [47.2, 11.3, 512.5]]');
      expect(punkte, hasLength(2));
      expect(punkte.first.lat, 47.1);
      expect(punkte.first.lng, 11.2);
      // Höhe 0 ist der Platzhalter des Screens und gilt als unbekannt.
      expect(punkte.first.hoeheM, isNull);
      expect(punkte.last.hoeheM, 512.5);
    });

    test('Track als Objektliste ({lat, lon})', () {
      final punkte = punkteAusTrack([
        {'lat': 47.1, 'lon': 11.2},
      ]);
      expect(punkte.single.lat, 47.1);
      expect(punkte.single.lng, 11.2);
    });

    test('unbrauchbarer Track ergibt keine Punkte', () {
      expect(punkteAusTrack('kaputt'), isEmpty);
      expect(punkteAusTrack(null), isEmpty);
      expect(punkteAusTrack('[["x", "y"]]'), isEmpty);
    });

    test('Shape-Objekt mit Punktliste, auch als JSON-Text', () {
      final form = {
        'shape': [
          {'lat': 47.1, 'lon': 11.2},
          {'lat': 47.2, 'lon': 11.3},
        ],
        'encodedShape': '',
      };
      expect(punkteAusShape(form), hasLength(2));
      expect(punkteAusShape(jsonEncode(form)), hasLength(2));
      expect(punkteAusShape(form).first.lat, 47.1);
    });

    test('Shape ohne verwertbare Punkte ergibt eine leere Liste', () {
      expect(punkteAusShape(null), isEmpty);
      expect(punkteAusShape(''), isEmpty);
      expect(punkteAusShape({'shape': <Object>[], 'encodedShape': ''}), isEmpty);
    });

    test('GPX aus Shape-Punkten (Durchstich)', () {
      final punkte = punkteAusShape({
        'shape': [
          {'lat': 47.1, 'lon': 11.2},
          {'lat': 47.2, 'lon': 11.3},
        ],
      });
      final gpx = gpxAusPunkten(name: 'Route', punkte: punkte);
      expect(gpx, contains('<trkpt lat="47.100000" lon="11.200000"/>'));
      expect(gpx, contains('<trkpt lat="47.200000" lon="11.300000"/>'));
    });
  });
}
