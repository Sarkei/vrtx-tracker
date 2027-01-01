import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/health_connect.dart';

HealthRohWert _wert(
  HealthWertArt art,
  double wert,
  DateTime von, [
  DateTime? bis,
]) => HealthRohWert(art: art, wert: wert, von: von, bis: bis ?? von);

void main() {
  group('healthTageAggregieren', () {
    test('summiert Schritte je Tag und bildet HF-Min/Max', () {
      final tage = healthTageAggregieren([
        _wert(HealthWertArt.schritte, 3000, DateTime(2026, 12, 30, 9)),
        _wert(HealthWertArt.schritte, 2500, DateTime(2026, 12, 30, 18)),
        _wert(HealthWertArt.schritte, 900, DateTime(2026, 12, 31, 8)),
        _wert(HealthWertArt.herzfrequenz, 55, DateTime(2026, 12, 30, 7)),
        _wert(HealthWertArt.herzfrequenz, 140, DateTime(2026, 12, 30, 12)),
        _wert(HealthWertArt.herzfrequenz, 80, DateTime(2026, 12, 30, 20)),
      ]);
      expect(tage, hasLength(2));
      expect(tage[0].tagYmd, '2026-12-30');
      expect(tage[0].schritte, 5500);
      expect(tage[0].hfMin, 55);
      expect(tage[0].hfMax, 140);
      expect(tage[1].schritte, 900);
      expect(tage[1].hfMin, isNull);
    });

    test('Ruhepuls wird gemittelt, Gewicht nimmt den letzten Wert', () {
      final tage = healthTageAggregieren([
        _wert(HealthWertArt.ruhepuls, 50, DateTime(2026, 12, 30, 6)),
        _wert(HealthWertArt.ruhepuls, 54, DateTime(2026, 12, 30, 22)),
        _wert(HealthWertArt.gewicht, 81.5, DateTime(2026, 12, 30, 7)),
        _wert(HealthWertArt.gewicht, 80.9, DateTime(2026, 12, 30, 21)),
      ]);
      expect(tage.single.hfRuhe, 52);
      expect(tage.single.gewichtKg, 80.9);
    });

    test('Schlaf zählt zum Aufwachtag, Dauer aus Phasen vor Sitzung', () {
      final beginn = DateTime(2026, 12, 29, 23, 0);
      final ende = DateTime(2026, 12, 30, 7, 0);
      final tage = healthTageAggregieren([
        _wert(HealthWertArt.schlafSitzung, 0, beginn, ende),
        _wert(
          HealthWertArt.schlafTief,
          0,
          DateTime(2026, 12, 29, 23, 30),
          DateTime(2026, 12, 30, 1, 0),
        ),
        _wert(
          HealthWertArt.schlafLeicht,
          0,
          DateTime(2026, 12, 30, 1, 0),
          DateTime(2026, 12, 30, 5, 0),
        ),
        _wert(
          HealthWertArt.schlafRem,
          0,
          DateTime(2026, 12, 30, 5, 0),
          DateTime(2026, 12, 30, 6, 30),
        ),
      ]);
      expect(tage.single.tagYmd, '2026-12-30');
      expect(tage.single.tiefS, 90 * 60);
      expect(tage.single.leichtS, 240 * 60);
      expect(tage.single.remS, 90 * 60);
      // Phasen (420 min) schlagen die Sitzungsdauer (480 min).
      expect(tage.single.schlafDauerS, 420 * 60);
    });

    test('ohne Phasen gilt die Sitzungsdauer', () {
      final tage = healthTageAggregieren([
        _wert(
          HealthWertArt.schlafSitzung,
          0,
          DateTime(2026, 12, 29, 22, 0),
          DateTime(2026, 12, 30, 6, 0),
        ),
      ]);
      expect(tage.single.schlafDauerS, 8 * 3600);
    });

    test('leere Eingabe ergibt keine Tage', () {
      expect(healthTageAggregieren(const []), isEmpty);
    });
  });

  group('healthFuellFelder (Garmin führend)', () {
    test('füllt nur NULL-Felder mit vorhandenen Health-Werten', () {
      final felder = healthFuellFelder(
        bestand: const {
          'schritte': 8000, // Garmin hat Schritte geliefert.
          'schlafDauerS': null,
          'hfRuhe': null,
          'hfMin': 48,
          'hfMax': null,
        },
        healthWerte: const {
          'schritte': 9999,
          'schlafDauerS': 27000,
          'hfRuhe': 52,
          'hfMin': 45,
          'hfMax': 150,
        },
      );
      expect(felder, ['schlafDauerS', 'hfRuhe', 'hfMax']);
    });

    test('vollständiger Garmin-Tag bleibt unangetastet', () {
      final felder = healthFuellFelder(
        bestand: const {
          'schritte': 1,
          'schlafDauerS': 1,
          'tiefS': 1,
          'leichtS': 1,
          'remS': 1,
          'wachS': 1,
          'hfRuhe': 1,
          'hfMin': 1,
          'hfMax': 1,
        },
        healthWerte: const {
          'schritte': 2,
          'schlafDauerS': 2,
          'tiefS': 2,
          'leichtS': 2,
          'remS': 2,
          'wachS': 2,
          'hfRuhe': 2,
          'hfMin': 2,
          'hfMax': 2,
        },
      );
      expect(felder, isEmpty);
    });

    test('fehlender Bestand (neuer Tag) übernimmt alle Health-Felder', () {
      final felder = healthFuellFelder(
        bestand: const {},
        healthWerte: const {'schritte': 100, 'hfMax': 120},
      );
      expect(felder, ['schritte', 'hfMax']);
    });
  });
}
