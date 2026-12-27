import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/data/db.dart';

void main() {
  test(
      'Partielle Körperupdates überschreiben keine anderen Felder und akzeptieren null Wasser',
      () async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db.koerperSpeichern(KoerperLogsCompanion.insert(
      tagYmd: '2026-12-25',
      gewichtKg: const Value(80),
      wasserMl: const Value(1000),
      updatedAt: DateTime.utc(2026, 12, 25),
    ));

    await db.koerperSpeichern(KoerperLogsCompanion(
      tagYmd: const Value('2026-12-25'),
      gewichtKg: const Value.absent(),
      wasserMl: const Value(0),
      updatedAt: Value(DateTime.utc(2026, 12, 25, 1)),
    ));

    final eintrag = await db.select(db.koerperLogs).getSingle();
    expect(eintrag.gewichtKg, 80);
    expect(eintrag.wasserMl, 0);
  });

  test(
      'Lokale Lebensmittel sind suchbar und werden beim erneuten Speichern aktualisiert',
      () async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);

    await db.lebensmittelSpeichern(
      name: 'Haferflocken',
      barcode: '1234567',
      kcal100: 370,
      eiweiss100: 13,
      kohlen100: 60,
      fett100: 7,
      portionG: 40,
    );
    await db.lebensmittelSpeichern(name: 'Apfel', kcal100: 52);
    await db.lebensmittelSpeichern(
      name: 'Haferflocken',
      barcode: '1234567',
      kcal100: 372,
      portionG: 50,
    );

    final treffer = await db.lebensmittelSuchen('hafer');
    expect(treffer, hasLength(1));
    expect(treffer.single.kcal100, 372);
    expect(treffer.single.portionG, 50);
    expect(
        (await db.lebensmittelSuchen('1234567')).single.name, 'Haferflocken');
    expect(await db.lebensmittelSuchen(''), hasLength(2));
    expect(await db.select(db.foods).get(), hasLength(2));
  });

  test('Datenbankdateinamen verhindern Pfad-Ausbruch', () {
    expect(
        () => AppDb.offen(dateiName: '../fremd.sqlite'), throwsArgumentError);
    expect(() => AppDb.offen(dateiName: 'vrtx_user_7.sqlite'), returnsNormally);
  });
}
