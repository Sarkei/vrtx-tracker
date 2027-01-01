/// Reine Entscheidungslogik für den Sync-Pull (F4-Clienthälfte).
///
/// Spiegelt die serverseitige F7-Regel aus `server/src/sync-konflikt.ts`
/// (`entscheideSyncKonflikt`) 1:1, damit ein Pull lokale Daten exakt so
/// behandelt, wie der Server einen Push behandeln würde:
///
/// 1. Ein eingehender Datensatz gewinnt nur, wenn sein `updated_at` STRIKT
///    NEUER ist als das `updated_at` des lokalen Bestands. Ein älterer oder
///    gleich alter Serverstand überschreibt lokale Daten nicht.
/// 2. Existiert ein Tombstone mit `deleted_at >= updated_at` des
///    eingehenden Datensatzes, bleibt der Datensatz gelöscht. Ohne
///    eingehendes `updated_at` verliert der Datensatz gegen jeden
///    Tombstone (er kann seine Neuheit nicht beweisen).
/// 3. Trägt der lokale Bestand ein `deleted_at`, wird er nur von einem
///    echt neueren eingehenden Stand wiederbelebt.
///
/// Bewusst ohne DB- und JSON-Abhängigkeiten, damit die Regel wie die
/// übrigen Core-Module direkt unit-testbar ist.
library;

/// Ergebnis der Konfliktentscheidung, benannt wie serverseitig.
enum SyncKonfliktErgebnis { speichern, bestandNeuer, tombstone }

/// Wandelt einen Zeitwert aus einer Serverantwort (ISO-Text, DateTime oder
/// Millisekunden-Zahl) in ein [DateTime]; nicht parsebare Werte → null.
DateTime? pullZeit(Object? wert) {
  if (wert == null) return null;
  if (wert is DateTime) return wert;
  if (wert is num) {
    if (!wert.isFinite) return null;
    return DateTime.fromMillisecondsSinceEpoch(wert.toInt(), isUtc: true);
  }
  if (wert is String) {
    final text = wert.trim();
    if (text.isEmpty) return null;
    return DateTime.tryParse(text);
  }
  return null;
}

int? _ms(DateTime? zeit) => zeit?.millisecondsSinceEpoch;

/// Reine Konfliktentscheidung, Logik wie `entscheideSyncKonflikt` in
/// `server/src/sync-konflikt.ts`. Alle Zeiten dürfen null sein
/// (null = kein Wert vorhanden).
SyncKonfliktErgebnis entscheideSyncKonflikt({
  DateTime? eingehend,
  DateTime? bestandUpdated,
  DateTime? bestandDeleted,
  DateTime? tombstone,
}) {
  final eingehendMs = _ms(eingehend);
  final bestandUpdatedMs = _ms(bestandUpdated);
  final bestandDeletedMs = _ms(bestandDeleted);
  final tombstoneMs = _ms(tombstone);
  // Regel 2: Tombstone gewinnt gegen jeden Stand, der nicht echt neuer ist.
  if (tombstoneMs != null &&
      (eingehendMs == null || eingehendMs <= tombstoneMs)) {
    return SyncKonfliktErgebnis.tombstone;
  }
  // Regel 3: Gelöschter Bestand wird nur von einem echt neueren Stand belebt.
  if (bestandDeletedMs != null &&
      eingehendMs != null &&
      eingehendMs <= bestandDeletedMs) {
    return SyncKonfliktErgebnis.tombstone;
  }
  // Regel 1: Nur ein strikt neueres updated_at schlägt den Bestand.
  if (bestandUpdatedMs != null &&
      eingehendMs != null &&
      eingehendMs <= bestandUpdatedMs) {
    return SyncKonfliktErgebnis.bestandNeuer;
  }
  return SyncKonfliktErgebnis.speichern;
}

/// Ob ein eingehender Tombstone auf den lokalen Bestand anzuwenden ist:
/// Er gewinnt, wenn er nicht älter ist als der lokale Änderungsstand
/// (Tombstone >= Push-Zeit gewinnt, vgl. F7) und der Bestand nicht bereits
/// zu einem späteren Zeitpunkt gelöscht wurde.
bool pullTombstoneGewinnt({
  required DateTime tombstone,
  DateTime? bestandUpdated,
  DateTime? bestandDeleted,
}) {
  if (bestandUpdated != null && tombstone.isBefore(bestandUpdated)) {
    return false;
  }
  if (bestandDeleted != null && !tombstone.isAfter(bestandDeleted)) {
    return false;
  }
  return true;
}
