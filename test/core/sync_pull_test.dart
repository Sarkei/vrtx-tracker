import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/sync_pull.dart';

void main() {
  final alt = DateTime.utc(2026, 12, 30, 12);
  final neu = DateTime.utc(2026, 12, 31, 12);
  final nochNeuer = DateTime.utc(2027, 1, 1, 12);

  group('Sync-Pull-Konfliktregel (F7-Spiegel)', () {
    test('neuerer Serverstand gewinnt gegen den Bestand', () {
      expect(
        entscheideSyncKonflikt(eingehend: neu, bestandUpdated: alt),
        SyncKonfliktErgebnis.speichern,
      );
    });

    test('älterer oder gleich alter Serverstand verliert', () {
      expect(
        entscheideSyncKonflikt(eingehend: alt, bestandUpdated: neu),
        SyncKonfliktErgebnis.bestandNeuer,
      );
      expect(
        entscheideSyncKonflikt(eingehend: neu, bestandUpdated: neu),
        SyncKonfliktErgebnis.bestandNeuer,
      );
    });

    test('neuer Datensatz ohne Bestand wird gespeichert', () {
      expect(
        entscheideSyncKonflikt(eingehend: neu),
        SyncKonfliktErgebnis.speichern,
      );
    });

    test('Tombstone gewinnt gegen gleich alten und älteren Stand', () {
      expect(
        entscheideSyncKonflikt(
          eingehend: neu,
          bestandUpdated: alt,
          tombstone: neu,
        ),
        SyncKonfliktErgebnis.tombstone,
      );
      expect(
        entscheideSyncKonflikt(
          eingehend: alt,
          bestandUpdated: alt,
          tombstone: neu,
        ),
        SyncKonfliktErgebnis.tombstone,
      );
    });

    test('echt neuerer Stand belebt einen Tombstone wieder', () {
      expect(
        entscheideSyncKonflikt(
          eingehend: nochNeuer,
          bestandUpdated: alt,
          tombstone: neu,
        ),
        SyncKonfliktErgebnis.speichern,
      );
    });

    test('ohne updated_at verliert der Stand gegen jeden Tombstone', () {
      expect(
        entscheideSyncKonflikt(bestandUpdated: alt, tombstone: neu),
        SyncKonfliktErgebnis.tombstone,
      );
      // Ohne Tombstone bleibt das bisherige Verhalten: speichern.
      expect(
        entscheideSyncKonflikt(bestandUpdated: alt),
        SyncKonfliktErgebnis.speichern,
      );
    });

    test('gelöschter Bestand wird nur von echt Neuerem belebt', () {
      expect(
        entscheideSyncKonflikt(
          eingehend: neu,
          bestandUpdated: alt,
          bestandDeleted: neu,
        ),
        SyncKonfliktErgebnis.tombstone,
      );
      expect(
        entscheideSyncKonflikt(
          eingehend: nochNeuer,
          bestandUpdated: alt,
          bestandDeleted: neu,
        ),
        SyncKonfliktErgebnis.speichern,
      );
    });
  });

  group('pullTombstoneGewinnt', () {
    test('Tombstone ab dem lokalen Stand gewinnt', () {
      expect(
        pullTombstoneGewinnt(tombstone: neu, bestandUpdated: neu),
        isTrue,
      );
      expect(
        pullTombstoneGewinnt(tombstone: nochNeuer, bestandUpdated: neu),
        isTrue,
      );
      expect(pullTombstoneGewinnt(tombstone: neu), isTrue);
    });

    test('älterer Tombstone verliert gegen neueren Bestand', () {
      expect(
        pullTombstoneGewinnt(tombstone: alt, bestandUpdated: neu),
        isFalse,
      );
    });

    test('bereits später gelöschter Bestand bleibt unverändert', () {
      expect(
        pullTombstoneGewinnt(
          tombstone: neu,
          bestandUpdated: alt,
          bestandDeleted: nochNeuer,
        ),
        isFalse,
      );
    });
  });

  group('pullZeit', () {
    test('parst ISO-Text, DateTime und Millisekunden', () {
      expect(pullZeit('2026-12-31T12:00:00.000Z'), neu);
      expect(pullZeit(neu), neu);
      expect(
        pullZeit(neu.millisecondsSinceEpoch),
        DateTime.fromMillisecondsSinceEpoch(
          neu.millisecondsSinceEpoch,
          isUtc: true,
        ),
      );
    });

    test('nicht parsebare Werte ergeben null', () {
      expect(pullZeit(null), isNull);
      expect(pullZeit(''), isNull);
      expect(pullZeit('kein-datum'), isNull);
      expect(pullZeit(true), isNull);
    });
  });
}
