# Stand

Datum: 31.12.2026.

## Version und Freigabe

- App: 2.1.0+210 für den Tag v2.1.0. Server 2.1.0 mit lokalem Drift- und
  PostgreSQL-Schema 6. Finaler Commit und produktiver Short-SHA stehen im
  Release-Nachweis.
- 2.1.0 ergänzt strukturierte Workouts mit deutschem TTS, Readiness und
  Cardio-Plänen, internes Valhalla-Routing, GPS-Navigation, Rezepten und
  Text-KI, getrennte Kalorienbudgets sowie ehrliche Daten- und Plattformgrenzen.
- 2.0.0 ergänzt Tagesvorlagen mit Sync, eigenen Gewichtsverlauf, Trainingslast,
  Schlafphasen, kontrolliertes GPS-Tracking, sechs Einstellungsgruppen und
  gemeinsame responsive Dialoge. Foto-Analyse und Timeouts sind gehärtet.
- 1.7.0 trennt Vital und Trainingsstatistiken, ergänzt Garmin-Vollbilddetails,
  vereinheitlicht den Gesamtverbrauch und überarbeitet Suche, Kamera, Scanner,
  Plangenerator und Akzentfarben. Backend-Code und App-Symbole bleiben unverändert.
- 1.6.0 bringt die getrennte Auswertung für Training und Gesundheit/Erholung,
  responsive Detail-Sheets, beschriftete interaktive Diagramme, eine ruhigere
  Gesundheitsseite, daten-erhaltende Datumsmigration und die getrennte Übernahme
  des vorhandenen Serververlaufs.
- 1.5.0 ergänzt Supplement-Tracker, Momentum-Karte, Körperumfänge mit
  KFA-Foto-Schätzung, Muskelkarte, Zeitsparmodus, Urlaubs- und Verletzungsmodus
  sowie den Garmin Write-Back (Gewicht, Wasser, Körperfett, Training, Cardio,
  Ernährung; Ernährung erfordert Garmin Connect+).
- 1.4.2 gestaltet die Tagesübersicht der Ernährung (Kalorienring mit
  Makrobalken), die Trainingsstartseite (Hero-Karte, Heute geplant) und die
  Cardio-Aktivitätsauswahl (Kartengitter) im MCI-Stil um.
- 1.4.1 erneuert die Ernährungserfassung: zentraler Erfassen-Button mit
  Mahlzeit- und Art-Auswahl in einem Schritt, keine Schnellerfassungs-Box
  mehr, Körper und Wasser ausschließlich im Gesundheitsbereich.
- 1.4.0 richtet die Navigation nach dem MCI-Vorbild aus (Dashboard, vereintes
  Training mit Kraft- und Cardio-Umschalter, Ernährung, neuer Statistikbereich,
  Gesundheit, Mehr) und macht Garmin zur Live-Datenquelle: Server-Takt alle 10
  Minuten, App-Synchronisation bei Start, alle 5 Minuten im Vordergrund und per
  Nach-unten-Ziehen. Das Dashboard zeigt Schlafstunden und Ruhepuls zusätzlich
  in der Garmin-Kachelübersicht.
- 1.3.0 brachte die 365-Tage-Garmin-Historie mit lokalem Reihen-Übernahm,
  das dynamische Kalorienziel aus gemessenem Verbrauch, Größe und Alter als
  editierbare Garmin-Vorschläge sowie sechs Makro-Stile mit Tageszielen in der
  Ernährungs-Ansicht. Android-APK, App Bundle, portable Windows-ZIP und
  Setup-EXE werden über die Tag-Workflows erzeugt.
- Android-APK und App Bundle verwenden einen dedizierten privaten
  Release-Schlüssel. Schlüsseldaten sind nicht Bestandteil des Repositories.
- Commit, Push, Tag, GitHub-Release, native Downloads, Downloads-Hub-
  Verifikation und Backend-Deploy sind für 2.1.0 am 31.12.2026 ausdrücklich
  freigegeben. Play Store ist nicht freigegeben.
- Commit, Push, Tag, GitHub-Release, native Downloads, Downloads-Hub-Verifikation
  und Backend-Deploy sind für 2.0.0 am 30.12.2026 ausdrücklich freigegeben.
  Play Store ist nicht freigegeben.
- Commit, Push, Tag, Release, Backend-Deploy und Downloads-Hub wurden für
  1.6.0 am 28.12.2026 ausdrücklich freigegeben. Die Aufnahme des portablen ZIP
  in den Downloads-Hub war bereits am 27.12.2026 freigegeben und bestanden.
- Commit, Push, Tag, GitHub-Release mit nativen Downloads und Downloads-Hub-
  Verifikation sind für 1.7.0 ausdrücklich freigegeben. Kein Play-Store-Release,
  kein Backend-Deploy und keine Änderung an App-Icon oder Hub-Symbol.

## Release 2.1.0: Strukturiertes Training, Routing und erklärbare Daten

- Trainingsblöcke und tatsächlich ausgeführte Sätze verwenden gemeinsame
  Client-IDs und unveränderliche Struktur-Snapshots. Der Player führt Supersätze,
  Zirkel, EMOM und AMRAP als echte Zustände und synchronisiert die Ausführung.
- Die deutsche Sprachausgabe arbeitet seriell. Stopp invalidiert aktuelle und
  wartende Ansagen, auch wenn eine native Engine-Future nicht abschließt. Die
  Wiederholung verwendet nur die letzte erfolgreich abgeschlossene Ansage.
- Readiness liefert regelbasierte, erklärbare Empfehlungen und keine Diagnose.
  Eine Übernahme in den Cardio-Plan erfordert eine ausdrückliche Bestätigung.
- Valhalla läuft ohne Host-Port im internen Netz. Bayern und Österreich wurden
  als gleich datierte Extrakte gemergt. Route, reale Distanz, Abweichung,
  Shape, Manöver, Datenstand und ODbL-Attribution bleiben sichtbar.
- Der Routing-Status und der Healthcheck verwenden bei Valhalla 3.9.3 den
  positiven tileset_last_modified zusammen mit available_actions=route. Das
  nicht mehr gelieferte has_tiles ist keine Pflicht mehr; ein explizites false
  bleibt maßgeblich. Eine echte Testroute über 1,687 km mit 17 Manövern und
  deutscher Ansage ist nachgewiesen.
- Rezepte erweitern die vorhandenen Mahlzeitenvorlagen. KI- und OFF-Werte sind
  editierbar und mit Quelle sowie Unsicherheit gekennzeichnet.
- Schema 6 ist lokal und in Postgres additiv. Neue Syncs sind nutzerbezogen,
  transaktional und unterstützen Tombstones. Fehlende Messwerte bleiben null.
- Vor dem Tag bestanden BuildRunner mit 172 Ausgaben, die Analyse ohne Errors
  und Warnings, 296/296 Flutter-Tests sowie 554/554 visuelle Tests ohne
  Update-Modus. Alle 972 Golden-Hashes blieben stabil. Fünf dokumentierte
  Sichtprüfungsrunden öffneten die neuen und geänderten Ansichten bei 320, 375,
  768, 1024 und 1440 px in hell und dunkel.
- Backend: frisches npm ci, TypeScript-Check, Build, 96/96 Tests und npm audit
  mit 0 Schwachstellen. Actionlint, git diff --check und Gitleaks für
  Git-Historie und bereinigte Commit-Quelle waren ohne Befund.
- Die isolierte Produktionskopie migrierte von Schema 5 mit 25 Tabellen und 779
  Zeilen auf Schema 6 mit 28 Tabellen. Alle Bestandszählungen blieben erhalten,
  die drei neuen Tabellen kamen leer hinzu und der Wiederholungslauf war
  idempotent. Das Rollback-Image 2.0.0/1d62ab6 startete gegen die migrierte
  Kopie erfolgreich. Produktivdaten wurden bei der Probe nicht verändert.
- Der isolierte Valhalla-Lauf lud 412 Kacheln und berechnete eine echte Route
  über 1,687 km mit 17 Manövern, Shape und deutscher Ansage. Der korrigierte
  Healthcheck bestand Positiv- und Negativtest gegen den realen Status.
- Native Workflows, Artefaktprüfungen, Produktivdeploy und Downloads-Hub-
  Abnahme sind separate Release-Gates mit eigenen Nachweisen in der Release-
  Evidence. Verifikation und ehrliche Abnahmegrenzen: siehe
  RELEASE-NOTES-2.1.0.md.

## Release 2.0.0: Tagesvorlagen, Verlauf und kontrollierte Erfassung

- Tagesvorlagen speichern vollständige Ernährungstage einschließlich Portionen
  und Nährwerten. Anwenden erzeugt neue Tagebucheinträge, ohne Quelle oder
  bereits angewendete Tage zu verändern. Löschen und Sync sind enthalten.
- Lokales Drift-Schema 5 und PostgreSQL-Schema 5 ergänzen die Tagesvorlagen
  additiv. Die isolierte Produktionskopie migrierte von Schema 4 auf 5 mit 23
  auf 25 Tabellen. Alle 23 Bestandszählungen und insgesamt 777 Zeilen blieben
  erhalten, der Wiederholungslauf war idempotent.
- Sync-v2-Vorlagen und Löschaufträge werden auf derselben Verbindung
  transaktional geschrieben. Unit-Tests sowie reale PostgreSQL-COMMIT- und
  ROLLBACK-Proben verhindern leere oder partielle Vorlagen nach einem Fehler.
- Eigener Gewichtsverlauf für 30 Tage, 90 Tage und zwölf Monate verwendet nur
  gespeicherte KoerperLogs. Fehlende Messtage werden nicht interpoliert.
- Trainingslast ist das Volumen aus Gewicht × Wiederholungen erledigter lokaler
  Sätze. Offene und unplausible Sätze sind ausgeschlossen, Formel und Zählung
  sind sichtbar. Es werden keine Garmin-Lastwerte erfunden.
- Die Schlafübersicht zeigt Dauer, Score, Qualität, Tief-, Leicht-, REM- und
  Wachphasen sowie Nachtwerte. Fehlende Werte bleiben als fehlend kenntlich.
- GPS-Tracking besitzt kontrollierte Bereit-, Aktiv-, Pause-, Fehler- und
  Speicherzustände. Einstellungen verwenden sechs Gruppen und responsive
  Master-Detail-Navigation. Eine gemeinsame Dialoghülle sichert lange Inhalte
  und erreichbare Aktionen. Karten verwenden einheitlich 10 px Kontur.
- Foto-Analyse prüft JPEG, PNG und WebP anhand der Bytesignatur, Base64 und
  Dateigröße. App und Server besitzen abgestimmte Timeouts. Standardmodell ist
  mistral-small-latest, konfigurierbar über VISION_MODEL und VISION_TIMEOUT_MS.
- Verifikation: 42/42 Flutter-Testdateien getrennt mit 212 Tests und 0
  übersprungen; Analyse 0 Errors, 0 Warnings, 206 nicht fatale Infos. Zwei
  visuelle Läufe mit jeweils 484 Tests und 832 stabilen Golden-Hashes.
- Alle 332 neuen oder geänderten Goldens wurden einzeln klassifiziert und in
  zwei Runden tatsächlich sichtgeprüft. Alle 500 unveränderten Dateien sind
  durch Kontaktbögen oder ältere Sichtnachweise abgedeckt.
- Backend: frisches npm ci, Check, Build, 74/74 Tests und npm audit mit 0
  Schwachstellen. Actionlint, git diff --check und Gitleaks ohne Befund.
- Nativer Barcode-Test auf dem Android-Emulator mit EAN 4006381333931 sowie
  Kamera, Doppel-Detection, Produktsuche, Portionsdialog, Abbruch, Rescan und
  Speichern bestanden. Dies ist kein physischer Gerätetest.
- Offen bleiben physische Android-/Windows-Tests einschließlich Installation
  und Updatepfad, echte Android-Benachrichtigung, echter Garmin-Login/MFA/
  Livetest, reale Netzwerkwiederholung und formale Fokus-/Tastaturprüfung.

## Release 1.7.0: Vital, Statistiken und zuverlässige Erfassung

- Die fünf Hauptreiter trennen Start, Training, Essen, Vital und Statistiken.
  Einstellungen sind eine Vollbildroute über ein gemeinsames Zahnrad.
- Vital priorisiert den Heute-Block und bündelt Garmin-Tagesdaten. Jede
  Garmin-Kachel öffnet eine Vollbilddetailseite mit zugehörigen Werten,
  Zeitraum, Diagramm und vorhandener Historie. Statistiken enthält nur Training.
- Dashboard, Ernährung und Android-Widget verwenden den Garmin-Gesamtverbrauch.
  Das Essensbudget bleibt Ziel minus Aufnahme. Es gibt keine erfundenen
  Intrady-Zeitreihen; der Tageswert folgt der vorhandenen Synchronisation.
- Die Ernährungssuche reagiert während der Eingabe mit Debounce und
  Revisionsschutz. Foto startet direkt die Kamera. Der Scanner kontrolliert
  Lifecycle und Controller-Wechsel und zeigt Fehler statt Schwarz.
- Der Plangenerator ist eine Vollbildseite mit Ruhetagen und direktem
  Planeditor-Übergang. Orange und Rot sind rechnerisch und visuell getrennt,
  die Akzentflächen messen 48 × 48 px.
- Finaler Quelltext-Nachweis: 33 geänderte oder neue Dart-Dateien formatiert
  und geprüft, BuildRunner mit 48 Ausgaben, 156/156 Flutter-Tests und 150/150
  visuelle Tests ohne Update-Modus. Alle 224 Golden-Hashes blieben stabil.
  Analyse mit 0 Fehlern, 0 Warnungen und 58 bekannten Deprecation-Infos.
- Backend mit frischem `npm ci`, TypeScript, Build, 63/63 Tests und
  `npm audit` mit 0 Schwachstellen. Actionlint, `git diff --check`,
  statische Callback-Inventur und Gitleaks ohne Befund.
- Vier weitere Korrekturzyklen in der Abschlussphase: Cardio-Einstellungen-
  Zugang, deterministische Onboarding-Testdatenbank, vollständige Golden-
  Übernahme und zwei Lint-Korrekturen. Der finale Gesamtzyklus wurde danach
  vollständig wiederholt und bestand ohne Update-Modus.
- Offen bleiben physische Android-/Windows-Tests, echte Kamera- und
  Barcode-Nutzung, echte Netzwerkwiederholung, echter Garmin-Login und
  Liveabnahme sowie eine formale Fokus- und Tastaturprüfung.

## Release 1.6.0: Auswertung und Gesundheit

- „Statistik“ heißt in der sichtbaren Navigation jetzt „Auswertung“. Training
  und Gesundheit/Erholung sind getrennt, Zeiträume und Detail-Sheets wirken
  auf Kennzahlen, Muskelgruppen und beschriftete interaktive Diagramme.
- Die Gesundheitsseite ist ruhiger gegliedert, Erfassungen sind einklappbar,
  Einheiten und deutsche Zahlenformate sind vereinheitlicht. Unter 420 px
  verwenden Navigation und Screenreader Kurztitel beziehungsweise Vollnamen so,
  dass sich bei 375 px keine Labels mehr berühren.
- „Serververlauf laden“ importiert ausschließlich `GET /api/garmin/reihe` ohne
  externen Garmin-Abruf. Externe Aktualisierung und einjähriger Abruf bleiben
  getrennte Aktionen. Gespeicherte Aktivitäten nutzen den VRTX-Konto-Guard.
- Lokales Drift-Schema 4 migriert kanonische und ISO-Datumsschlüssel ohne
  Datenverlust. Importe erhalten Nicht-null-Bestandswerte und den jeweils
  neuesten `aktualisiert`-Zeitstempel. Strikte Datumsprüfung und der
  PostgreSQL-DATE-Parser verhindern normalisierte oder verschobene Kalendertage.
- Verifikation: `flutter pub get --enforce-lockfile`, BuildRunner und
  Formatprüfung erfolgreich; Analyse mit 0 Fehlern, 0 Warnungen und 49
  bekannten Deprecation-Hinweisen; 134/134 Flutter-Tests bestanden.
- Visuell: 76/76 Tests und 176 stabile Goldens. Zwei Sichtprüfungsrunden,
  abschließende Bildkontrolle und eine zusätzliche Achsenprüfung mit 10/10
  temporären Tests und 50 Aufnahmen wurden dokumentiert. Geöffnete Stichproben
  bestätigten lesbare Achsen ohne Überlappung. Navigationsrechtecke sind bei
  320, 375 und 420 px durch Widget-Tests abgesichert.
- Backend: nach frischem `npm ci` 63/63 Tests, TypeScript-Prüfung und Build
  erfolgreich; `npm audit` ohne Befund. Actionlint, `git diff --check` und
  Gitleaks für bereinigte Quelle, Git-Historie und Git-Konfiguration ohne Befund.
- Read-only-Serverbestand am 28.12.2026: 300 Garmin-Tage und 299 Schlaftage
  jeweils vom 04.03.2026 bis 28.12.2026 sowie 30 Aktivitäten vom 05.03.2026
  bis 01.12.2026.
- Offen bleiben physische Android-/Windows-Tests, die echte Garmin-Abnahme und
  eine formale Kontrast-, Fokus- und Tastaturprüfung.

## Sync-Konfliktregeln (F7, 01.01.2027)

- Zentrale Regel in `server/src/sync-konflikt.ts`, angewandt auf alle
  client_id-basierten Sync-Upserts (Legacy-Sync in `server.ts`:
  trainings_sess, cardio_aktivitaeten, tagebuch; `sync-v2.ts`:
  training_vorlagen, mahlzeiten_vorlagen, tages_vorlagen; `sync-21.ts`:
  cardio_plaene, cardio_routen, readiness_checks). Keine neue Migration —
  die vorhandenen Spalten `updated_at`/`deleted_at` und die Tabelle
  `sync_tombstones` (Schema 3) reichen aus.
- Ein eingehendes Update gewinnt nur bei strikt neuerem `updated_at` als
  der Bestand. Abgleich vor dem Upsert (in sync-v2/sync-21 innerhalb der
  Transaktion); zusätzlich setzt jeder Upsert in Postgres atomar die
  WHERE-Bedingung `(<tabelle>.updated_at IS NULL OR EXCLUDED.updated_at >
  <tabelle>.updated_at)` durch.
- Tombstone-Abgleich: Ein `sync_tombstones`-Eintrag (bzw. ein gesetztes
  `deleted_at` am Bestand) mit Zeit >= eingehendem `updated_at` gewinnt —
  der Datensatz bleibt gelöscht, ein alter Push belebt ihn nicht wieder.
  Erst ein echt neuerer Push (updated_at > Löschzeit) darf wiederbeleben.
- Löschpfade gehärtet: Tombstone-Upserts behalten per `GREATEST` die
  späteste Löschzeit, und das Lösch-Update auf der Entität greift nur
  gegen nicht-neueren Bestand (`updated_at <= deleted_at`).
- Verlierende Pushes werden komplett übersprungen (kein Upsert, keine
  Kindzeilen, kein Zähler, keine Garmin-Jobs). Tests:
  `server/test/sync-konflikt.test.ts` (Entscheidungslogik plus Routen
  gegen die Fake-DB: älterer Push verliert, Tombstone gewinnt, neuerer
  Push gewinnt, neuerer Push nach Delete gewinnt).

## Sync-Pull und Konto-Export (F4, Server, 01.01.2027)

- Neu in `server/src/pull-export.ts`, registriert in `server.ts`
  (`registrierePullUndExport`), Auth per JWT wie alle Sync-Routen, nur
  eigene Daten (`user_id` aus dem Token). Keine neue Migration — genutzt
  werden die vorhandenen Zeitspalten und `sync_tombstones` (Schema 3/6).
- `GET /api/sync/pull?seit=<ISO-Zeitstempel>`: Ohne `seit` vollständiger
  Stand, mit `seit` nur Datensätze mit Änderungszeitpunkt strikt danach
  (je Tabelle `updated_at`, ersatzweise `created_at` bzw.
  `aktualisiert`). Ungültiges `seit` → 400. Antwort:
  `{status, serverZeit, seit, angefragtSeit, daten}` — `serverZeit` und
  `seit` sind identisch (Serverzeit, vor den Abfragen fixiert) und dienen
  als `seit`-Wert des nächsten Pulls. `daten` ist nach Entitätstypen
  gruppiert wie im Push: `sessions` (mit `saetze`), `cardio`, `tagebuch`,
  `lebensmittel`, `trainingsvorlagen` (mit `uebungen`),
  `mahlzeitenvorlagen`/`tagesvorlagen` (mit `items`), `supplements`,
  `supplementLogs`, `koerper`, `koerperUmfaenge`, `verletzungen`,
  `cardioPlaene`, `cardioRouten`, `readinessChecks`, `garminTage`,
  `garminSchlaf`, `garminAktivitaeten` und `tombstones`. Gelöschte
  Datensätze werden nicht herausgefiltert (`deleted_at` bleibt sichtbar),
  Tombstones (`user_id`, `entity_type`, `entity_id`, `deleted_at`) liegen
  als eigene Gruppe bei.
- `GET /api/konto/export`: Vollständiger JSON-Export des eigenen Kontos
  als Download (`Content-Disposition: attachment;
  filename="vrtx-export-<JJJJ-MM-TT>.json"`, Content-Type
  `application/json`). Format:
  `{format: "vrtx-konto-export", version: 1, exportiertAm, konto, daten}`
  mit denselben `daten`-Gruppen wie der Pull (ungefiltert) plus
  `garminSyncStatus` und `garminWriteJobs`. `konto` enthält die
  Stammdaten ohne `passwort_hash`; von den Garmin-Tokens wird nur
  `garminVerbunden` (bool) und `garminTokensAktualisiert` vermerkt —
  Tokens werden in keiner Form exportiert (`tokens_enc` wird zusätzlich
  defensiv aus allen Zeilen entfernt).
- Tests: `server/test/pull-export.test.ts` gegen die Fake-DB
  (`tabellen`-Store in `test/fake-db.ts`): Pull nur eigene Daten,
  `seit`-Filter, Deletes/Tombstones enthalten, Kindzeilen verschachtelt,
  Export ohne Passwort-Hash/Garmin-Token mit Download-Headern, beide
  Endpunkte ohne/ mit ungültigem Token → 401. Die Client-Hälfte des Pulls
  ist inzwischen als C1 umgesetzt (siehe nächster Abschnitt); eine
  Export-UI in der App bleibt offen.

## Sync-Pull-Client (C1/F4, App, 01.01.2027)

- Pull-Client in der App: `ApiClient.pullSync({seit})`
  (`GET /api/sync/pull`, defensives Parsing: unbekannte Entitätsgruppen
  werden ignoriert) und die Anwendung in `lib/state/pull_sync.dart`
  (`datenVomServerHolen(ref, {voll})`, Ergebnis `PullErgebnis` mit
  Zählern übernommen/übersprungen/Löschungen). Kein DB-Schema-Umbau und
  keine Migration nötig — alle Zieltabellen haben bereits
  clientId/updatedAt/deletedAt bzw. einen Tages-Schlüssel.
- Ablauf: Tombstones der Antwort werden zuerst als Entscheidungsgrundlage
  gesammelt, dann die Gruppen in Abhängigkeitsreihenfolge eingespielt
  (Lebensmittel vor Tagebuch/Vorlagen-Items, Supplements vor ihren Logs,
  Garmin-Tage/-Schlaf über das Datum zusammengeführt wie beim
  Garmin-Einzelabruf), zuletzt die Tombstones selbst angewendet
  (lokal `deletedAt` setzen, wie der Bestand Löschungen abbildet, und als
  `synced` in `sync_tombstones` vermerkt). Kindzeilen (Sätze, Übungen,
  Items) werden wie beim Push vollständig ersetzt. Übernommene Zeilen
  sind `synced = true`, damit der nächste Push sie nicht erneut sendet.
- Konfliktregel: exakt die F7-Regel des Servers, als reine Funktion in
  `lib/core/sync_pull.dart` gespiegelt (`entscheideSyncKonflikt`,
  `pullTombstoneGewinnt`, Tests in `test/core/sync_pull_test.dart`):
  Nur ein strikt neueres `updated_at` schlägt den lokalen Bestand;
  Tombstone >= eingehendem Stand gewinnt; ein gelöschter Bestand wird
  nur von echt Neuerem belebt. Lokale neuere Daten bleiben bei der
  Wiederherstellung also immer erhalten.
- `seit`-Persistenz: Die `serverZeit` der Antwort wird nach Erfolg in
  den Einstellungen gespeichert (`Einstellungen.letzterPullSeit`,
  SharedPreferences-Schlüssel `letzter_pull_seit`) und beim nächsten
  inkrementellen Pull als `seit` gesendet. Abmelden setzt den Wert
  zurück (neues Konto/Server startet mit Voll-Pull).
- Sichtbare Aktion: „Daten wiederherstellen“ in den Einstellungen
  (Konto und Synchronisation) mit Bestätigungsdialog; löst einen
  Voll-Pull aus und meldet das Ergebnis (übernommen/übersprungen/
  Löschungen) im bestehenden Statusband. Ein automatischer Pull nach
  Login wurde ausgelassen: Es gibt dafür keinen bestehenden Haken
  (der Login-Pfad in den Einstellungen hat keinen DB-Zugriff, die DB
  hängt umgekehrt an den Einstellungen).
- Grenzen des Mappings (Server liefert Rohspalten, keine clientIds für
  alles): Eigene Lebensmittel haben serverseitig keine client_id —
  Abgleich über Barcode, ersatzweise Name; die `food_id`-Verweise von
  Tagebuch/Items werden über die Server-ID desselben Pulls zugeordnet
  (ohne Zuordnung bleibt der Verweis leer, Nährwerte stehen an der
  Zeile selbst). Supplement-Logs tragen nur die Server-ID des
  Supplements; sie sind nur auflösbar, wenn das Supplement in derselben
  Antwort mitkommt (beim Voll-Pull immer der Fall). Garmin-Aktivitäten
  haben keine lokale Tabelle und werden nicht übernommen (Anzeige läuft
  über die Garmin-API).

## Konto-Lebenszyklus in der App (C2, 01.01.2027)

- Neuer Abschnitt im Bereich „Konto und Synchronisation" der Einstellungen
  (nur bei angemeldetem Konto sichtbar, wie der Bestand): „Passwort
  ändern/festlegen", „Daten exportieren" und „Konto löschen", jeweils mit
  Erklärungstext und Bestätigungsdialog im Bestandsmuster
  (`VrtxAlertDialog`, Statusband).
- Passwort ändern: Dialog mit aktuellem Passwort (nur wenn das Konto schon
  eines hat — reine Garmin-Konten setzen ihr erstes ohne), neuem Passwort
  und Wiederholung (Mindestlänge 8 wie bei der Registrierung).
  `ApiClient.passwortSetzen(passwort, {aktuellesPasswort})` sendet jetzt
  auch `aktuellesPasswort` an `POST /api/auth/passwort` (serverseitiges
  Feld für das neue Passwort heißt `passwort`). Die Antwort ist eine
  vollständige Auth-Antwort; das frische Token-Paar wird über
  `authAntwortUebernehmen` übernommen, weil der Wechsel alle bisherigen
  Sitzungen entwertet — das gilt jetzt auch für den bisherigen
  Garmin-Pfad „VRTX-Passwort speichern", der vorher das alte (damit
  ungültige) Token behielt. 401 wird als „aktuelles Passwort falsch"
  angezeigt.
- Daten exportieren: `ApiClient.kontoExport()` (`GET /api/konto/export`)
  liefert die rohen Bytes plus den Dateinamen aus dem
  Content-Disposition-Header (Fallback `vrtx-export.json`). Es gibt im
  Projekt kein Share-/Speicher-Muster und kein `share_plus` in den
  Dependencies; ohne neue Dependency geht der Export deshalb als Fallback
  in die Zwischenablage, mit Dateinamen und Speicherhinweis im Statusband.
  Eine echte Teilen-/Speichern-Aktion bleibt als Folgearbeit offen.
- Konto löschen: zweistufig — Warndialog (alle Serverdaten unwiderruflich,
  lokale Daten bleiben erhalten, Export-Hinweis), dann Passwort-Eingabe.
  `ApiClient.kontoLoeschen(passwort)` nutzt `DELETE /api/konto` mit
  Passwort im Body (dafür sendet `_anfrage` bei DELETE jetzt einen Body
  mit). Erst nach serverseitigem Erfolg folgt lokal `abmelden()`; bei
  falschem Passwort (401) wird der Fehler angezeigt und lokal nichts
  verändert.
- Tests: Mock-Tests in `test/data/api_test.dart` für `passwortSetzen`
  (Pfad, Methode, Body mit/ohne `aktuellesPasswort`, Bearer-Header, 401),
  `kontoExport` (GET, Bearer, Dateiname aus dem Header, Fallback) und
  `kontoLoeschen` (DELETE, Pfad, Passwort-Body, Bearer). Nicht kompiliert
  und nicht ausgeführt (kein Flutter-SDK in dieser Umgebung), nur statisch
  gegen Serververtrag und Bestandsmuster geprüft.

## Lokales JSON-Backup und GPX-Export (C3, App, 01.01.2027)

- Lokales Backup ohne Konto und Server: `backupExportieren(ref)` /
  `backupImportieren(ref, jsonText)` in `lib/state/backup_sync.dart`,
  reine Format-Logik in `lib/core/backup.dart` (Tests in
  `test/core/backup_test.dart`). Format: `{format: "vrtx-backup",
  version: 1, exportiertAm, daten}` — die `daten`-Menge trägt exakt das
  Pull-Format des Servers (`server/src/pull-export.ts`, Gruppen und
  snake_case-Feldnamen), deshalb spielt der Import über denselben Pfad
  ein wie ein Server-Pull: Dafür wurde der Einspiel-Kern von C1 als
  `pullDatenEinspielen(db, userId, daten)` aus `datenVomServerHolen`
  herausgelöst und wird von beiden Wegen genutzt. Es gilt also auch
  beim Backup die F7-Konfliktregel (strikt neueres `updated_at`
  gewinnt, Tombstones bleiben wirksam) — ein älteres Backup
  überschreibt neuere lokale Daten nicht. IDs im Backup sind die
  lokalen DB-IDs und nur backup-intern konsistent (Lebensmittel- und
  Supplement-Verweise lösen wie beim Pull über die mitgelieferten IDs
  auf). Validierung vor jedem Schreiben: Format-Kennung und Version
  werden geprüft, fremdes/kaputtes JSON wird mit klarer Meldung
  abgelehnt und nichts verändert; der Server-Konto-Export
  (`vrtx-konto-export`, Version 1, gleiche `daten`-Struktur) wird als
  Importquelle ebenfalls akzeptiert.
- Nicht enthalten (wie beim Server-Pull/-Export): Trainingspläne
  (WorkoutPlans/PlanDays/PlanExercises), Übungsbibliothek (Exercises),
  App-Einstellungen und Garmin-Aktivitäten (keine lokale Tabelle).
  Garmin-Tage/-Schlaf werden aus der lokalen `healthDays`-Tabelle als
  `garminTage`/`garminSchlaf` exportiert (Schlaf nur für Tage mit
  Schlafwerten). Zugangsdaten/Tokens enthält das Backup nicht.
- Transportweg Zwischenablage (bewusste Einschränkung): Es gibt im
  Projekt kein `share_plus`/`file_picker` und keine neue Dependency;
  wie der C2-Export geht das Backup deshalb in die Zwischenablage
  („Backup erstellen" mit Datensatz-/Größenangabe im Statusband) und
  wird aus der Zwischenablage wiederhergestellt („Backup aus
  Zwischenablage wiederherstellen", Bestätigungsdialog mit Hinweis auf
  die Konfliktregel, Ergebnis im Statusband wie bei C1/C2). Die
  Backup-Karte steht im Bereich „Konto und Synchronisation" direkt
  unter der Konto-Karte und ist damit auch im reinen Lokalmodus
  erreichbar. Eine echte Teilen-/Datei-Aktion bleibt Folgearbeit.
- GPX-Export: `gpxAusPunkten(name, punkte)` in `lib/core/backup.dart`
  erzeugt GPX 1.1 per String-Building (trk/trkseg/trkpt, XML-Escaping
  des Namens, `ele`/`time` nur wenn vorhanden). Helfer
  `punkteAusTrack` (Aktivitäts-Track `[lat, lng, hoehe]`, Höhe 0 =
  unbekannt) und `punkteAusShape` (Shape-Objekt mit Punktliste oder
  Polyline6, dekodiert per `decodeValhallaShape`). UI: Aktion „Als GPX
  kopieren" in der AppBar des Routen-Details
  (`lib/ui/cardio/route_detail_screen.dart`, neben „Route löschen",
  deaktiviert bei weniger als zwei Shape-Punkten); der GPX-Text geht
  ebenfalls in die Zwischenablage, Rückmeldung per SnackBar. Dieselbe
  Aktion liegt auch im Aktivitäts-Detail (`_DetailScreen` in
  `lib/ui/cardio/cardio_screen.dart`, AppBar-Aktion, deaktiviert ohne
  verwertbaren Track); dort stammen die Punkte aus dem aufgezeichneten
  `trackJson` der Aktivität.
- Nicht kompiliert und nicht ausgeführt (kein Flutter-SDK in dieser
  Umgebung), nur statisch gegen Pull-Format, Drift-Tabellen und
  Bestandsmuster geprüft.

## Undo-SnackBar an zentralen Lösch-Stellen (C4/F15, App, 01.01.2027)

- Umgestellt (reines Soft-Delete, Dialog entfällt, SnackBar mit
  „Rückgängig", 5 s): Tagebuch-Eintrag löschen
  (`diaryEntryLoeschen`/`diaryEntryWiederherstellen` in
  `lib/ui/ernaehrung/ernaehrung_editor.dart`), Cardio-Plan löschen
  (`_planAktionen`/`_planWiederherstellen` in
  `lib/ui/cardio/cardio_screen.dart`) und Verletzung beenden
  (`VerletzungsKarte._beendenMitUndo`, Undo neu als SnackBar ergänzt).
  Undo-Muster überall gleich: deletedAt=null, updatedAt=jetzt,
  synced=false; bei Entitäten mit Tombstone wird dieser per neuem
  Helfer `AppDb.tombstoneEntfernen` (lib/data/db.dart) entfernt, danach
  Push wie beim Löschen. Wiederherstellen-Funktionen:
  `verletzungWiederherstellen` und `supplementWiederherstellen` in
  `lib/state/app_state.dart`. Die bisher wirkungslose
  „Wiederherstellen"-Schaltfläche im Supplement-Dialog (rief erneut
  `supplementLoeschen` auf) nutzt jetzt `supplementWiederherstellen`
  (zusätzlich aktiv=true, weil das Löschen aktiv=false setzt).
- Bewusst nicht umgestellt: Mahlzeiten-, Tages- und
  Trainingsvorlagen (Items werden beim Löschen hart per Drift-Delete
  entfernt, kein reines Soft-Delete), Trainingsplan löschen (Plan,
  Tage und Übungen hart gelöscht), Einheit verwerfen in Session- und
  Guided-Session-Screen (Soft-Delete, aber der Screen wird geschlossen
  und endedAt mitgesetzt – kein sinnvoller Undo-Kontext), Route
  löschen (Server-Delete-Pfad, laut Vorgabe unverändert), Konto
  löschen (C2, bleibt zweistufig), Supplement löschen im Modal-Dialog
  (SnackBar dort nicht zuverlässig sichtbar; Wiederherstellen läuft
  über die Dialog-Schaltfläche).
- Test angepasst: `test/widget/ernaehrung_v2_test.dart` erwartet jetzt
  kein Dialog mehr, prüft Soft-Delete + Tombstone und danach die
  Wiederherstellung per „Rückgängig" (deletedAt=null, Tombstone weg).
- Nicht kompiliert und nicht ausgeführt (kein Flutter-SDK in dieser
  Umgebung), nur statisch gegen Drift-Tabellen und Bestandsmuster
  geprüft.

## Performance der Statistik-Provider (C5/F10, App, 01.01.2027)

- `trainingslastProvider` und `muskelkarteProvider`
  (`lib/state/app_state.dart`) laden nicht mehr die komplette
  `session_sets`-Tabelle: Beide leiten aus dem (geteilten)
  Sessions-Verlauf nur die Sessions im Auswertungsfenster ab
  (Statistik-Zeiträume 7/30/90/365 Tage) und laden deren Sätze per
  `sessionId isIn (...)` in einer Abfrage. `session_sets` trägt kein
  Datum, der Filter läuft daher über die Session-IDs. Die
  Trainingslast rechnet danach wie bisher in
  `trainingslastBerechnen` (gleiches Fenster, gleiche Ausschluss-
  Zählung); die Muskelkarte ersetzt zusätzlich ihre bisherige
  Satz-Abfrage je Session (N+1) durch den einen gefilterten Gesamtzug
  (nur `done`-Sätze) und zählt in der bisherigen Reihenfolge
  (Sessions aufsteigend, Sätze je Session in Abfragereihenfolge).
- Lokales Drift-Schema 7: nur Indizes, keine Datenänderung, bewusst
  ausschließlich per SQL ohne Drift-Annotationen (kein Generator-Lauf
  nötig, `db.g.dart` ist nicht eingecheckt und wird in der CI
  erzeugt). Helfer `_leistungsIndizesAnlegen` in `lib/data/db.dart`
  (`CREATE INDEX IF NOT EXISTS`), aufgerufen in `onCreate` (nach
  `createAll`) und in `onUpgrade` für `from < 7` (als letzter
  Schritt): `idx_session_sets_session_done` auf
  `session_sets (session_id, done)` und
  `idx_workout_sessions_deleted_started` auf
  `workout_sessions (deleted_at, started_at)`.
- Migrationstest ergänzt: Upgrade 6 → 7 legt beide Indizes an und
  erhält Session + Satz; die vier bestehenden Versions-Erwartungen
  stehen jetzt auf 7.
- Push-Schleifen unverändert: Die `synced`-Markierungen sind
  Einzel-Updates mit je eigener Where-Bedingung, kein triviales
  `insertAll`-Batching; das Satz-Lesen je Session im Push bleibt als
  Restpunkt bestehen.
- Nicht kompiliert und nicht ausgeführt (kein Flutter-SDK in dieser
  Umgebung), nur statisch gegen Drift-Tabellen und Bestandsmuster
  geprüft.

## PR-Historie pro Übung und Scheibenrechner im Player (C6, App, 01.01.2027)

- PR-Historie: Es gibt im Bestand keine eigene Übungsdetail-Ansicht;
  die PR-Historie steht deshalb als Karte „PR-Historie pro Übung" in
  der Auswertung (`lib/ui/statistik/pr_historie_karte.dart`, im
  Statistik-Screen unterhalb des Zeitraum-Fensters, weil sie die
  gesamte Historie zeigt). Übungsauswahl per Dropdown; der Verlauf
  nutzt das vorhandene `WerteVerlaufKarte`/`WerteVerlaufDiagramm`
  (fl_chart, keine neue Chart-Library) und zeigt darüber die aktuelle
  Bestleistung („PR: … kg e1RM am …") plus den schwersten Satz; die
  Details-Seite listet PR, schwersten Satz, einbezogene/ausgeschlossene
  Sätze und alle Tageswerte. Datenquelle: `prHistorienProvider`
  (`lib/state/app_state.dart`, Muster wie C5: Sätze aller nicht
  gelöschten Sessions in einer Abfrage über die Session-IDs, Datum aus
  `startedAt` der Session). Die reine Aggregation liegt in
  `lib/core/pr_verlauf.dart` (`prVerlaufBerechnen` /
  `prHistorienBerechnen`): bestes e1RM je lokalem Kalendertag, PR =
  Maximum mit erstem Erreichungsdatum; die e1RM-Formel bleibt
  unverändert `e1RM` (Epley) aus `lib/core/calc.dart` — nur erledigte
  Sätze mit gültigem e1RM zählen, der Rest wird gezählt statt still
  verworfen. Tests: `test/core/pr_verlauf_test.dart` (leer, ein Satz,
  mehrere Tage/Tagesmaximum, PR = Maximum, Ausschlüsse, Gruppierung).
- Scheibenrechner: Reine Logik in `lib/core/scheiben.dart`
  (`scheibenFuer(zielKg, {stangenGewichtKg})` → Scheiben pro Seite,
  erreichtes Gesamtgewicht, Rest, exakt/unter-Stange): Stange 20 kg
  (Standard) oder 15 kg, Scheiben 25/20/15/10/5/2,5/1,25 kg pro Seite,
  greedy von groß nach klein; nicht exakt erreichbare Ziele fallen auf
  das nächstniedrigere auflegbare Gewicht zurück, der Rest wird
  angezeigt. UI: gemeinsamer Dialog `ScheibenDialog`
  (`lib/ui/training/scheiben_dialog.dart`, `VrtxAlertDialog`-Muster,
  Zielgewicht editierbar, Stange per ChoiceChips wählbar). Aufruf über
  die Aktion „Scheiben" in beiden Playern: im klassischen
  Session-Screen je Übungskarte (vorbelegt mit dem ersten eingetragenen
  Gewicht der Übung) und im Guided-Session-Screen unter den
  Satzfeldern (vorbelegt mit dem aktuellen Eingabe- bzw. Zielgewicht).
  Tests: `test/core/scheiben_test.dart` (exakte Treffer inkl.
  Wiederholungen und 15-kg-Stange, Rest-Fälle, nur Stange, unter
  Stangengewicht, Nie-über-Ziel-Eigenschaft).
- Bestandstest angepasst: `test/widget/auswertung_verlauf_test.dart`
  erwartet jetzt drei statt zwei LineCharts auf der Statistik-Seite
  (das PR-Diagramm für die dort angelegte Übung) und prüft den
  Kartentitel mit.
- Nicht kompiliert und nicht ausgeführt (kein Flutter-SDK in dieser
  Umgebung), nur statisch gegen Drift-Tabellen, Provider-Muster und
  Bestandsmuster geprüft.

## Einkaufsliste aus Rezepten (C7, App, 01.01.2027)

- Ausgangslage: Rezepte sind `MealTemplates` mit strukturierten
  Zutaten (`MealTemplateItems`: Name, Gramm bzw. Portionsmenge +
  Einheit) — kein Freitext, daher kein Zutaten-Parsing für Rezepte
  nötig. Einen Ernährungs-Wochenplan gibt es nicht (nur Trainings-
  und Cardio-Pläne); Quelle sind die gewählten Rezepte mit ihren
  hinterlegten Portionen. Tagesvorlagen wurden bewusst nicht als
  Quelle aufgenommen (Erweiterung möglich, gleiche Item-Struktur).
- Core-Logik in `lib/core/einkaufsliste.dart` (rein, ohne Flutter):
  `einkaufslisteAggregieren` fasst Zutaten zusammen — Name
  normalisiert (trim, Kleinschreibung, Leerzeichen), Mengen nur bei
  gleicher normalisierter Einheit summiert; Einheiten werden nur auf
  Synonyme vereinheitlicht („Gramm“ → „g“), nicht umgerechnet
  (1 kg Mehl und 500 g Mehl bleiben zwei Einträge). Einträge ohne
  Menge verschmelzen nur mit Einträgen ohne Menge. Quellen
  (Rezeptnamen) werden je Eintrag gesammelt. `zutatenAusRezept`
  nutzt die vorhandene Skalierung (`skalierenAufPortionen`), Gramm
  gewinnt gegenüber Portionsangaben. `einkaufslisteErweitern`
  übernimmt neue Zutaten in die bestehende Liste, ohne erledigte
  Einträge anzufassen. Tests: `test/core/einkaufsliste_test.dart`
  (Aggregation, Normalisierung, Einheiten-Trennung, Erweitern,
  Rezept-Umwandlung inkl. Skalierung, Parser, JSON-Roundtrip).
- Parsing: Nur die manuelle Eingabe im Einkaufslisten-Screen läuft
  über `parseZutatenZeile` (konservativ: führende oder abschließende
  Menge als Zahl/Dezimalzahl/einfacher Bruch plus bekannte Einheit,
  sonst gilt die ganze Zeile als Name; unbekanntes Wort nach der
  Menge gehört zum Namen). Grenzen: keine Bereiche („2–3 Eier“),
  keine „ca.“-Zusätze, keine Mengen mitten im Namen, keine
  Einheiten-Umrechnung.
- Persistenz-Entscheidung: KEINE neue Drift-Tabelle. Ein Schema-Bump
  erforderte einen Generator-Lauf für `db.g.dart` (wird erst in der
  CI erzeugt) plus Migration und Migrationstest — für eine rein
  lokale, nicht synchronisierte Arbeitsliste unverhältnismäßig.
  Stattdessen JSON in den SharedPreferences (Schlüssel
  `einkaufsliste_v1`), dem bestehenden Settings-Muster folgend
  (vgl. `garmin_profil_vorschlag`); die Drift-Tabelle `Einstellungen`
  wird vom App-Code ohnehin nicht genutzt. Umsetzung:
  `EinkaufslisteNotifier` in `lib/state/einkaufsliste.dart`,
  Serialisierung und tolerantes Lesen in der Core-Datei. Folge: Die
  Liste ist gerätelokal und nicht Teil von Sync oder Backup.
- UI: Neuer Screen `lib/ui/ernaehrung/einkaufsliste_screen.dart`
  (Einstieg über die Schaltfläche „Einkaufsliste“ im Bereich
  „Rezepte und Mahlzeitenvorlagen“, neben „Neues Rezept“):
  Rezepte per Checkbox auswählen und Zutaten übernehmen, Einträge
  abhaken (durchgestrichen), einzeln entfernen, manuell hinzufügen
  (Textfeld mit Zeilen-Parser) und „Erledigte entfernen“.
- Nicht kompiliert und nicht ausgeführt (kein Flutter-SDK in dieser
  Umgebung), nur statisch gegen Drift-Tabellen, Provider-Muster und
  Bestandsmuster geprüft. Bestehende Widget-Tests wurden nicht
  angepasst; der neue Button im Rezepte-Bereich könnte in der CI
  einen Test treffen, der dort exakte Widget-Zahlen erwartet.

## Intervallfasten-Timer (C8, App, 01.01.2027)

- Platzierung: Neue Karte „Intervallfasten“ im Ernährungs-Screen
  (`lib/ui/ernaehrung/fasten_karte.dart`), direkt unter der
  SupplementKarte. Begründung: Fasten ist ein Ernährungsthema, der
  Screen hat mit der SupplementKarte bereits das passende
  Kartenmuster (VrtxAbschnitt + Card), und der Eingriff bleibt auf
  Import + zwei Zeilen im Screen beschränkt. Der Gesundheitsbereich
  zeigt dagegen Körper- und Garmin-Daten; ein lokaler Timer ohne
  Messwerte passt dort schlechter.
- Umfang: Zielauswahl als ChoiceChips (16:8, 18:6, 20:4), Start- und
  Stopp-Schaltfläche, laufende Anzeige mit Startzeit, vergangener
  Zeit (`dauerText` aus core/util.dart), Zielzeit (mit Tageshinweis
  „morgen“, wenn das Fasten über Mitternacht läuft),
  Fortschrittsbalken (Muster aus common.dart: ClipRRect +
  LinearProgressIndicator) und verbleibender Zeit. Bei Erreichen
  des Ziels zeigt die Karte einen Hinweis („Ziel erreicht!“); das
  Fasten läuft danach weiter, bis es beendet wird — vergangene Zeit
  wächst weiter, Fortschritt bleibt bei 1 gekappt. Zielwechsel bei
  laufendem Fasten verschiebt die Zielzeit, der Start bleibt.
- Logik in `lib/core/fasten.dart` (rein, ohne Flutter):
  `fastenStatus(zustand, jetzt)` leitet aus Startzeitpunkt +
  Zielstunden + Jetzt Phase (nicht gestartet / läuft /
  abgeschlossen), Zielzeit, vergangene und verbleibende Zeit sowie
  den Fortschritt (0..1, gekappt) ab; vergangen + verbleibend ergibt
  immer die Zieldauer, ein Start in der Zukunft zählt als gerade
  begonnen. `FastenZustand` (Start + Zielstunden) mit toleranter
  JSON-Serialisierung; unbekannte Zielstunden fallen auf das
  Standardziel 16 zurück. Tests: `test/core/fasten_test.dart`
  (nicht gestartet, laufend, Ziel exakt erreicht, Ziel
  überschritten mit Fortschritt-Kappung, kurz vor dem Ziel, Start
  in der Zukunft, Zielauswahl, JSON-Roundtrip und defekte Inhalte).
- Persistenz-Entscheidung: KEINE neue Drift-Tabelle, kein
  DB-Schema-Eingriff, kein Sync. Wie bei C7 folgt der Timer dem
  SharedPreferences-Muster: ein JSON-String unter dem Schlüssel
  `fasten_v1` (`FastenNotifier` in `lib/state/fasten.dart`, Muster
  des EinkaufslisteNotifier). Gespeichert werden nur Startzeitpunkt
  und Zielstunden; alles andere wird beim Anzeigen neu berechnet,
  deshalb überlebt der Timer einen App-Neustart ohne mitlaufenden
  Zähler. Folge: gerätelokal, nicht Teil von Sync oder Backup.
- Anzeige-Takt: `Timer.periodic` im Sekundenabstand (Muster der Uhr
  im Trainings-Player, session_screen.dart), baut die Karte nur bei
  laufendem Fasten neu und wird im `dispose` abgeräumt.
- Nicht kompiliert und nicht ausgeführt (kein Flutter-SDK in dieser
  Umgebung), nur statisch gegen Provider-, Timer- und Kartenmuster
  des Bestands geprüft. Bestehende Widget-Tests wurden nicht
  angepasst; die neue Karte erscheint zusätzlich im Ernährungs-
  Screen (die vorhandenen Tests scrollen per scrollUntilVisible und
  entladen den Baum am Ende, der periodische Timer wird per dispose
  abgeräumt) — ein CI-Lauf muss das bestätigen. Keine neuen
  Dependencies, keine Benachrichtigung bei Zielerreichung
  (bewusst: nur Hinweis in der Karte, keine Berechtigungs-/
  Planungslogik des Benachrichtigungsdienstes angefasst).

## Android-Manifest-Berechtigungen entschärft (C12/F20, App, 01.01.2027)

- Geprüft und entfernt (beide im Code nachweislich ungenutzt):
  `ACCESS_BACKGROUND_LOCATION` — das Cardio-Tracking läuft als
  Foreground-Service (`AndroidSettings` mit `ForegroundNotificationConfig`;
  `FOREGROUND_SERVICE`/`FOREGROUND_SERVICE_LOCATION` bleiben), Standort wird
  nur während einer laufenden Aufzeichnung gelesen, kein
  Hintergrund-Standortzugriff im Code. `SCHEDULE_EXACT_ALARM` — der
  Benachrichtigungsdienst plant ausdrücklich ungenau
  (`AndroidScheduleMode.inexactAllowWhileIdle`), exakte Alarme werden
  nirgends angefordert.
- Nur Manifest-Eingriff im Android-Overlay
  (`platform-overlays/android/app/src/main/AndroidManifest.xml`), kein
  Dart-Code betroffen.

## i18n-Gerüst mit ARB/l10n (C10, App, 01.01.2027)

- Gerüst angelegt, bewusst KEINE Vollübersetzung: `l10n.yaml`
  (arb-dir `lib/l10n`, Vorlage `app_de.arb`, Ausgabe
  `app_localizations.dart`, `nullable-getter: false`) plus
  `lib/l10n/app_de.arb` und `lib/l10n/app_en.arb` mit je 30 Schlüsseln.
  In der `pubspec.yaml` steht jetzt `flutter: generate: true`;
  `flutter_localizations` (SDK) und `intl` waren bereits vorhanden, die
  Lockfile ändert sich dadurch nicht. Die generierte Datei wird in der
  CI bei `flutter pub get` per `flutter gen-l10n` erzeugt und ist über
  `.gitignore` (`lib/l10n/app_localizations*.dart`) vom Repo
  ausgenommen — keine handgeschriebene generierte Datei im Repo.
- Eingehängt: `lib/main.dart` registriert `AppLocalizations.delegate`
  plus die drei Global-Delegates und `supportedLocales: [de, en]`
  (vorher nur `de` über `GlobalMaterialLocalizations.delegates`).
  Zugriffsmuster wegen `nullable-getter: false` ohne `!`:
  `AppLocalizations.of(context).<schluessel>` bzw. einmalig pro build()
  als `final l10n = AppLocalizations.of(context);`.
- Migriert (30 Schlüssel, rund 40 Verwendungsstellen): die fünf
  Navigationsbeschriftungen der Shell (Rail und Bottom-Bar, inkl.
  Kurzbeschriftung „Essen"), der Tooltip „Einstellungen öffnen"
  (Shell-Rail und `EinstellungenAction`), die drei Tageszeit-Grüße und
  der Namens-Ersatztext auf dem Start-Screen, Abschnitt „Letzte
  Aktivität", im Training die Segmentwahl Kraft/Cardio, die
  Kopf-Titel (Hub und Alt-Screen) und die Buttons „Training
  fortsetzen/starten", „Neue Vorlage", „Plan erzeugen", in der
  Ernährung der Kopf-Titel, „Essen erfassen", die Tagesnavigation
  (Tooltips vorheriger/nächster Tag, „Zu heute springen"), die
  Kopf-Titel von Vital und Statistiken (über die Nav-Schlüssel) sowie
  in den Einstellungen der AppBar-Titel und alle sieben Gruppentitel.
  Englisch ist für genau diese 30 Strings übersetzt, Deutsch bleibt
  wortgleich der Bestandstext.
- Test-Harness angepasst (kritischer Punkt): `pumpMitEinstellungen`
  in `test/widget/test_harness.dart` baut die MaterialApp jetzt mit
  denselben Delegates, `supportedLocales: [de, en]` und festem
  `locale: Locale('de')`. Ohne das feste Locale würde die
  Testumgebung auf en_US auflösen und die deutschen Text-Assertions
  brechen; ohne die Delegates würde `AppLocalizations.of` in den
  migrierten Screens fehlschlagen. Alle Screen-Tests laufen über
  dieses Harness (auch der Integrationstest importiert es); die
  wenigen Tests mit eigener MaterialApp (Akzent-Kreis,
  Schlaf-Übersicht, Dialoge, Werte-Verlauf) bauen keine migrierten
  Screens.
- Ehrliche Bezifferung: Migriert sind 30 zentrale Strings. Hartkodiert
  deutsch verbleiben per grobem grep rund 510 String-Literale an
  typischen Label-Stellen (`Text(`, `titel:`, `label:`, `tooltip:`,
  `beschreibung:`) allein in `lib/ui`, dazu interpolierte Texte,
  Karten-/Dialoginhalte, Fehlermeldungen und Strings in `lib/core`,
  `lib/data` und `lib/services` (Benachrichtigungen, Widget-Dienst,
  Sprachausgabe). Die App ist damit zweisprachig lauffähig, aber
  inhaltlich weiterhin fast vollständig deutsch.
- Vorgehen für den Rest: bereichsweise in Folgepaketen migrieren
  (zuerst gemeinsame Bausteine in `lib/ui/common.dart` und die
  Karten der vier Hauptbereiche, dann Dialoge und Fehlermeldungen,
  zuletzt Services mit eigenem Kontext-Problem: Benachrichtigungs-
  und Widget-Texte laufen ohne BuildContext und brauchen eine
  eigene Übergabe der Locale). Neue Strings ab jetzt nur noch als
  ARB-Schlüssel anlegen. Sprachwahl in den Einstellungen ist nicht
  Teil von C10; die App folgt der Gerätesprache (Fallback Deutsch).
- Verifikation hier nur statisch (kein Flutter-SDK lokal): ARB-Dateien
  als JSON geparst (30 = 30 Schlüssel, deckungsgleich), jede
  Verwendung gegen die Schlüssel geprüft, `git diff --check` sauber.
  `flutter analyze`/`flutter test` laufen in der CI; dort erzeugt
  `flutter pub get` zuerst die Lokalisierung.

## Auth-Lebenszyklus (F6, Server, 01.01.2027)

- Refresh-Tokens in `server/src/refresh-tokens.ts`: Login/Register (alle
  Pfade über `authAntwort`, inkl. Garmin-App-Login) geben zusätzlich ein
  opakes Refresh-Token aus (32 Byte Zufall, 90 Tage gültig). Serverseitig
  wird nur der SHA-256-Hash gespeichert (neue Tabelle `refresh_tokens`).
  `POST /api/auth/refresh` rotiert: Altes Token wird widerrufen, neues
  Paar ausgegeben. Erneutes Vorlegen eines rotierten Tokens gilt als
  Wiederverwendung und widerruft alle Refresh-Tokens des Nutzers.
  `POST /api/auth/logout` widerruft das vorgelegte Token (immer 200,
  kein Existenz-Orakel).
- Access-Laufzeit 7 Tage statt 30 (Konstante `ACCESS_TOKEN_TTL_SEK` in
  `jwt.ts`). Begründung: Die App speichert genau ein Token
  (`lib/state/settings.dart`, Secure Storage) und hat keinen
  Refresh-Flow — weder Refresh-Aufruf noch 401-Erneuerung in
  `lib/data/api.dart`. 24 h würde Tim ohne Erneuerungspfad ausloggen;
  7 Tage ist der Kompromiss, bis die App den bereitgestellten
  Refresh-Endpunkt nutzt (dann auf 24 h oder weniger senken). Die App
  ignoriert das neue Feld `refreshToken` in der Login-Antwort.
- Token-Version: Neue Spalte `users.token_version` (Default 0), als
  Claim `tv` im Access-Token eingebettet und in der zentralen
  Auth-Middleware (`server.ts`) bei jeder Anfrage gegen die DB geprüft.
  `tokenVersionErhoehen` (auth.ts) wird beim Passwortwechsel
  (`POST /api/auth/passwort`) genutzt: Version +1, alle Refresh-Tokens
  widerrufen, Antwort enthält ein frisches Token-Paar für die laufende
  Sitzung. Bestandstokens ohne `tv`-Claim zählen als Version 0 und
  bleiben bis zu ihrem Ablauf gültig.
- Getrennter Encryption-Key: Neue Env `ENCRYPTION_KEY` (optional).
  Gesetzt → Neu-Verschlüsselung der Garmin-Tokens mit daraus
  abgeleitetem Schlüssel (Base64 mit exakt 32 Byte wird direkt genutzt,
  sonst SHA-256); Entschlüsselung versucht zuerst den neuen Schlüssel
  und fällt bei GCM-Auth-Fehler auf die bisherige Ableitung aus
  JWT_SECRET zurück — Bestandswerte bleiben lesbar. Ohne ENCRYPTION_KEY
  exakt das bisherige Verhalten. Alle Lese-/Schreibpfade
  (garmin-store, server, timer, garmin-write) reichen den Key durch.
- JWT_SECRET-Mindestlänge 32 Zeichen wird in `liesKonfig` hart erzwungen
  (Startabbruch mit klarer Meldung; produktives Secret hat 64 Zeichen).
  Dokumentiert in `deploy/.env.beispiel` und SELFHOSTING.md.
- Migration Schema 6 → 7, rein additiv: `users.token_version` plus
  Tabelle `refresh_tokens` mit Index. Bestandsdaten (Konten, Tokens,
  verschlüsselte Garmin-Tokens) bleiben unverändert gültig; kein
  Datenverlust, kein Zwangs-Logout beim Deploy.
- Tests: `server/test/auth-lebenszyklus.test.ts` (Refresh-Flow inkl.
  Rotation und Reuse-Widerruf, Logout, Access-TTL 7 Tage,
  Token-Version über den Passwortwechsel, Krypto-Fallback mit
  Alt-verschlüsseltem Wert, Garmin-Store mit ENCRYPTION_KEY,
  Config-Mindestlänge) plus neuer Migrationsfall 6 → 7.

## Konto-Lebenszyklus (Paket 5, Server, 01.01.2027)

- Konto löschen: `DELETE /api/konto` (auth.ts, Gegenstück zum Export
  `GET /api/konto/export` aus F4). Auth per JWT plus Passwort-
  Bestätigung im Body (`{passwort}`) sind Pflicht: fehlendes Passwort
  → 400, falsches → 401, jeweils ohne jede Löschung. Konten ohne
  eigenes Passwort (reiner Garmin-Login) können sich nicht bestätigen
  (→ 401) und müssen zuerst über `POST /api/auth/passwort` ein
  VRTX-Passwort setzen. Bei Erfolg löscht `kontoDatenLoeschen` in
  einer Transaktion alle nutzerbezogenen Daten: Kindtabellen ohne
  eigene `user_id` (Sätze, Vorlagen-Übungen/-Items) zuerst, danach
  alle `user_id`-Tabellen (u. a. Sessions, Ernährung, Vorlagen,
  Körper, Garmin-Tokens und Garmin-Daten, Refresh-Tokens,
  Tombstones) und zuletzt die Nutzerzeile. Alle FKs in db.ts tragen
  zusätzlich ON DELETE CASCADE; die explizite Liste bleibt die
  geprüfte Wahrheit. Danach ist kein Login mehr möglich und alte
  Access-/Refresh-Tokens sind ungültig.
- Passwort ändern gehärtet: `POST /api/auth/passwort` prüfte bisher
  das alte Passwort nicht — ein gestohlenes Access-Token hätte zur
  Kontoübernahme gereicht. Jetzt ist bei Konten mit gesetztem
  Passwort das Feld `aktuellesPasswort` Pflicht und wird per bcrypt
  geprüft (falsch/fehlend → 401, Hash und Token-Version bleiben
  unverändert). Konten ohne Passwort (reiner Garmin-Login) setzen
  weiterhin ihr erstes Passwort ohne Alt-Prüfung. Token-Version-
  Erhöhung und Refresh-Widerruf (F6) bleiben unverändert. Die App
  (`lib/data/api.dart`, `passwortSetzen`) sendet `aktuellesPasswort`
  noch nicht mit — App-seitiger Folgeschritt, bis dahin schlägt ein
  Passwortwechsel in der App für Passwort-Konten mit 401 fehl statt
  still unsicher zu gelingen.
- Passwort-Reset: bewusst NICHT umgesetzt. Der Server hat keinen
  Mailversand, also gibt es keinen sicheren Kanal für ein
  Reset-Token; ein Endpunkt ohne Token-Prüfung wäre ein offenes
  Kontoübernahme-Loch und wurde nicht gebaut. Bis ein Mailversand
  existiert, ist ein Reset nur per direktem DB-/Admin-Zugriff auf
  dem NAS möglich: neuen bcrypt-Hash in `users.passwort_hash`
  setzen und `users.token_version` erhöhen (entwertet alle
  Access-Tokens); Refresh-Tokens zusätzlich in `refresh_tokens`
  auf `widerrufen = true` setzen.
- Tests: `server/test/konto-lebenszyklus.test.ts` (Löschung ohne
  Auth/falschem/fehlendem Passwort löscht nichts; korrekte Löschung
  entfernt Nutzerzeile, Datentabelle, Kindzeilen, Garmin-Tokens,
  Refresh-Tokens und Tombstones und lässt fremde Nutzerdaten
  unberührt; Login und alte Tokens danach 401; Alt-Passwort-Pflicht
  beim Wechsel inkl. Nachweis, dass bei Ablehnung nichts wechselt).
  Fake-DB um die Lösch-SQL-Muster erweitert. F6-Test zum
  Passwortwechsel sendet jetzt das aktuelle Passwort mit
  (Assertionen unverändert).

## Vision-Limits und Login-Timing (F12/F13, Server, 01.01.2027)

- F12: `POST /api/ernaehrung/foto` und `POST /api/vision/kfa` haben ein
  eigenes, engeres Rate-Limit von 10/min (zusätzlich zum allgemeinen
  Schreib-Limit von 240/min) — doppelt gezählt pro IP UND pro Nutzer
  (userId aus der Auth-Middleware). Umgesetzt über den bestehenden
  `rateLimit`-Helfer in `server.ts`, der dafür einen optionalen
  Schlüssel-Parameter bekam (Standard: IP); beide Vision-Routen teilen
  sich dieselben zwei Zähler, damit das Kostenbudget nicht durch
  Routenwechsel verdoppelt wird. Überschreitung → 429 wie im Bestand.
- F13: Der Login führt jetzt immer einen bcrypt-Vergleich aus
  (`passwortVergleichen` in `auth.ts`): Bei unbekannter E-Mail oder
  fehlendem Hash läuft der Vergleich gegen die Konstante
  `DUMMY_PASSWORT_HASH` (gültiger bcrypt-Hash, Kostenfaktor 10 wie
  echte Hashes, Klartext eine nirgends gespeicherte Zufallszeichenkette).
  Unbekannte E-Mail und falsches Passwort antworten identisch
  (401, „E-Mail oder Passwort ist falsch.“). Der Garmin-Sonderfall
  (Konto ohne Passwort-Hash → 409 `nur_garmin`) bleibt, sein Timing ist
  durch den Dummy-Vergleich angeglichen.
- Registrierung: Das 409 bei bereits registrierter E-Mail bleibt
  bewusst bestehen (Begründung auch als Kommentar in `auth.ts`): Die
  App zeigt die Server-Fehlermeldung direkt an und erwartet bei Erfolg
  eine Token-Antwort (`authAntwortUebernehmen` in
  `lib/ui/auth/anmeldung_screen.dart`); eine neutrale Antwort ohne
  Token würde diesen Ablauf brechen. Timing-seitig berechnet die
  Registrierung den bcrypt-Hash vor dem Insert, sodass der
  Konflikt-Pfad dieselbe teure Operation durchläuft — der Hauptgewinn
  von F13 liegt im Login.
- Tests: `server/test/haertung-f12-f13.test.ts` (IP-Limit greift nach
  10/min mit 429, KFA-Route teilt das Budget, andere Routen unberührt;
  Nutzer-Limit greift auch von neuer IP, fremder Nutzer unberührt;
  Login-Antworten bei unbekannter E-Mail/falschem Passwort identisch;
  Dummy-Hash-Format/Kosten und Vergleichsverhalten über den Export).

## Durchklick-Smoketest auf dem Emulator (CI, 01.01.2027)

- Der Android-Smoketest (`.github/workflows/android-smoke.yml`) fährt nach
  dem bisherigen Lebenscheck (Release-APK, 30 Sekunden am Leben, kein
  FATAL EXCEPTION) zusätzlich einen echten Durchklick-Test per
  `flutter drive` auf demselben Emulator. Der Job ist nur grün, wenn
  beide Teile bestehen (`status.txt` und `drive-status.txt` jeweils OK).
- `integration_test/smoke_durchklick_test.dart` startet die echte
  `VrtxApp` mit In-Memory-Datenbank und Mock-HTTP-Client (Antwort `{}`
  mit Status 200, keine `server_url` konfiguriert) und klickt
  deterministisch durch: Onboarding komplett bis zur AppShell, Tab
  Training, Tab Ernährung mit Hinzufügen-Flow der ersten
  Mahlzeit-Sektion (BottomSheet `erfassen_mahlzeit_sheet` →
  „Suchen oder manuell“ → `HinzufuegenScreen`), Training → Cardio →
  Aktivitäts-Kachel → `TrackingScreen` (nur geöffnet, kein GPS-Fix). Die
  Einstellungen-Prüfung (Gruppe „konto“ bis zum Button
  `settings_daten_wiederherstellen`) läuft in einem zweiten Szenario im
  Konto-Modus, weil dieser Button nur bei einem Konto existiert; im
  Lokal-Modus zeigt die Konto-Gruppe nur einen Lokale-Nutzung-Hinweis.
  Jede Station wird per Finder
  verifiziert, gewartet wird über Pump-Schleifen statt fester Sleeps.
- Der Driver `test_driver/integration_test.dart` schreibt acht
  Screenshots (`01-onboarding-start`, `02-start`, `03-training`,
  `04-ernaehrung`, `05-hinzufuegen`, `06-cardio-tracking`,
  `07-einstellungen`, `08-einstellungen-konto`) nach `screenshots/`;
  sie liegen zusammen mit `logcat.txt`, `screen.png`, `status.txt`,
  `drive-log.txt` und `drive-status.txt` 14 Tage im Artefakt
  `smoke-ergebnis`. Job-Timeout dafür auf 75 Minuten erhöht.
- Keine neuen pub-Abhängigkeiten: `integration_test` war bereits
  dev_dependency, `pubspec.lock` bleibt unverändert. Der Test ersetzt
  keinen physischen Gerätetest und keine echte Server-/Kamera-Prüfung.

## Phase 2 (Pakete 2.2–2.5, Branch feature/phase2, 01.01.2027)

Umgesetzt auf dem Stand von GitHub-main e05596e (Release 2.2.0 + Strava
PR #17 + Smoketest PR #18). Kein Versions-Bump, kein Release, kein
NAS-Deploy in dieser Phase — das macht die Koordination nach der
Merge-Kontrolle (Ziel: v2.3.0).

### Paket 2.2: Health Connect (C9)

- `health`-Plugin 14.0.0 in pubspec/Lockdatei; Android-Overlay mit den
  Health-Connect-Lese-Permissions (Schritte, Schlaf, Herzfrequenz,
  Ruhepuls, Gewicht), `<queries>` auf Health Connect,
  Rationale-Intent-Filter an der MainActivity und
  ViewPermissionUsageActivity-Alias.
- Plugin hinter der Abstraktion `HealthConnectQuelle`
  (`lib/data/health_connect.dart`) gekapselt; Aggregation und
  Merge-Regel als reine Logik in `lib/core/health_connect.dart`:
  Garmin bleibt führend, Health Connect füllt nur Felder, die für den
  Tag NULL sind; Provenienz (gefüllte Felder + Zeitstempel) steht je Tag
  in `HealthDays.syncStatusJson` unter `healthConnect`. Gewicht geht nur
  in KoerperLogs-Tage ohne Gewicht (Wasser bleibt erhalten).
- Sync-Dienst (`lib/state/health_connect.dart`) läuft beim
  Gesundheits-Sync und beim App-Start mit; dazu Eintrag in den
  Einstellungen (Gruppe „Garmin und Datenquellen") mit Status,
  Berechtigungs-Anfrage und „Jetzt synchronisieren". Ohne Berechtigung
  oder ohne Health Connect auf dem Gerät: stiller No-op.
- **Nicht gerätegetestet:** Weder Emulator- noch Hardware-Lauf mit
  echtem Health Connect; verifiziert sind nur Unit-/Widget-Tests mit
  Fake-Quelle (Aggregation, Merge, Dienst, Einstellungen-Karte).

### Paket 2.3: Export/Backup vervollständigen

- `share_plus` 13.3.1; neuer Teilen-Dienst (`lib/services/teilen.dart`).
  Lokales Backup, Server-Konto-Export und beide GPX-Exporte (Aktivität
  und Route) teilen jetzt primär als Datei über das System-Menü; die
  Zwischenablage bleibt Fallback.
- Backup-Format Version 2: zusätzlich Trainingspläne
  (WorkoutPlans/PlanDays/PlanExercises), Übungsbibliothek (Exercises)
  und Einstellungen-Tabelle. Import akzeptiert Version 1 UND 2
  (Bestands-Backups und Server-Konto-Export v1 bleiben einspielbar);
  die Zusatzgruppen spielt ein eigener additiver Pfad in
  `backup_sync.dart` ein (F7-artig: strikt neueres `updated_at`
  gewinnt, lokale Löschungen bleiben, Plan-Kindzeilen werden bei
  Übernahme ersetzt, Übungs-Verweise lösen über die Backup-IDs auf).
- Sensible Einstellungen-Schlüssel (Token/Passwort/Secret/JWT/
  Credential/Api-Key) werden weder exportiert noch importiert.
  Hinweis: Die Einstellungen-Tabelle der lokalen DB führt keine
  Zeitstempel; ihr Import ist deshalb schlüssel-additiv.

### Paket 2.4: GPS-Draft-Persistenz (F8a) + Push-Batching (F10-Rest)

- Neue Drift-Tabelle `tracking_drafts`, App-Schema 7 → 8 (additiv,
  Migration getestet). Der Tracking-Screen schreibt den laufenden
  Stand gedrosselt fort (alle 10 s oder 20 Punkte, zusätzlich bei
  Pause und beim Schließen) und bietet einen offenen Draft beim
  Öffnen per Dialog zum Wiederherstellen (Pausenmodus; die
  wiederhergestellten Punkte bilden ein geschlossenes Segment) oder
  Verwerfen an. Reguläres Speichern/Verwerfen löscht den Draft.
- Push-Batching: **Befund ohne Code-Änderung.** Alle Push-Pfade in
  `app_state.dart` (jetzt `push_sync.dart`) senden bereits genau einen
  Batch-Request pro Entitätsgruppe mit allen unsynchronisierten
  Zeilen als Liste/Map; die verbleibenden Schleifen schreiben nur
  lokale `synced`-Flags. Ein zusätzlicher Batch-Pfad würde die
  Semantik nicht verbessern und wurde nicht erzwungen. Serverseitig
  war keine Änderung nötig.

### Paket 2.5: app_state.dart-Split (C11) + i18n

- `lib/state/app_state.dart` von 1464 auf 222 Zeilen geschnitten, in
  drei Schnitten mit je eigenem Commit und Gate (Analyze 0/0 + Tests):
  `koerper_state.dart` (Supplements, Umfänge, Verletzungen,
  Muskelkarte, Momentum), `push_sync.dart` (gesamter Push-Sync),
  `training_state.dart` (Pläne, Sessions, Last/PR, Bibliothek,
  Vorlagen). `app_state.dart` re-exportiert alle drei Dateien; keine
  öffentliche API geändert, kein Verhaltensumbau.
- i18n: ARB-Bestand von 43 auf 75 Keys (de+en). Neu migriert:
  Health-Connect-Karte (Paket 2.2, 9 Keys) sowie vollständig die
  Karten Gewichtsverlauf, Trainingslast und PR-Historie (23 Keys).
  Geschätzt bleiben damit ~465 von ~540 Strings hartkodiert; der
  nächste sinnvolle Block sind die übrigen Statistik-/Gesundheits-
  Karten und die WerteVerlauf-Karte.

### Verifikation Phase 2 (lokal)

- Flutter 3.50.4/Dart 3.14.4 (CI-Version): `flutter analyze
  --no-fatal-infos` 0 Errors/0 Warnings; `flutter test` vollständig
  grün (Endstand siehe PR). Server unverändert (kein Server-Code in
  Phase 2 angefasst), `npm test`/`tsc` daher ohne Befund übernommen.

## Umgesetzt

- Zentraler Einstieg mit Garmin-Login und MFA sowie VRTX-Registrierung,
  VRTX-Login und rein lokaler Nutzung.
- Fünfstufiges Onboarding, personalisiertes Profil, Kalorienziel und
  identitätsspezifische lokale Datenbanken.
- Trainingsbibliothek, wiederverwendbare Vorlagen, regelbasierter Plangenerator,
  persistent angelegte Trainingseinheiten, Resume über die aktive
  Trainingsleiste und unmittelbares Speichern offener Satzänderungen.
- Adaptive, regelbasierte Empfehlungen nach Training mit Schlaf, Muskelkater,
  Schmerzen und Satzleistung einschließlich Progressive Overload und Deload.
- Ernährungstagebuch mit zentraler Erfassung, deterministischem Mengenparser,
  Bearbeiten, Verschieben, Löschen, Mikro-Nährstoffen, Portionen, Mahlzeiten-
  und Tagesvorlagen einschließlich Synchronisation.
- Reale dateibasierte Drift-Migrationen bis zum lokalen Schema 5 sowie additive
  Postgres-Migrationen bis Version 5 mit Update-, Delete- und Tombstone-Sync.
- Garmin-Sync mit Endpunktberichten, inkrementeller Historie, begrenzten
  Aktivitätsdetails und bestandsschonender Persistenz. Technischer Abbruch,
  fachlicher Teilausfall und vollständiger Erfolg werden getrennt angezeigt.
- Garmin-Status und Aktivitätskarten mit Herzfrequenz und gefilterten Details;
  bestehende Werte bleiben bei Teilausfällen sichtbar.
- Dark-Lab-Farbsystem mit Graphit und Voltgrün #C7F464 sowie responsiver
  Navigation und aktiver Trainingsleiste.
- Zusammenhängende Hantel als App-, Launcher-, Splash-, Windows- und
  Benachrichtigungssymbol. Die kompakte Variante verwendet fünf überlappende
  Formen mit niedrigeren äußeren und höheren inneren Scheiben. Generator-Tests
  prüfen die sichtbare Höhenstaffelung bei 16, 24, 32 und 48 Pixeln. Adaptive
  Icons bleiben innerhalb der Safe Zone.
- Die Benachrichtigungsressource ic_stat_vrtx bleibt durch eine Keep-Regel im
  Release erhalten. Der Android-Workflow prüft ihre Registrierung in APK und AAB.
- Unbekannte Cardio-Arten verwenden das neutrale Symbol Icons.more_horiz statt
  einer fachlich falschen Sportart. Der Windows-Setup verwendet die App-ICO.

## Release 1.2.0: Garmin-Profilvorschlag und MFA-Hinweis

- Nach dem Garmin-Login liefert ein authentifizierter Endpunkt einen validierten
  Namen und die späteste plausible Einzel-Wiegung. Namenspriorität und
  Gramm-zu-kg-Mapping sind serverseitig getestet.
- Das Onboarding zeigt vorhandene Werte als editierbare Vorschläge mit Herkunft
  und Wiegedatum. Größe, Lebensalter, Geschlecht, Trainingsziel, Erfahrung und
  Trainingstage werden nicht aus untypisierten Garmin-Feldern geraten.
- Fehlende Angaben bleiben Pflichtfelder. Vorschau-Fehler und Teilausfälle
  verwerfen weder Login noch vorhandene Werte.
- Ein additiver Snapshot unter `lokal_profil_snapshot` erhält Lokalprofil,
  Onboarding-Status und lokale Datenbankdatei über Kontowechsel und Neustart.
  Die Settings-Version bleibt aus Migrationsgründen bei 2.
- Der MFA-Schritt zeigt den von Garmin beziehungsweise der Garmin-Bibliothek
  gemeldeten Übertragungsweg. Bei E-Mail nennt er die hinterlegte Adresse und
  das Postfach; SMS und Authenticator erhalten eigene Texte.
- Bei alten oder unvollständigen API-Antworten erscheint ein neutraler
  Fallback ohne geratenen Kanal. Die Logik gilt bei der Anmeldung und beim
  Verknüpfen in den Einstellungen einschließlich aller Reset-Pfade.

## Verifikation von Release 1.2.0 am 27.12.2026

- Frische isolierte Quelle: 323 Dateien hash-verifiziert. Flutter-Lockfile,
  BuildRunner mit 118 Ausgaben und Analyse erfolgreich. Die Analyse meldet keine
  Errors oder Warnings, aber 37 Deprecation-Infos.
- Flutter: 102 von 102 normalen Tests bestanden, einschließlich des Versions-Regressionstests und der beiden
  Identitäts-Regressionstests für Lokalprofil und Kontowechsel sowie der
  MFA-Hinweis- und Reset-Tests.
- Visuelle Suite: 112 von 112 Tests ohne Update-Modus bestanden. Alle 164
  Golden-Hashes blieben vor und nach dem Lauf identisch.
- Backend: frisches `npm ci`, TypeScript-Check, Build und 56 von 56 Tests
  erfolgreich. `npm audit` meldet 0 Schwachstellen.
- Die Profilvorschau wurde in zwei echten Sichtprüfungsrunden mit 17 beziehungsweise
  sechs geöffneten Bildern geprüft. Für den MFA-Hinweis folgten zwei weitere
  Runden mit jeweils zehn tatsächlich geöffneten Bildern. Bei 320 px sind das
  letzte Ziel und der vollständige E-Mail-Hinweis ohne Überdeckung sichtbar.
- Actionlint, `git diff --check` und `npm audit` erfolgreich. Gitleaks findet im
  pristinen Quellstand und im isolierten gebauten Stand keine Geheimnisse. Die
  zwei Treffer im kanonischen Gesamtordner betreffen nur die lokale, ignorierte,
  nicht versionierte `android/key.properties` mit Modus 600. Der rohe Bericht
  wurde gelöscht; die Datei selbst blieb unverändert.
- Der Profilauftrag hat sieben nummerierte Prüfiterationen in seiner separaten
  Evidence-Ablage. Der MFA-Auftrag verwendet eine eigene nummerierte
  Prüfiteration und einen frischen Finallauf ohne Update-Modus; beide Stände
  und ihre Nachweise werden nicht vermischt.

## Release-Verifikation 1.1.2 am 27.12.2026

- Flutter 3.50.4: flutter analyze --no-fatal-infos ohne Errors oder Warnings;
  35 Info-Befunde deprecated_member_use (Material-Import und
  GlobalMaterialLocalizations).
- Flutter: 83 von 83 Tests bestanden, einschließlich der Cardio-Regression.
- Backend: TypeScript-Check und Build erfolgreich, 50 von 50 Tests bestanden.
- Visuelle Suite: 72 von 72 Tests bestanden. Im Wiederholungslauf blieben alle
  88 Golden-Dateien hash-identisch. Gegenüber dem Ausgangsstand änderten sich
  ausschließlich die acht erwarteten Cardio-Goldens aus 1.1.1.
- Generator-Selbsttests und Idempotenz bestanden. Die sichtbaren Höhenstaffeln
  betragen innen/aussen 4/2 px bei 16, 8/4 px bei 24, 10/6 px bei 32 und 14/8 px
  bei 48 Pixeln. Die Safe-Zone-Maxima liegen bei 305,96 für die Standardform und
  326,73 für die Kompaktform bei einer Grenze von 338.
- Android: Signierte Release-APK und App Bundle 1.1.2+112 in einer isolierten
  Kopie erzeugt. APK-v2-Signatur, AAB-Signatur, Paketmetadaten, Zipalign und
  16-KB-Ausrichtung sind statisch geprüft. ic_stat_vrtx ist erreichbar und in
  APK und AAB registriert.
- Das tatsächliche lokale APK besteht den Pixelvergleich für 20 Launcher-,
  Foreground-, Splash- und Benachrichtigungsgrafiken auf drei Hintergründen.
  Das AAB enthält fünf pixelgleiche Benachrichtigungsgrafiken. Der Kontaktabzug
  des APK wurde in vergrößerter und nativer Rastergröße direkt sichtgeprüft.
- APK und AAB enthalten 88 Glyphen; alle 76 aktiven Referenzsymbole sind
  vorhanden. more_horiz ist enthalten, sports_handball entfernt. Die nicht
  geroutete TrainingScreen und ihre history_outlined-Referenz bleiben unverändert.
- Android-Emulator mit der Release-Smoke-APK: NOTIFICATION_SMOKE_OK. Die
  Benachrichtigung „VRTX Test“ erscheint mit Kanal vrtx_sonst und der Ressource
  drawable/ic_stat_vrtx. Statusleiste und Benachrichtigungszentrale wurden nach
  dem ausdrücklichen Öffnen der Zentrale wirklich sichtgeprüft. Kein FATAL
  EXCEPTION.
- Actionlint und git diff --check ohne Befund. Gitleaks ohne Befund für 245
  VRTX-Working-Tree-Dateien und die gesamte Git-Historie.

## Installation und Update-Grenze

- Die APK ist für eine direkte Android-Installation vorgesehen. Eine
  Play-Store-Veröffentlichung ist nicht Bestandteil des Releases.
- Ein Update setzt unter Android dieselbe Signatur voraus. Frühere Debug-Builds
  oder anders signierte Bestandsbuilds können nicht direkt überschrieben werden.
  Vor einer erforderlichen Deinstallation müssen lokale Daten gesondert
  gesichert werden, weil kein automatischer Export Teil dieses Releases ist.

## Offene Punkte

- Installation und nativer Laufzeittest auf Tims physischem Android-Gerät,
  einschließlich des Updatepfads ab gleich signierten Builds.
- Echte Android-Benachrichtigung auf physischer Hardware.
- Nativer Windows-Laufzeittest für portables ZIP und Setup auf physischer Hardware.
- Echter Garmin-Livetest und fachliche Abnahme mit freiwilliger Anmeldung durch Tim.
- Formale Kontrast-, Fokus- und Tastaturprüfung sowie echte Netzwerkwiederholung.
- Die visuelle Suite und der native Emulator-Barcode-Test ersetzen nicht die
  oben genannten physischen Geräte-, Benachrichtigungs- und Livetests.
- Fachlich weiterhin offen: Strava-Export, vollständiger mehrgeräteübergreifender
  Pull und Konfliktlösung, Play-Store-Freigabe und Apple-Plattform.
