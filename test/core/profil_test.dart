import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/profil.dart';

void main() {
  group('Profilvalidierung', () {
    test('Name wird getrimmt und auf 80 Zeichen begrenzt', () {
      expect(nameFehler('   '), isNotNull);
      expect(nameFehler('Tim'), isNull);
      expect(nameFehler('x' * 81), isNotNull);
      expect(nameFehler('x' * 80), isNull);
    });

    test('Körpergrenzen akzeptieren legitime Randwerte', () {
      expect(
        koerperFehler(gewichtKg: 30, groesseCm: 100, alter: 10),
        isNull,
      );
      expect(
        koerperFehler(gewichtKg: 300, groesseCm: 250, alter: 100),
        isNull,
      );
      expect(koerperFehler(gewichtKg: 0, groesseCm: 180, alter: 22), isNotNull);
      expect(koerperFehler(gewichtKg: 80, groesseCm: 99, alter: 22), isNotNull);
      expect(
          koerperFehler(gewichtKg: 80, groesseCm: 180, alter: null), isNotNull);
    });
  });

  group('Kalorienlogik', () {
    test('Aktivitätsfaktor berücksichtigt Level und Trainingstage', () {
      expect(aktivitaetsfaktor('mittel', 3), 1.5);
      expect(aktivitaetsfaktor('mittel', 5), closeTo(1.56, 0.0001));
      expect(aktivitaetsfaktor('neu', 0), greaterThanOrEqualTo(1.2));
      expect(aktivitaetsfaktor('erfahren', 7), lessThanOrEqualTo(1.9));
    });

    test('Ziele verändern den Vorschlag in die erwartete Richtung', () {
      const basis = ProfilDaten(
        gewichtKg: 80,
        groesseCm: 180,
        alter: 30,
        geschlecht: 'mann',
        trainingLevel: 'mittel',
        trainingDays: 3,
      );
      final abnehmen = kalorienZielVorschlag(basis.copyWith(ziel: 'abnehmen'));
      final allgemein =
          kalorienZielVorschlag(basis.copyWith(ziel: 'allgemein'));
      final muskeln = kalorienZielVorschlag(basis.copyWith(ziel: 'muskeln'));
      expect(abnehmen, lessThan(allgemein));
      expect(muskeln, greaterThan(allgemein));
      expect(allgemein % 10, 0);
    });

    test('Divers verwendet den Mittelwert und das Ergebnis bleibt begrenzt',
        () {
      const divers = ProfilDaten(
        gewichtKg: 80,
        groesseCm: 180,
        alter: 30,
        geschlecht: 'divers',
      );
      const mann = ProfilDaten(
        gewichtKg: 80,
        groesseCm: 180,
        alter: 30,
        geschlecht: 'mann',
      );
      const frau = ProfilDaten(
        gewichtKg: 80,
        groesseCm: 180,
        alter: 30,
        geschlecht: 'frau',
      );
      final mittel =
          (kalorienZielVorschlag(mann) + kalorienZielVorschlag(frau)) / 2;
      expect(kalorienZielVorschlag(divers), closeTo(mittel, 10));
      expect(
        kalorienZielVorschlag(divers.copyWith(gewichtKg: 300, trainingDays: 7)),
        inInclusiveRange(1200, 6000),
      );
    });
  });

  test('Ziel-Schlüssel migrieren Altwerte und validieren unbekannte Werte', () {
    expect(zielSchluessel('muskelaufbau'), 'muskeln');
    expect(zielSchluessel('muskeln'), 'muskeln');
    expect(zielSchluessel('unbekannt'), 'allgemein');
    expect(zielSchluessel(null, 'ausdauer'), 'ausdauer');
    expect(zielSchluessel('unbekannt', 'ebenfalls-unbekannt'), 'allgemein');
    expect(ProfilDaten.fromJson({'ziel': 'muskelaufbau'}).ziel, 'muskeln');
    expect(
      kalorienZielVorschlag(const ProfilDaten(ziel: 'muskelaufbau')),
      kalorienZielVorschlag(const ProfilDaten(ziel: 'muskeln')),
    );
  });

  test('Profil-JSON fällt bei fehlenden Werten auf den Bestand zurück', () {
    const bestand = ProfilDaten(displayName: 'Bestand', trainingDays: 4);
    final profil = ProfilDaten.fromJson({
      'displayName': null,
      'trainingDays': 0,
      'ziel': 'ungueltig',
      'kalorienZiel': 10,
    }, bestand);
    expect(profil.displayName, 'Bestand');
    expect(profil.trainingDays, 0);
    expect(profil.ziel, 'allgemein');
    expect(profil.kalorienZiel, 1200);
  });

  group('Garmin-Profilvorschlag', () {
    test('Übernimmt nur validierte partielle Werte und bleibt serialisierbar', () {
      final vorschlag = GarminProfilVorschlag.fromJson({
        'displayName': '  Tim  ',
        'gewichtKg': 82.5,
        'gewichtDatum': '2026-12-26',
      });
      expect(vorschlag.displayName, 'Tim');
      expect(vorschlag.gewichtKg, 82.5);
      expect(vorschlag.gewichtDatum, '2026-12-26');
      expect(vorschlag.hatAngaben, isTrue);
      final kopie = GarminProfilVorschlag.fromJson(vorschlag.toJson());
      expect(kopie.displayName, 'Tim');
      expect(kopie.gewichtKg, 82.5);
      expect(kopie.gewichtDatum, '2026-12-26');
    });

    test('Verwirft unplausible Werte und ein Datum ohne Messwert', () {
      final ungueltig = GarminProfilVorschlag.fromJson({
        'displayName': 'x' * 81,
        'gewichtKg': 500,
        'gewichtDatum': 'gestern',
      });
      expect(ungueltig.displayName, isNull);
      expect(ungueltig.gewichtKg, isNull);
      expect(ungueltig.gewichtDatum, isNull);
      expect(ungueltig.hatAngaben, isFalse);
      final nurDatum = GarminProfilVorschlag.fromJson({
        'gewichtDatum': '2026-12-26',
      });
      expect(nurDatum.hatAngaben, isFalse);
    });
  });
}
