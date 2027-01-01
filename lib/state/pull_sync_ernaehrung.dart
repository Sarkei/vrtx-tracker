/// Ernaehrungs-nahe Pull-Gruppen: Lebensmittel, Tagebuch, Mahlzeitenvorlagen, Tagesvorlagen, Supplements samt Logs.
///
/// Teil der Pull-Sync-Bibliothek (F9-Schnitt) - die privaten
/// Helfer und der Pull-Kontext stehen in `pull_sync.dart`.
part of 'pull_sync.dart';

/* ---------------------------------------------------------- Lebensmittel */

/// Eigene Lebensmittel haben serverseitig keine client_id; der Abgleich
/// läuft über Barcode, ersatzweise über den Namen. Die Server-ID wird für
/// die food_id-Zuordnung von Tagebuch- und Vorlagen-Zeilen gemerkt.
Future<void> _pullLebensmittel(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  var bestand = await db.select(db.foods).get();
  for (final z in zeilen) {
    final name = _t(z['name']);
    final kcal = _d(z['kcal100']);
    if (name == null || kcal == null) {
      k.uebersprungen++;
      continue;
    }
    final barcode = _t(z['barcode']);
    Food? treffer;
    if (barcode != null && barcode.isNotEmpty) {
      for (final f in bestand) {
        if (f.barcode == barcode) {
          treffer = f;
          break;
        }
      }
    }
    if (treffer == null) {
      for (final f in bestand) {
        if (f.name == name && (barcode == null || f.barcode == null)) {
          treffer = f;
          break;
        }
      }
    }
    final serverId = _i(z['id']);
    if (serverId != null && treffer != null) {
      k.lebensmittelIds[serverId] = treffer.id;
    }
    final eingehend = pullZeit(z['updated_at']) ?? pullZeit(z['created_at']);
    final entscheidung = entscheideSyncKonflikt(
      eingehend: eingehend,
      bestandUpdated: treffer?.updatedAt,
      bestandDeleted: treffer?.deletedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    final eintrag = FoodsCompanion.insert(
      name: name,
      marke: Value(_t(z['marke'])),
      barcode: Value(barcode),
      kcal100: kcal,
      eiweiss100: Value(_d(z['eiweiss100'])),
      kohlen100: Value(_d(z['kohlen100'])),
      fett100: Value(_d(z['fett100'])),
      ballaststoffe100: Value(_d(z['ballaststoffe100'])),
      zucker100: Value(_d(z['zucker100'])),
      salz100: Value(_d(z['salz100'])),
      portionG: Value(_d(z['portion_g'])),
      portionLabel: Value(_t(z['portion_label'])),
      quelle: Value(_t(z['quelle']) ?? 'manuell'),
      updatedAt: eingehend ?? clock.now(),
      deletedAt: Value(pullZeit(z['deleted_at'])),
    );
    int id;
    if (treffer == null) {
      id = await db.into(db.foods).insert(eintrag);
    } else {
      await (db.update(
        db.foods,
      )..where((t) => t.id.equals(treffer!.id))).write(eintrag);
      id = treffer.id;
    }
    if (serverId != null) k.lebensmittelIds[serverId] = id;
    final frisch = await (db.select(
      db.foods,
    )..where((t) => t.id.equals(id))).getSingle();
    bestand = [...bestand.where((f) => f.id != id), frisch];
    k.uebernommen++;
  }
}

/* -------------------------------------------------------------- Tagebuch */

Future<void> _pullTagebuch(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final clientId = _t(z['client_id']);
    final tag = datumKurz(z['datum']);
    final mahlzeit = _t(z['mahlzeit']);
    final name = _t(z['name']);
    if (clientId == null || tag == null || mahlzeit == null || name == null) {
      k.uebersprungen++;
      continue;
    }
    final bestand = await (db.select(
      db.diaryEntries,
    )..where((t) => t.clientId.equals(clientId))).getSingleOrNull();
    final entscheidung = _entscheidung(
      k,
      entityTyp: 'diary',
      clientId: clientId,
      zeile: z,
      bestandUpdated: bestand?.updatedAt,
      bestandDeleted: bestand?.deletedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    final serverFoodId = _i(z['food_id']);
    final eintrag = DiaryEntriesCompanion.insert(
      clientId: clientId,
      // food_id ist die Server-ID des Lebensmittels; ohne bekannte
      // Zuordnung aus diesem Pull bleibt der Verweis leer (Name und
      // Nährwerte stehen an der Tagebuchzeile selbst).
      foodId: Value(
        serverFoodId == null ? null : k.lebensmittelIds[serverFoodId],
      ),
      tagYmd: tag,
      mahlzeit: mahlzeit,
      name: name,
      gramm: Value(_d(z['gramm'])),
      portionAmount: Value(_d(z['portion_amount'])),
      portionUnit: Value(_t(z['portion_unit'])),
      kcal: _d(z['kcal']) ?? 0,
      eiweiss: Value(_d(z['eiweiss'])),
      kohlenhydrate: Value(_d(z['kohlenhydrate'])),
      fett: Value(_d(z['fett'])),
      ballaststoffe: Value(_d(z['ballaststoffe'])),
      zucker: Value(_d(z['zucker'])),
      salz: Value(_d(z['salz'])),
      rezeptClientId: Value(_t(z['rezept_client_id'])),
      quelle: Value(_t(z['quelle']) ?? 'manuell'),
      kiKonfidenz: Value(_d(z['ki_konfidenz'])),
      kiHinweis: Value(_t(z['ki_hinweis'])),
      updatedAt: Value(pullZeit(z['updated_at']) ?? pullZeit(z['created_at'])),
      deletedAt: Value(pullZeit(z['deleted_at'])),
      synced: const Value(true),
    );
    if (bestand == null) {
      await db.into(db.diaryEntries).insert(eintrag);
    } else {
      await (db.update(
        db.diaryEntries,
      )..where((t) => t.id.equals(bestand.id))).write(eintrag);
    }
    k.uebernommen++;
  }
}

/* ----------------------------------------------------- Mahlzeitenvorlagen */

Future<void> _pullMahlzeitenvorlagen(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final clientId = _t(z['client_id']);
    final name = _t(z['name']);
    final mahlzeit = _t(z['mahlzeit']);
    if (clientId == null || name == null || mahlzeit == null) {
      k.uebersprungen++;
      continue;
    }
    final bestand = await (db.select(
      db.mealTemplates,
    )..where((t) => t.clientId.equals(clientId))).getSingleOrNull();
    final entscheidung = _entscheidung(
      k,
      entityTyp: 'meal_template',
      clientId: clientId,
      zeile: z,
      bestandUpdated: bestand?.updatedAt,
      bestandDeleted: bestand?.deletedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    final eintrag = MealTemplatesCompanion.insert(
      clientId: clientId,
      name: name,
      mahlzeit: mahlzeit,
      portionen: Value(_d(z['portionen']) ?? 1.0),
      anleitung: Value(_t(z['anleitung'])),
      quelle: Value(_t(z['quelle']) ?? 'manuell'),
      kiKonfidenz: Value(_d(z['ki_konfidenz'])),
      kiHinweis: Value(_t(z['ki_hinweis'])),
      createdAt: _wert(pullZeit(z['created_at'])),
      updatedAt: Value(
        pullZeit(z['updated_at']) ?? pullZeit(z['created_at']) ?? clock.now(),
      ),
      deletedAt: Value(pullZeit(z['deleted_at'])),
      synced: const Value(true),
    );
    int id;
    if (bestand == null) {
      id = await db.into(db.mealTemplates).insert(eintrag);
    } else {
      await (db.update(
        db.mealTemplates,
      )..where((t) => t.id.equals(bestand.id))).write(eintrag);
      id = bestand.id;
    }
    await (db.delete(
      db.mealTemplateItems,
    )..where((t) => t.templateId.equals(id))).go();
    for (final i in _liste(z['items'])) {
      final iName = _t(i['name']);
      if (iName == null) continue;
      final serverFoodId = _i(i['food_id']);
      await db
          .into(db.mealTemplateItems)
          .insert(
            MealTemplateItemsCompanion.insert(
              templateId: id,
              foodId: Value(
                serverFoodId == null ? null : k.lebensmittelIds[serverFoodId],
              ),
              name: iName,
              gramm: Value(_d(i['gramm'])),
              portionAmount: Value(_d(i['portion_amount'])),
              portionUnit: Value(_t(i['portion_unit'])),
              kcal: _d(i['kcal']) ?? 0,
              eiweiss: Value(_d(i['eiweiss'])),
              kohlenhydrate: Value(_d(i['kohlenhydrate'])),
              fett: Value(_d(i['fett'])),
              ballaststoffe: Value(_d(i['ballaststoffe'])),
              zucker: Value(_d(i['zucker'])),
              salz: Value(_d(i['salz'])),
              quelle: Value(_t(i['quelle']) ?? 'manuell'),
              kiKonfidenz: Value(_d(i['ki_konfidenz'])),
              kiHinweis: Value(_t(i['ki_hinweis'])),
              sortIndex: _wert(_i(i['sort_index'])),
            ),
          );
    }
    k.uebernommen++;
  }
}

/* --------------------------------------------------------- Tagesvorlagen */

Future<void> _pullTagesvorlagen(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final clientId = _t(z['client_id']);
    final name = _t(z['name']);
    if (clientId == null || name == null) {
      k.uebersprungen++;
      continue;
    }
    final bestand = await (db.select(
      db.dayTemplates,
    )..where((t) => t.clientId.equals(clientId))).getSingleOrNull();
    final entscheidung = _entscheidung(
      k,
      entityTyp: 'day_template',
      clientId: clientId,
      zeile: z,
      bestandUpdated: bestand?.updatedAt,
      bestandDeleted: bestand?.deletedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    final eintrag = DayTemplatesCompanion.insert(
      clientId: clientId,
      name: name,
      createdAt: _wert(pullZeit(z['created_at'])),
      updatedAt: Value(
        pullZeit(z['updated_at']) ?? pullZeit(z['created_at']) ?? clock.now(),
      ),
      deletedAt: Value(pullZeit(z['deleted_at'])),
      synced: const Value(true),
    );
    int id;
    if (bestand == null) {
      id = await db.into(db.dayTemplates).insert(eintrag);
    } else {
      await (db.update(
        db.dayTemplates,
      )..where((t) => t.id.equals(bestand.id))).write(eintrag);
      id = bestand.id;
    }
    await (db.delete(
      db.dayTemplateItems,
    )..where((t) => t.templateId.equals(id))).go();
    for (final i in _liste(z['items'])) {
      final iName = _t(i['name']);
      final iMahlzeit = _t(i['mahlzeit']);
      if (iName == null || iMahlzeit == null) continue;
      final serverFoodId = _i(i['food_id']);
      await db
          .into(db.dayTemplateItems)
          .insert(
            DayTemplateItemsCompanion.insert(
              templateId: id,
              foodId: Value(
                serverFoodId == null ? null : k.lebensmittelIds[serverFoodId],
              ),
              mahlzeit: iMahlzeit,
              name: iName,
              gramm: Value(_d(i['gramm'])),
              portionAmount: Value(_d(i['portion_amount'])),
              portionUnit: Value(_t(i['portion_unit'])),
              kcal: _d(i['kcal']) ?? 0,
              eiweiss: Value(_d(i['eiweiss'])),
              kohlenhydrate: Value(_d(i['kohlenhydrate'])),
              fett: Value(_d(i['fett'])),
              ballaststoffe: Value(_d(i['ballaststoffe'])),
              zucker: Value(_d(i['zucker'])),
              salz: Value(_d(i['salz'])),
              sortIndex: _wert(_i(i['sort_index'])),
            ),
          );
    }
    k.uebernommen++;
  }
}

/* ------------------------------------------------------------ Supplements */

Future<void> _pullSupplements(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final clientId = _t(z['client_id']);
    final name = _t(z['name']);
    if (clientId == null || name == null) {
      k.uebersprungen++;
      continue;
    }
    // Zuordnung Server-ID → clientId schon vor der Konfliktentscheidung
    // merken, damit Supplement-Logs desselben Pulls auflösbar sind.
    final serverId = _i(z['id']);
    if (serverId != null) k.supplementClientIds[serverId] = clientId;
    final bestand = await (db.select(
      db.supplements,
    )..where((t) => t.clientId.equals(clientId))).getSingleOrNull();
    final entscheidung = _entscheidung(
      k,
      entityTyp: 'supplement',
      clientId: clientId,
      zeile: z,
      bestandUpdated: bestand?.updatedAt,
      bestandDeleted: bestand?.deletedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    final eintrag = SupplementsCompanion.insert(
      clientId: clientId,
      name: name,
      dosisMg: Value(_d(z['dosis_mg'])),
      aktiv: Value(_b(z['aktiv']) ?? true),
      updatedAt: Value(pullZeit(z['updated_at']) ?? clock.now()),
      deletedAt: Value(pullZeit(z['deleted_at'])),
      synced: const Value(true),
    );
    if (bestand == null) {
      await db.into(db.supplements).insert(eintrag);
    } else {
      await (db.update(
        db.supplements,
      )..where((t) => t.id.equals(bestand.id))).write(eintrag);
    }
    k.uebernommen++;
  }
}

Future<void> _pullSupplementLogs(
  _PullKontext k,
  List<Map<String, dynamic>> zeilen,
) async {
  final db = k.db;
  for (final z in zeilen) {
    final serverId = _i(z['supplement_id']);
    final clientId = serverId == null ? null : k.supplementClientIds[serverId];
    final tag = datumKurz(z['tag_ymd']) ?? _t(z['tag_ymd']);
    if (clientId == null || tag == null) {
      // Ohne das Supplement in derselben Antwort ist die Server-ID nicht
      // auf eine lokale clientId auflösbar (Logs tragen keine clientId).
      k.uebersprungen++;
      continue;
    }
    final supplement = await (db.select(
      db.supplements,
    )..where((t) => t.clientId.equals(clientId))).getSingleOrNull();
    if (supplement == null) {
      k.uebersprungen++;
      continue;
    }
    final bestand =
        await (db.select(db.supplementLogs)..where(
              (t) =>
                  t.supplementId.equals(supplement.id) & t.tagYmd.equals(tag),
            ))
            .getSingleOrNull();
    final entscheidung = entscheideSyncKonflikt(
      eingehend: pullZeit(z['updated_at']),
      bestandUpdated: bestand?.updatedAt,
    );
    if (entscheidung != SyncKonfliktErgebnis.speichern) {
      k.uebersprungen++;
      continue;
    }
    await db
        .into(db.supplementLogs)
        .insertOnConflictUpdate(
          SupplementLogsCompanion.insert(
            supplementId: supplement.id,
            tagYmd: tag,
            genommen: Value(_b(z['genommen']) ?? false),
            updatedAt: Value(pullZeit(z['updated_at']) ?? clock.now()),
            synced: const Value(true),
          ),
        );
    k.uebernommen++;
  }
}
