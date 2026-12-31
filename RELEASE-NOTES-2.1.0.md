# VRTX Tracker 2.1.0

- Release-Datum: 31.12.2026
- App: 2.1.0+210
- Backend: 2.1.0
- Lokales Drift-Schema und PostgreSQL-Schema: 6

## Neu

### Training und Sprachausgabe

- Trainingsvorlagen unterstützen normale Sätze sowie klar definierte Satztypen,
  Supersätze, Zirkel, EMOM und AMRAP mit Runden, Intervallen und Dauer.
- Der geführte Player führt diese Strukturen als echte Trainingszustände aus.
  Ausführungsdaten und der ursprüngliche Struktur-Snapshot werden gespeichert
  und synchronisiert. Nachträgliche Vorlagenänderungen verändern alte Sessions
  nicht.
- Deutsche Sprachausgaben kündigen Übungen, Sätze und Zeitvorgaben an. Die
  serielle Warteschlange verhindert überlappende Ansagen. Stopp verwirft auch
  wartende Aufträge. Wiederholen verwendet nur die letzte erfolgreich
  abgeschlossene Ansage.

### Readiness, Cardio und Routing

- Readiness-Checks berücksichtigen vorhandene Schlaf-, Symptom- und
  Belastungsangaben. Empfehlungen sind konservativ, regelbasiert und erklärbar.
  Die App stellt keine Diagnose. Eine Übernahme erfordert ausdrückliche
  Bestätigung.
- Cardio-Pläne und Routen besitzen eigene lokale und serverseitige Entitäten
  mit nutzerbezogenem, transaktionalem Sync und Tombstones.
- GPS-Aufzeichnung filtert ungenaue, doppelte und unplausible Punkte. Route,
  Manöver und Navigation zeigen reale Werte statt geschätzter Live-Daten.
- Internes Valhalla-Routing unterstützt Rennrad, Gravel, Mountainbike und
  Wandern für die dokumentierte Abdeckung Bayern und Österreich. Der Dienst hat
  keinen öffentlichen Port. Zieldistanz und tatsächliche Routendistanz werden
  getrennt ausgewiesen. Status und Healthcheck berücksichtigen das tatsächliche
  Valhalla-3.9.3-Format mit tileset_last_modified und available_actions.

### Ernährung und Kalorien

- Text-, Foto- und Barcode-Erfassung erzeugt editierbare Entwürfe. Rezepte
  können manuell oder mit KI erstellt, skaliert und als komplette Mahlzeit
  getrackt werden. Sie erweitern die vorhandenen Mahlzeitenvorlagen.
- KI- und OpenFoodFacts-Werte tragen Quelle und Unsicherheit. Fehlende
  Pflichtwerte werden nicht erfunden.
- Das Kalorienbudget trennt Ist-Verbrauch, Ziel, Rest, Offset und Datenfrische.
  Der optionale Offset ist auf minus 500 bis plus 500 kcal begrenzt.

### Garmin, Benachrichtigungen und Widgets

- Garmin-Aktivitätsdetails und vorhandene Herzfrequenzsamples werden verzögert
  mit Synchronisationsstand geladen. Es gibt keine erfundene Live-Messung.
- Erinnerungen verwenden eigene IDs, ein Zwei-Stunden-Raster für Wasser unter
  Android und den Urlaubsmodus. Windows löst keine sofortigen Dauer-Ticks aus.
- Android-Widgets zeigen Quelle und Datenstand. Fehlende Werte erscheinen als
  fehlend und nicht als aktuelle Null.

## Datenmigration

Schema 6 erweitert Bestandsdaten additiv. Neue Trainings-, Satz- und
Mahlzeitenfelder besitzen kompatible Defaults. Cardio-Pläne, Routen und
Readiness-Checks kommen als neue Tabellen hinzu. Die isolierte Restore-,
Migrations- und Rollback-Probe mit Zählvergleichen ist bestanden. Die
produktive Übernahme bleibt ein separates Release-Gate.

## Verifikation

Vor Commit und Tag wurden mit Flutter 3.50.4 und Dart 3.14.4 BuildRunner mit
172 Ausgaben, die Analyse ohne Errors und Warnings sowie 296/296 Flutter-Tests
ausgeführt. Der abschließende visuelle Lauf bestand 554/554 Tests ohne
Update-Modus; alle 972 Golden-Hashes blieben unverändert. Die neuen und
geänderten Ansichten wurden in fünf dokumentierten Sichtprüfungsrunden bei
320, 375, 768, 1024 und 1440 px in hell und dunkel geöffnet. Die 136
veränderten Bestandsbilder und zehn neuen TTS-Scrollbilder des letzten Updates
wurden zusätzlich pixelbasiert klassifiziert.

Backend: frisches npm ci, TypeScript-Check, Build, 96/96 Tests und npm audit
mit 0 Schwachstellen. Actionlint und git diff --check waren erfolgreich.
Gitleaks fand in der Git-Historie und in der bereinigten Commit-Quelle keine
Befunde. Die lokale, von Git ausgeschlossene Android-Signing-Datei ist nicht
Bestandteil der Commit-Quelle.

Der isolierte Valhalla-Lauf lud 412 Kacheln und berechnete eine echte Route
über 1,687 km mit 17 Manövern, Shape und deutscher Ansage. Healthcheck und
Statuslogik wurden gegen das reale Antwortformat sowie Negativfälle geprüft.

Die isolierte Produktionskopie migrierte von Schema 5 mit 25 Tabellen und 779
Zeilen auf Schema 6 mit 28 Tabellen. Alle 25 Bestandszählungen blieben
erhalten; cardio_plaene, cardio_routen und readiness_checks kamen leer hinzu.
Der Wiederholungslauf war idempotent. Das Rollback-Image 2.0.0/1d62ab6 startete
gegen die migrierte Kopie erfolgreich. Produktivdaten wurden dabei nicht
verändert.

Native Workflows, Artefaktprüfungen, Produktivdeploy und Downloads-Hub-Abnahme
sind separate Release-Gates. Ihre finalen Nachweise liegen in der Release-
Evidence und werden nicht durch die oben genannten Tests vorweggenommen.

## Abnahmegrenzen

Unit-, Golden-, Integrations- und Emulatortests ersetzen keine physischen
Android- und Windows-Tests. Echte GPS-Empfänger, hörbare TTS-Ausgabe, Audiofokus,
Home-Screen-Widgets, Systembenachrichtigungen, Netzwerkwechsel und Garmin-Login
mit MFA bleiben separate Abnahmen. Ein erfolgreicher TTS-API-Aufruf beweist
keinen hörbaren Ton. Ein Routing-Erfolg beweist keine GPS-Genauigkeit.

Ein Play-Store-Release ist nicht freigegeben.
