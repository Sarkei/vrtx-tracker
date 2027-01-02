import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/data/garmin.dart';

void main() {
  group('Garmin Sync-Ergebnis', () {
    test('fachlicher Teilausfall benennt Endpunkte und erhält Bestandswerte',
        () {
      final ergebnis = GarminSyncErgebnis.fromJson({
        'ok': false,
        'tage': 2,
        'uebersprungen': 1,
        'aktivitaeten': 3,
        'fehler': 1,
        'berichte': [
          {'endpunkt': 'Tageszusammenfassung', 'ok': true},
          {
            'endpunkt': 'Schlaf',
            'ok': false,
            'fehler': 'Timeout',
            'datum': '2026-12-27',
          },
        ],
      });

      expect(ergebnis.ok, isFalse);
      expect(ergebnis.fehlerhafteBerichte, hasLength(1));
      expect(ergebnis.fehlerhafteBerichte.single.nameMitDatum,
          'Schlaf (2026-12-27)');
      expect(ergebnis.kurzmeldung, contains('Schlaf'));
      expect(
          ergebnis.kurzmeldung, contains('Vorhandene Werte bleiben erhalten'));
      expect(ergebnis.kurzmeldung, isNot(contains('erfolgreich')));
    });

    test('vollständiger Erfolg und Überspringen werden eindeutig gemeldet', () {
      final einzeln = GarminSyncErgebnis.fromJson({
        'ok': true,
        'tage': 1,
        'uebersprungen': 1,
        'aktivitaeten': 1,
        'berichte': [],
      });
      expect(einzeln.kurzmeldung, contains('1 Tag'));
      expect(einzeln.kurzmeldung, contains('1 Aktivität'));
      expect(einzeln.kurzmeldung, contains('1 frischer Tag übersprungen'));

      final mehrere = GarminSyncErgebnis.fromJson({
        'ok': true,
        'tage': 2,
        'uebersprungen': 2,
        'aktivitaeten': 0,
        'berichte': [],
      });
      expect(mehrere.kurzmeldung, contains('2 frische Tage übersprungen'));
    });

    test('Serverbestand und bereits aktuelle Tage werden gemeldet', () {
      final ergebnis = GarminSyncErgebnis.fromJson({
        'ok': true,
        'tage': 1,
        'uebersprungen': 13,
        'aktivitaeten': 1,
        'bestand': 370,
        'bestandVon': '2025-12-29',
        'berichte': [],
      });

      expect(ergebnis.kurzmeldung, contains('neu geholt'));
      expect(ergebnis.kurzmeldung, contains('bereits aktuell'));
      expect(ergebnis.kurzmeldung, contains('370'));
      expect(ergebnis.bestandVon, '2025-12-29');
      expect(ergebnis.kurzmeldung, contains('Ältester Tag: 29.12.2025.'));
    });

    test('Serverbestand ohne übersprungene Tage wird gemeldet', () {
      final ergebnis = GarminSyncErgebnis.fromJson({
        'ok': true,
        'tage': 3,
        'uebersprungen': 0,
        'aktivitaeten': 2,
        'bestand': 3,
        'berichte': [],
      });

      expect(
          ergebnis.kurzmeldung, contains('Auf dem Server liegen 3 Tage vor'));
      expect(ergebnis.kurzmeldung, isNot(contains('bereits aktuell')));
    });
  });

  test('Status parsed Berichtsfehler ohne technische Exception', () {
    final status = GarminStatus.fromJson({
      'verbunden': true,
      'datenBis': '2026-12-27',
      'letzterSync': '2026-12-27T10:15:00Z',
      'letzterErfolg': null,
      'syncFehler': 'Ein Endpunkt fehlgeschlagen.',
      'bericht': [
        {'endpunkt': 'Schlaf', 'ok': false, 'fehler': 'Timeout'},
      ],
    });

    expect(status.verbunden, isTrue);
    expect(status.letzterErfolg, isNull);
    expect(status.fehlerhafteBerichte.single.endpunkt, 'Schlaf');
  });

  test('Aktivitäten liefern formatierte Details statt eines JSON-Rohdumps', () {
    final aktivitaeten = garminAktivitaetenAusJson({
      'aktivitaeten': [
        {
          'garmin_id': '987',
          'name': 'Morning Run',
          'typ': 'running',
          'start_ts': '2026-12-27T06:30:00Z',
          'dauer_s': '3600',
          'distanz_m': 10000,
          'kcal': 650,
          'hf_avg': null,
          'hf_max': null,
          'details': jsonEncode({
            'summaryDTO': {
              'averageSpeed': 2.8,
              'elevationGain': 120,
              'movingDuration': 3661,
            },
            'heartRate': [
              {'heartRate': 120},
              {'heartRate': 160},
            ],
            'internalDebug': 'nicht anzeigen',
          }),
        },
        {'name': 'Ohne ID wird verworfen'},
      ],
    });

    expect(aktivitaeten, hasLength(1));
    final aktivitaet = aktivitaeten.single;
    expect(aktivitaet.typLabel, 'Laufen');
    expect(aktivitaet.dauerS, 3600);
    final details = aktivitaet.detailWerte;
    expect(
        details.any((wert) =>
            wert.label == 'Ø Geschwindigkeit' && wert.wert == '10.1 km/h'),
        isTrue);
    expect(
        details.any((wert) => wert.label == 'Anstieg' && wert.wert == '120 m'),
        isTrue);
    expect(
        details.any((wert) =>
            wert.label == 'Bewegungszeit' && wert.wert == '1 h 01 min'),
        isTrue);
    expect(
        details.any((wert) =>
            wert.label == 'Ø HF aus Details' && wert.wert == '140 bpm'),
        isTrue);
    expect(
        details.any((wert) =>
            wert.label == 'Max. HF aus Details' && wert.wert == '160 bpm'),
        isTrue);
    expect(
        details.any((wert) =>
            wert.label.contains('internalDebug') ||
            wert.wert.contains('internalDebug')),
        isFalse);
  });

  test(
      'ungültige Detaildaten werden toleriert und nicht als Rohtext ausgegeben',
      () {
    final aktivitaet = GarminAktivitaet.fromJson({
      'garmin_id': '1',
      'details': '{kaputt',
    });
    expect(aktivitaet.details, isEmpty);
    expect(aktivitaet.detailWerte, isEmpty);
    expect(garminDauer(65), '1 min 05 s');
  });
}
