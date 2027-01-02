# Changelog

Alle nennenswerten Änderungen an diesem Projekt werden hier dokumentiert.
Format nach Keep a Changelog, Versionierung nach SemVer.

## [Unreleased]

## 2.5.1 - 2027-01-02

### Behoben
- Kalorien-Split rechnet sich jetzt immer: Aktiv und Passiv kommen aus
  einem Quellen-Block, Passiv = Gesamt − Aktiv (vorher standen auf
  Ernährung 42 + 1.043 neben einer Gesamtzahl von 1.924).
- Datenstand der Kalorienanzeige wird nie mehr in der Zukunft angezeigt
  (vorher z. B. 22:59 am Nachmittag).
- Ernährung: Makro-Werte erscheinen nur noch einmal.
- Garmin-Verlauf: Die Sync-Meldung zeigt jetzt den echten Server-Bestand
  (alle Tage mit ältestem Datum); die App lädt einmalig automatisch bis zu
  365 Tage Verlauf nach.

### Hinweis
- **Noch nicht gerätegetestet**; Server wird mit dieser Version aktualisiert.

## [2.5.0] - 02.01.2027

### Behoben
- Kalorien-Chaos (Geräte-Test-Befund v2.4.2): Die App zeigte fünf
  verschiedene kcal-Zahlen, keine stimmte (Start/Ernährung „2.343 kcal
  Garmin", Vital „2.343 kcal Health Connect", Split 42 + 1.043 ≠ 2.343).
  Ursache: Die Health-Connect-Aggregation summierte alle
  TOTAL_CALORIES_BURNED-Sätze quellenübergreifend — Garmin Connect und
  Google Fit schreiben denselben Tag beide in Health Connect
  (1.069 + ~1.274 = 2.343) — und der Split wurde feldweise aus zwei
  Quellen gemischt. Neu: Aggregation je Schreiber, Gesamt/Aktiv/Passiv
  kommen als Block aus EINER Quelle (fehlende Werte arithmetisch
  abgeleitet), Block-Provenienz (Schreiber + Datenstand) wird
  gespeichert, und ein Resolver zeigt auf Start, Ernährung und Vital
  dieselbe Zahl — auch für gemischt gespeicherte Altbestände. Der
  angezeigte Datenstand ist jetzt der echte Zeitpunkt der kcal-Quelle
  (vorher wurde ein Garmin-Feld angezeigt, das HC-Schreibvorgänge nie
  aktualisieren).
- Roter Fehlerbalken beim Neuladen: Transiente Ladefehler lösen kein
  Banner mehr aus — Retry mit Backoff in den sichtbaren Lade-Pfaden,
  Vital-Reload zeigt einen Endfehler nur noch als dezente
  Hinweis-Karte (statt rotem Band), die bei Erfolg verschwindet.

### Geändert
- kcal-Anzeige neu: Ring-Karte auf Start und Ernährung mit der
  Gesamtzahl, Aktiv/Passiv-Split, Quellen- und Datenstand-Zeile sowie
  drei Makro-Balken (Eiweiß/Kohlenhydrate/Fett). Auf den kcal-Karten
  stehen keine Budget-Zahlen mehr (kein Zielbudget, keine Basis, kein
  „noch übrig") — das Budget bleibt Berechnungsgrundlage im
  Hintergrund, die Makro-Balken zeigen das Ziel nur als Balken-Skala.
- Startseite: Die manuelle „Tagesform erfassen"-Karte ist durch die
  automatische Garmin-Readiness-Karte ersetzt (Readiness-Wert mit
  Schlafscore, Schlafdauer, HRV, Body Battery und Stress). Der
  manuelle Tagesform-Check bleibt im Hintergrund bestehen und fließt
  unverändert in den Cardio-Plan-Editor ein.
- Aktualität: Beim Öffnen von Start, Ernährung und Vital lädt die App
  jetzt still frische Daten (Health Connect lokal + Server,
  2-Minuten-Taktung) statt nur beim App-Start.

### Hinweis
- **Noch nicht auf einem echten Gerät getestet** — verifiziert über
  die volle Test-Suite (Flutter 482/482 grün, analyze ohne Fehler und
  Warnungen). Geräte-Test: eine kcal-Zahl auf allen drei Screens +
  Vergleich mit Uhr/Google Fit, Ring + Makros ansehen,
  Readiness-Karte prüfen, Neuladen ohne roten Balken.
- App-only-Release, kein Server-Change (Server bleibt 2.4.2).

## [2.4.2] - 02.01.2027

### Behoben
- Garmin-Sync (Geräte-Test-Befund v2.4.1): Der Server holt jetzt
  heute UND gestern bei jedem Sync immer final von Garmin — die
  bisherige Freshness-Regel übersprang auch gestern bis zu 24 Stunden
  und lieferte endgültige Schlaf-/Tageswerte zu spät. Die Regel steht
  als testbarer Helper (garmin-sync-fenster.ts) im Server.
- Sync-Meldung ehrlich: Statt „frische Tage übersprungen" nennt die
  Kurzmeldung jetzt neu geholte Tage, bereits aktuelle Tage und den
  Server-Bestand („Auf dem Server liegen N Tage vor."). Die
  übersprungenen Tage waren serverseitig vollständig — es fehlte
  keine Historie, die alte Meldung las sich nur wie Datenverlust.
- Vital-Screen: Ein einmaliger transienter Fehler beim Laden des
  heutigen Serverstands wurde zum Dauerbanner („Der heutige
  Serverstand konnte nicht geladen werden"). Der Heute-Fehler steht
  jetzt in einem eigenen State (heuteServerFehlerProvider, mit
  Fehlergrund), wird bei Erfolg gelöscht, und der Vital-Screen lädt
  den Heute-Stand bei jedem Öffnen neu — kein Dauerbanner mehr.

### Hinweis
- **Noch nicht auf einem echten Gerät getestet** — verifiziert über
  die volle Test-Suite (Server 155/155, Flutter 463/463 grün),
  Analyzer (0 Fehler / 0 Warnungen) sowie Main-CI und
  Android-Smoketest auf GitHub zum Merge-Stand. Der Geräte-Test auf
  dem Pixel (siehe Release-Notes zu v2.4.2) steht noch aus.
- Server-Release: Der Server wird mit Version 2.4.2 auf dem NAS
  deployed (vorher 2.3.2); Ping muss nach dem Deploy 2.4.2 zeigen.


## [2.4.1] - 02.01.2027

### Behoben
- Health Connect (Geräte-Test-Befunde v2.4.0): Das Overlay-Manifest
  deklariert jetzt alle angefragten READ_*-Berechtigungen (11 neue:
  Distanz, Kalorien gesamt/aktiv/basal, Etagen, SpO2, Atemfrequenz,
  HRV, VO2max, Körperfett, Workouts). Der Berechtigungs-Dialog zeigt
  damit alle Typen an und das Lesen wird nicht mehr per
  SecurityException verweigert; ein automatischer Manifest-Test
  sichert die Liste gegen die angefragten Typen ab.
- Health Connect: Das Lesen erfolgt jetzt typweise und tolerant —
  ein im Dialog abgewählter oder geräteseitig fehlender Typ lässt
  nicht mehr den gesamten Sync fehlschlagen; ein Fehler wird nur
  noch gemeldet, wenn gar keine Werte gelesen werden konnten.
- Abmelden: Der App-State wird jetzt zuerst auf „abgemeldet“ gesetzt
  und die Persistenz danach best effort ausgeführt. Ein
  Secure-Storage-Fehler auf dem Gerät blockiert die Abmeldung nicht
  mehr; die App landet sofort auf dem Anmeldescreen
  (Regressionstest mit werfendem Secure-Storage-Mock).

### Hinweis
- **Noch nicht auf einem echten Gerät getestet** — verifiziert über
  die volle Test-Suite (459/459 grün), Analyzer (0 Fehler /
  0 Warnungen) sowie Main-CI und Android-Smoketest auf GitHub zum
  Merge-Stand. Der erneute Geräte-Test auf dem Pixel (siehe
  Release-Notes zu v2.4.1) steht noch aus.
- Nur App-Release: Der Server bleibt unverändert auf Version 2.3.2,
  kein NAS-Deploy.

## [2.4.0] - 02.01.2027

### Geändert
- Health-Connect-Hybrid: Health Connect wird Primärquelle für die
  Basisdaten, Garmin bleibt für Exklusivwerte (Stress, Body Battery,
  Readiness u. a.) und füllt Lücken in den Basisdaten. Die Herkunft
  jedes Tageswerts steht als Provenienz im Sync-Status
  (quellen in syncStatusJson).

### Hinzugefügt
- Neue Health-Connect-Datentypen (Distanz, Kalorien, Etagen, SpO2,
  Atemfrequenz, HRV, VO2max, Körperfett, Workouts) inkl. Aggregation.
- Merge-Matrix mit Provenienz: Health Connect führt die Basisdaten,
  Garmin liefert Exklusivwerte und Lückenfüller.
- Health-Connect-Sync: Lesefehler werden sichtbar angezeigt, der
  letzte Sync wird persistiert, einmaliger 90-Tage-Backfill,
  Workout-Import mit Deduplizierung.
- Körperfett lokal in der App (Drift-Schema 9), nicht im Server-Sync.
- UI: Sync-Status in der Health-Connect-Karte, Quellen-Labels im
  Gesundheits-Screen, Körperfett-Anzeige im Gewichtsverlauf.

### Hinweis
- **Nicht auf einem echten Gerät getestet** — verifiziert über die
  volle Test-Suite (453/453 grün), Analyzer (0 Fehler / 0 Warnungen)
  sowie Main-CI und Android-Smoketest auf GitHub. Der Geräte-Test
  (Health-Connect-Berechtigungen, realer Sync, 90-Tage-Backfill,
  Garmin-Abgleich) steht noch aus, siehe Release-Notes zu v2.4.0.
- Nur App-Release: Der Server bleibt unverändert auf Version 2.3.2,
  kein NAS-Deploy.

## [2.3.2] - 01.01.2027

### Behoben
- Foto-Analyse (P1): Server protokolliert Upstream-Fehler der Vision-KI und
  wiederholt transiente Fehler (429/5xx) einmal; in der App kann eine
  fehlgeschlagene Analyse ohne neue Aufnahme erneut versucht werden.
- Barcode/Kamera (P2): Kamera-Berechtigungs-Flow und neue Entwurfs-Karten
  mit Inline-Mengen-Korrektur im Ernährungs-Bereich.
- Text-KI (P3): Portionen werden bei fehlenden Mengenangaben geschätzt
  (mit Kennzeichnung) statt Nullwerte zu liefern.
- Garmin (P4): Automatischer Historie-Backfill beim Start; Sync- und
  Reihen-Fehler werden sichtbar angezeigt statt still zu scheitern.
- Health Connect (P5): MainActivity auf FlutterFragmentActivity umgestellt
  (Berechtigungs-Dialog war unerreichbar); SDK-Status wird differenziert
  angezeigt.

### Hinzugefügt
- PRUEFUNG.md: verbindliche Funktions-Prüfliste als Gate vor jedem
  Push/Release.
- Server-Live-Smoke durchläuft die Kernrouten real (Auth, Konto, Sync,
  Ernährung mit KI-Stub, Garmin, Strava).
- Android-Smoketest: Szenario 3 für Text-KI-Schätzung, Garmin-Status und
  Health-Connect-Karte.


## [2.3.1] - 01.01.2027

### Behoben
- Android-Release-Builds: Die GitHub-Actions-Workflows (`android.yml`,
  `android-smoke.yml`) setzen jetzt die von der Health-Connect-Bibliothek
  geforderten Werte compileSdk 37 und minSdk 26; das Release v2.3.0 war
  dadurch ohne APK-/AAB-Artefakte geblieben. **Hinweis:** Die App läuft
  damit ab Android 8.0 (API 26, vorher API 24).

### Geändert
- i18n-Ausbau auf 954 migrierte Strings (de/en, ARB) — nahezu alle
  UI-Texte laufen jetzt über die Lokalisierung.
- Interne Struktur: `common.dart` (783 → 11 Zeilen) und `pull_sync.dart`
  (1586 → 210 Zeilen) in thematische Dateien aufgeteilt; öffentliche
  APIs unverändert.
- Verlauf-Provider (Cardio und Training) laden nur noch die letzten
  365 Tage (Performance); die PR-Historie bleibt bewusst ungefenstert.
- Analyzer-Bereinigung: Infos von 242 auf 117 reduziert.

## [2.3.0] - 01.01.2027

### Neu
- Health Connect als zusätzliche Gesundheits-Datenquelle (C9): Schritte,
  Schlaf, Herzfrequenz und Gewicht werden neben Garmin eingelesen; Garmin
  bleibt führend, Health Connect füllt nur fehlende Tageswerte, die Herkunft
  steht im Sync-Status. Einstellungen-Karte mit Status, Berechtigungs-Anfrage
  und „Jetzt synchronisieren". **Nicht auf einem echten Gerät getestet** —
  verifiziert über Unit-/Widget-Tests mit einer Fake-Quelle.
- Strava-Anbindung (serverseitig + App): OAuth-Verbindung, Status/Trennen in
  den Einstellungen und „Zu Strava hochladen" für Cardio-Aktivitäten und
  Routen (GPX-Upload, Token-Refresh, Rate-Limit-Durchreichung). **Inaktiv
  (dormant)**, bis auf dem Server `STRAVA_CLIENT_ID`, `STRAVA_CLIENT_SECRET`
  und `STRAVA_CALLBACK_URL` gesetzt sind; ohne Konfiguration antworten die
  Endpunkte mit 503 und die App blendet die Funktion aus. Server-Schema 8
  (additive Tabellen für Tokens und OAuth-States).
- Backup-Format v2: Trainingspläne, Übungsbibliothek und Einstellungen sind
  jetzt Teil des lokalen JSON-Backups (Import versteht weiterhin v1 und den
  Server-Konto-Export v1; sensible Schlüssel wie Tokens/Passwörter werden
  weder exportiert noch importiert).
- GPS-Tracking-Entwürfe (F8a): Laufende Trackpunkte werden periodisch als
  Draft gesichert (Drift-Schema 8, additiv); beim Öffnen bietet die App
  Wiederherstellen oder Verwerfen an.
- CI-Durchklick-Smoketest: Der Android-Smoketest fährt auf dem Emulator jetzt
  echte Kernflows durch (Onboarding, Training, Ernährung hinzufügen,
  Cardio-Tracking, Einstellungen inkl. Konto-Bereich) und lädt Screenshots
  als Workflow-Artefakt hoch.

### Geändert
- Export und Backup teilen jetzt als Datei (share_plus); die Zwischenablage
  bleibt als Fallback bestehen.
- Interne Struktur: `app_state.dart` in thematische State-Dateien aufgeteilt
  (1464 → 222 Zeilen, öffentliche API unverändert); i18n auf 75 migrierte
  Strings ausgebaut (de/en).

### Sicherheit
- In der Produktion ist jetzt ein eigener `ENCRYPTION_KEY` für die
  Token-Verschlüsselung aktiv; Bestands-Tokens bleiben über den
  Legacy-Fallback lesbar (serverseitig verifiziert).

## [2.2.0] - 01.01.2027

### Neu
- Sync-Konfliktregeln (F7): Eingehende Updates gewinnen nur, wenn sie neuer
  sind; Tombstones verhindern, dass alte Pushes gelöschte Datensätze
  wiederbeleben — serverseitig und im neuen Pull-Client der App gespiegelt.
- Daten-Wiederherstellung in der App (F4/C1): „Daten wiederherstellen“ in den
  Einstellungen lädt den Serverstand per Pull-Endpunkt (`GET /api/sync/pull`)
  und spielt ihn mit denselben Konfliktregeln lokal ein.
- Konto-Bereich in den Einstellungen (C2): Passwort ändern, Datenexport
  (`GET /api/konto/export`, per Zwischenablage) und Konto löschen
  (`DELETE /api/konto`, mit Passwort-Bestätigung) gegen die neuen
  Server-Endpunkte.
- Lokales JSON-Backup ohne Server (C3): Export/Import im Pull-Format plus
  GPX-Export für Routen und Aktivitäten (jeweils per Zwischenablage).
- Undo statt Bestätigungsdialog (F15/C4): „Rückgängig“-SnackBar an den
  zentralen Lösch-Stellen (Tagebuch, Cardio-Pläne, Verletzungen,
  Supplemente).
- PR-Historie pro Übung mit Verlaufsgrafik in der Statistik und
  Scheibenrechner in beiden Trainings-Playern (C6).
- Einkaufsliste aus Rezepten (C7): Zutaten werden aggregiert und sind
  abhakbar; Persistenz lokal (SharedPreferences).
- Intervallfasten-Timer (C8): 16:8/18:6/20:4 mit Start/Stopp, Fortschritt
  und lokaler Persistenz.
- i18n-Gerüst (C10): ARB/l10n mit Deutsch und Englisch; 30 zentrale Strings
  (Navigation, Start, Training, Ernährung, Einstellungen) sind migriert,
  der Rest bleibt vorerst Deutsch.
- Auth-Lebenszyklus (F6): rotierende, serverseitig gehashte Refresh-Tokens,
  Token-Version pro Nutzer (Passwortwechsel entwertet Access-Tokens),
  eigener ENCRYPTION_KEY mit Abwärtskompatibilität für Bestandstokens,
  JWT_SECRET-Mindestlänge 32 wird beim Start erzwungen.
- Vision-Kostenlimits (F12): eigenes Limit von 10 Anfragen/Minute (IP und
  Nutzer) für Foto- und KFA-Analyse.

### Geändert
- Server-Schema 7 (Refresh-Tokens/Tombstone-Abgleich, additiv) und
  Drift-Schema 7 (Indizes für Satz-Abfragen, additiv).
- Keine Standard-Server-Domain mehr in der App (F3): Ohne eigene URL in den
  Einstellungen kontaktiert die App keinen Server.
- Performance (F10/C5): Trainingslast- und Muskelkarten-Provider arbeiten
  mit Datumsfenster und Session-Filter statt Vollscan.
- GPS-Tracking (F8/F21): Fehler-Banner bei Positionsfehlern, Stream wird
  bei Pause beendet statt gepuffert, Distanz inkrementell, sportart-
  spezifische GPS-Filter (Rad 100, Lauf 40, Wandern 20 km/h).
- Login-Timing (F13): Dummy-bcrypt-Vergleich bei unbekannten Konten gegen
  Nutzer-Enumeration.
- Android-Manifest (F20/C12): Ungenutzte Berechtigungen
  ACCESS_BACKGROUND_LOCATION und SCHEDULE_EXACT_ALARM entfernt (Tracking
  läuft als Foreground-Service, Benachrichtigungen sind ungenau geplant).
- Dependabot für npm, pub und GitHub Actions eingerichtet (F17).

### Verifikation
- Server: 133/133 Tests, TypeScript-Check sauber, Postgres-Checks in der CI
  grün.
- App: GitHub-Actions-CI (flutter analyze + 390 Tests) für den finalen
  Stand grün. Die neuen App-Funktionen sind CI-getestet, aber noch nicht
  auf einem echten Gerät geprüft.
- Offen: Health-Connect-Anbindung (C9, braucht einen lokalen
  `flutter pub get`-Lauf für die Lockdatei), God-Datei-Umbau app_state.dart
  (C11, bewusst zurückgestellt), Strava-Anbindung (braucht API-Zugangsdaten
  des Nutzers), Passwort-Reset per E-Mail (kein Mailversand vorhanden;
  Zurücksetzen nur per NAS-Administration).

## [2.1.0] - 31.12.2026

### Neu
- Strukturierter Trainingseditor und geführter Player für Satztypen, Supersätze,
  Zirkel, EMOM und AMRAP einschließlich synchronisierter Ausführungsdaten
- Deutsche Sprachausgabe mit serieller Warteschlange, Stopp und Wiederholung
- Readiness-Checks und erklärbare Cardio-Empfehlungen mit ausdrücklicher
  Nutzerbestätigung, Cardio-Plänen und separatem Kalorienbudget mit Offset
- Internes Valhalla-Routing für Bayern und Österreich mit GPS-Qualität,
  Routen-Shapes, Manövern, Navigation und sichtbarer OSM-Attribution
- Text-, Foto- und Barcode-Ernährung sowie manuell oder per KI erstellte,
  skalierbare Rezepte auf Basis der vorhandenen Mahlzeitenvorlagen
- Verzögerte Garmin-Aktivitätsdetails ohne erfundene Live-Werte sowie korrigierte
  Benachrichtigungen und Android-Widgets mit Quelle und Datenstand

### Geändert
- Lokales Drift- und PostgreSQL-Schema 6 mit additiven Migrationen und
  transaktionalen Sync-Endpunkten für Pläne, Routen und Readiness
- Einstellungen mit sieben Gruppen einschließlich Funktionen und Grenzen;
  Onboarding und Produkttexte benennen Datenherkunft und Plattformgrenzen
- Valhalla-3.9.3-Status und Healthcheck mit tileset_last_modified und
  available_actions statt einer nicht mehr vorhandenen has_tiles-Pflicht

### Verifikation
- Flutter 3.50.4 und Dart 3.14.4: BuildRunner mit 172 Ausgaben, Analyse mit
  0 Errors und 0 Warnings, 296/296 Tests; abschließend 554/554 visuelle Tests
  ohne Update-Modus mit 972 stabilen Golden-Hashes und fünf Sichtprüfungsrunden
- Backend: frisches npm ci, TypeScript-Check, Build, 96/96 Tests und npm audit
  mit 0 Schwachstellen; isolierte Migration von Schema 5 auf 6 mit allen 779
  Bestandszeilen, idempotentem Wiederholungslauf und erfolgreichem Rollback-Test
- Isolierter Valhalla-Lauf mit 412 Kacheln und einer echten Route über 1,687 km,
  17 Manövern, Shape und deutscher Ansage; Healthcheck mit Positiv- und
  Negativtest. Actionlint, git diff --check und Gitleaks für Git-Historie und
  bereinigte Commit-Quelle ohne Befund. Native und produktive Release-Gates
  sind in der Release-Evidence dokumentiert. Offene physische Abnahmen und die
  Abnahmegrenzen stehen in RELEASE-NOTES-2.1.0.md. Play Store ist nicht
  freigegeben.

## [2.0.0] - 30.12.2026

### Neu
- Tagesvorlagen für vollständige Ernährungstage mit Portionen, Nährwerten,
  Anwenden, Löschen und Synchronisation; lokales Drift- und PostgreSQL-Schema 5
- Eigener Gewichtsverlauf ohne interpolierte Messtage sowie Trainingslast als
  nachvollziehbarer Volumenverlauf aus erledigten lokalen Sätzen
- Schlafübersicht mit Dauer, Score, Phasen und Nachtwerten; fehlende Werte
  bleiben als fehlend kenntlich und werden nicht zu null
- GPS-Tracking mit kontrollierten Bereit-, Aktiv-, Pause-, Fehler- und
  Speicherzuständen

### Geändert
- Einstellungen mit sechs Gruppen und responsiver Master-Detail-Darstellung;
  gemeinsame Dialoghülle für Trainingseditor, Trainingsdialoge und Tagesvorlagen
- Foto-Analyse mit bytebasierter JPEG-/PNG-/WebP-Erkennung, Dateigrößengrenze,
  aufeinander abgestimmten Timeouts und mistral-small-latest als Standardmodell
- Garmin-Aktivitätenfenster validiert auf 1 bis 365 Tage; Kartenkontur
  einheitlich 10 px sowie überarbeitete Statusbänder und Detailansichten
- Sync-v2-Schreibzugriffe für Vorlagen und Löschaufträge laufen auf derselben
  Datenbankverbindung transaktional; ein Fehler rollt den gesamten Request zurück

### Verifikation
- Flutter: 42/42 Testdateien getrennt, 212 Tests bestanden, 0 übersprungen;
  Analyse mit 0 Errors, 0 Warnings und 206 nicht fatalen Infos
- Visuell: zweimal 484 Tests mit 832 stabilen Golden-Hashes; 332 neue oder
  geänderte Dateien einzeln klassifiziert und zweimal tatsächlich sichtgeprüft,
  alle 500 unveränderten Dateien durch Sichtnachweise abgedeckt
- Backend: frisches npm ci, Check, Build, 74/74 Tests und npm audit mit
  0 Schwachstellen; PostgreSQL-Migration und Produktionskopie auf Schema 5
  mit erhaltenen Bestandszählungen
- Nativer Barcode-Ablauf auf dem Android-Emulator einschließlich Kamera,
  Doppel-Detection, Portionsdialog, Abbruch, Rescan und Speichern bestanden
- Actionlint, git diff --check und Gitleaks ohne Befund

Details und ehrliche Abnahmegrenzen stehen in RELEASE-NOTES-2.0.0.md.
Physische Android-/Windows-Tests, echte Android-Benachrichtigung, Garmin-Livetest
und reale Netzwerkwiederholung bleiben offen. Play Store ist nicht freigegeben.

## [1.7.0] - 28.12.2026

### Neu
- Fünf Hauptreiter: Start, Training, Essen, Vital und Statistiken. Einstellungen
  öffnen über ein gemeinsames Zahnrad als Vollbildroute
- Garmin-Kacheln öffnen Vollbilddetails mit aktuellem Tageswert, zugehörigen
  Werten, Zeitraum, beschriftetem Diagramm und vorhandener Historie
- Vital bündelt die Garmin-Tagesdaten. Statistiken enthält ausschließlich
  Trainingseinheiten, Trainingszeit, Muskelgruppen und Wochenumfang
- Dashboard, Ernährung und Android-Widget verwenden den Garmin-Gesamtverbrauch.
  Das Essensbudget bleibt separat: Ziel minus aufgenommene Kalorien
- Echtzeit-Lebensmittelsuche mit Debounce, lokalen Treffern zuerst und Schutz
  gegen veraltete Online-Antworten
- Foto öffnet direkt die Kamera. Der Barcode-Scanner besitzt kontrollierte
  Kamera-Zustände, Fehler- und Wiederholungsansichten sowie eine echte
  Controller-Neuerstellung bei wiederholter Nutzung
- Trainingsplangenerator als Vollbildseite mit getrennter Konfiguration,
  Vorschau, Ruhetagen und direktem Übergang zum Planeditor

### Geändert
- Dunkles Rot ist von Orange in beiden Designs deutlich unterscheidbar. Die
  Akzent-Auswahlflächen erfüllen durchgehend 48 × 48 px
- Widget-Aktualisierung erfolgt auch nach Provider- und Garmin-Änderungen.
  Ein fehlender Garmin-Wert entfernt den Widget-Wert, ein echter Wert 0 bleibt
  erhalten
- Responsive Kalorien-, Trainings- und Detailkarten sowie einheitliche
  Garmin-Verbrauchsinformationen

### Behoben
- Supplement-Karte wird nicht mehr fälschlich von einem leeren Sync-Status
  abhängig gemacht
- Scanner-Lifecycle bei ausgeblendeter Ansicht und ausgetauschtem Controller
- Inkonsistente Kalorienlogik zwischen Dashboard, Ernährung und Widget

### Verifikation

- Flutter 3.50.4 und Dart 3.14.4: 33 geänderte oder neue Dart-Dateien
  formatiert und geprüft, BuildRunner mit 48 Ausgaben, 156/156 Flutter-Tests
  und 150/150 visuelle Tests ohne Update-Modus; 224 stabile Golden-Hashes
- Analyse mit 0 Fehlern, 0 Warnungen und 58 bekannten Deprecation-Infos
- Backend nach frischem `npm ci`: TypeScript, Build, 63/63 Tests und
  `npm audit` mit 0 Schwachstellen
- Actionlint, `git diff --check`, statische Callback-Inventur und Gitleaks
  ohne Befund
- Vier weitere Korrekturzyklen in der Abschlussphase; finaler Cardio-Kontaktabzug
  und alle 66 Onboarding-Kopfänderungen tatsächlich sichtgeprüft

## [1.6.0] - 28.12.2026

### Neu
- „Auswertung“ ersetzt die sichtbare Bezeichnung „Statistik“ und trennt Training
  sowie Gesundheit und Erholung in den Zeiträumen 7, 30, 90 Tage und 12 Monate
- Kennzahlen, Muskelgruppen, Gesundheitswerte, Aktivitäten und Diagramme öffnen
  responsive Detail-Sheets; Linien- und Balkendiagramme haben Achsen, Einheiten,
  Raster, Tooltips und Einzelwertdetails

### Geändert
- Gesundheitsseite in „Heute“, „Erfassen und Verwalten“ und „Garmin“ gegliedert;
  Formulare standardmäßig eingeklappt und doppeltes Schritte-Diagramm entfernt
- Deutsche Tausender- und Dezimaltrennzeichen sowie eindeutige Einheiten für
  Gesundheits- und Aktivitätswerte; Kurztitel der Navigation unter 420 px
- Muskelgruppenauswertung folgt dem gewählten Zeitraum ohne pauschale
  Wochenempfehlung; Trainingsverlauf ist nicht mehr auf 100 Einträge begrenzt
- Lokales Drift-Schema 4 vereinigt kanonische und ISO-Datumsschlüssel daten-
  erhaltend und bewahrt Nicht-null-Bestandswerte sowie den neuesten Zeitstempel

### Behoben
- Bei 375 px stehen die Navigationslabels „Auswertung“ und „Gesundheit“ nicht mehr zu eng; Kurztitel und volle Screenreader-Namen gelten unter 420 px
- „Serververlauf laden“ ruft nur `GET /api/garmin/reihe` auf und meldet keine
  falsche Garmin-Nichterreichbarkeit mehr; externe Abrufe bleiben separat
- Gespeicherte Garmin-Aktivitäten sind bei getrennter Garmin-Verbindung über
  das angemeldete VRTX-Konto weiterhin abrufbar
- Strikte Kalendertag- und ISO-Prüfung sowie PostgreSQL-DATE-Parser verhindern
  ungültige Normalisierung und verschobene Datumswerte

### Verifikation

- Flutter: 134/134 Tests; Analyse mit 0 Fehlern und 0 Warnungen, 49 bekannte
  Deprecation-Hinweise; BuildRunner und Formatprüfung erfolgreich
- Visuell: 76/76 Tests mit 176 stabilen Goldens; zwei Sichtprüfungsrunden,
  abschließende Bildkontrolle und gezielte Achsenprüfung durchgeführt;
  Navigationsabstände bei 320, 375 und 420 px geometrisch geprüft
- Backend: 63/63 Tests nach frischem `npm ci`, TypeScript und Build erfolgreich;
  Actionlint, Diff-Check und Gitleaks ohne Befund

## [1.5.0] - 28.12.2026

### Neu
- Supplement-Tracker: tägliche Checkboxen je Supplement (z. B. Kreatin) mit Verwaltung, Dosis und Sync
- Momentum-Karte auf dem Startbildschirm: Wochenfortschritt für Training, Ernährung und Supplemente plus Streak
- Körperumfänge (Bauch, Brust, Bizeps, Oberschenkel, Wade, Hals) mit Verlauf im Gesundheitsbereich
- KFA-Foto-Schätzung: geführte Aufnahme, Analyse über den Server, Ergebnis mit Unsicherheitsbereich
- Muskelkarte in der Statistik: erledigte Sätze je Muskelgruppe der letzten sieben Tage mit Erholungsempfehlung
- Zeitsparmodus: laufende Einheit auf einen Satz je Übung verkürzen, Pausen kappen
- Urlaubsmodus: pausiert Plan und Erinnerungen
- Verletzungsmodus: aktive Verletzungen blenden betroffene Übungen beim Einheitenstart aus
- Garmin Write-Back: Gewicht, Wasser, Körperfett, Kraft- und Cardio-Einheiten sowie Ernährung werden zurück an Garmin Connect übertragen (Ernährung erfordert Garmin Connect+); Warteschlange mit Status im Gesundheitsbereich

### Geändert
- Server-Schema auf Version 4 erweitert (Supplemente, Umfänge, Verletzungen, Write-Back-Warteschlange)
- Backend-Version auf 1.5.0 angehoben

## [1.4.2], 28.12.2026

### Geändert
- Ernährung: Die Kalorienbilanz und die Makro-Ziele sind zu einer Tagesübersicht
  im MCI-Stil zusammengefasst: Kalorienring mit verbleibendem Budget in der
  Mitte, farbige Makrobalken für Eiweiß, Kohlenhydrate und Fett, Mikrowerte
  und Stil-Hinweis in einer Karte.
- Training: Die Startseite ist im MCI-Stil als große Hero-Karte aufgebaut
  (Aktive Einheit oder Nächste Einheit mit vollem Start-Button), ergänzt um
  den Abschnitt Heute geplant mit den Plantagen des heutigen Wochentags.
- Cardio: Die Aktivitätsauswahl besteht aus Karten mit runden Symbolflächen
  statt gestapelter Tonal-Buttons, ab 560 px Breite zweispaltig.

## [1.4.1], 28.12.2026

### Geändert
- Neuer zentraler Erfassen-Button im Ernährungstagebuch direkt unter der
  Datumsnavigation: Mahlzeit und Erfassungsart (Barcode, Foto, Suche oder
  manuell) werden in einem Schritt gewählt.

### Entfernt
- Die Schnellerfassungs-Box ist aus der Ernährungsseite entfernt. Das
  Erfassen läuft über den zentralen Button und die Plus-Schaltflächen der
  Mahlzeiten.
- Der Abschnitt „Körper und Wasser“ ist aus der Ernährung entfernt. Gewicht
  und Wasser werden ausschließlich im Gesundheitsbereich erfasst.

## [1.4.0], 28.12.2026

### Geändert
- Navigation im MCI-Stil: Dashboard, vereintes Training (Kraft und Cardio in
  einem Bereich mit Umschalter), Ernährung, neuer Bereich Statistiken,
  Gesundheit und Mehr. Das Dashboard erhielt den MCI-Aufbau mit
  Kennzahlenübersicht, Trainingskarte und Garmin-Kacheln für Schlaf und
  Ruhepuls.
- Training und Cardio sind keine getrennten Tabs mehr; Cardio ist im
  Trainingsbereich über den Umschalter erreichbar.

### Hinzugefügt
- Neuer Statistikbereich: Kennzahlenübersicht (Ø Schritte, Ø Schlaf, Ø
  Verbrauch, Einheiten) und Verläufe für Schritte, Kalorienverbrauch, Schlaf,
  Ruhepuls sowie abgeschlossene Einheiten pro Woche, jeweils für 7, 30, 90
  und 365 Tage.
- Garmin-Live-Sync: Der Server ruft den heutigen Tag jetzt alle 10 Minuten ab
  (zuvor 30). Die App synchronisiert bei jedem Start, zusätzlich alle 5
  Minuten im Vordergrund sowie über Nach-unten-Ziehen auf Dashboard und
  Gesundheit.

## [1.3.0], 27.12.2026

### Hinzugefügt
- Garmin-Historie bis zu 365 Tage: Der Server-Sync akzeptiert Fenster bis 365
  Tage, die App lädt die Historie beim ersten verbundenen Start automatisch in
  Schritten von 60 Tagen und zusätzlich manuell über "Historie laden (1 Jahr)"
  in der Gesundheits-Ansicht. Die komplette Server-Reihe wird danach lokal
  übernommen; der Verlauf ist damit unabhängig vom Öffnungstag sichtbar und
  bietet Bereichsauswahl für 7, 30, 90 und 365 Tage.
- Kalorienziel dynamisch: Liegen mindestens drei vollständige Vergangenheitstage
  mit Garmin-Gesamtverbrauch vor, ersetzt der gemessene Durchschnitt die
  Mifflin-Schätzung als Grundlage des Vorschlags. Die Herkunft ist im
  Onboarding und in den Einstellungen sichtbar.
- Körpergröße und Alter als editierbare Garmin-Vorschläge im Onboarding, gelesen
  aus dem Garmin-Körperprofil mit harten Plausibilitäts-Gates (100 bis 250 cm,
  10 bis 100 Jahre). Fehlende Werte bleiben Pflichtfelder; es gibt weiterhin
  keine stillen körperlichen Standardwerte.
- Makro-Stile: Standard, High Protein, Low Carb, Keto, Low Fat und Carb Cycling
  als neuer Onboarding-Schritt und Profildetail. Daraus abgeleitete Tagesziele
  für Eiweiß, Kohlenhydrate und Fett mit Fortschrittsbalken in der
  Ernährungs-Ansicht; Carb Cycling unterscheidet Trainings- und Ruhetag nach
  dem aktiven Trainingsplan. Der Stil wird mit dem Profil synchronisiert.

### Behoben
- Die App übernahm bisher nur den heutigen Garmin-Tag in ihre lokale Datenbank.
  Die serverseitig gespeicherte Historie wurde nie abgerufen, deshalb blieb der
  Verlauf an nicht geöffneten Tagen leer.

## [1.2.0], 27.12.2026

### Hinzugefügt
- Authentifizierter Endpunkt `GET /api/garmin/profil-vorschau` für einen
  validierten Garmin-Namen und die späteste plausible Einzel-Wiegung.
- Editierbare Garmin-Vorschläge im Onboarding mit sichtbarer Herkunft und
  Wiegedatum. Fehlende Werte bleiben Pflichtfelder; es gibt keinen automatischen
  Onboarding-Abschluss.
- Additiver JSON-Snapshot des Lokalprofils einschließlich Onboarding-Status und
  lokaler Datenbankdatei.
- Methodenabhängiger Hinweis im Garmin-MFA-Schritt bei der Anmeldung und beim
  Verknüpfen in den Einstellungen. Bei E-Mail werden die hinterlegte Adresse
  und das Postfach ausdrücklich genannt; SMS und Authenticator erhalten eigene
  Texte. Alte oder unvollständige API-Antworten verwenden einen neutralen
  Fallback ohne geratenen Übertragungsweg.

### Behoben
- Ein Lokalprofil kann durch einen Garmin-Kontowechsel nicht mehr überschrieben
  werden. Eine erste lokale Nutzung nach einem Konto erbt dessen Profil nicht.
- Ein Fehler der Profilvorschau verwirft den bereits erfolgreichen Garmin-Login
  nicht. Profil- und Gewichtsabruf melden Teilausfälle getrennt.

### Verifikation am 27.12.2026
- Flutter 3.50.4: Analyse ohne Errors oder Warnings, 37 Deprecation-Infos;
  102 von 102 App-Tests und 112 von 112 visuelle Tests bestanden. Alle 164
  Goldens blieben im Lauf ohne Update-Modus hash-identisch.
- Backend mit frischem `npm ci`: TypeScript-Check und Build erfolgreich,
  56 von 56 Tests bestanden. `npm audit` meldet 0 Schwachstellen.
- Die Profilvorschau wurde in zwei dokumentierten Sichtprüfungsrunden mit 23
  tatsächlich geöffneten Repräsentanten geprüft. Für den MFA-Hinweis folgten
  zwei weitere Runden mit jeweils zehn tatsächlich geöffneten Bildern. Die
  320-px-Prüfungen bestätigen das letzte Ziel und den vollständigen E-Mail-Hinweis
  ohne Überdeckung durch die Aktionsleiste.
- Ein Regressionstest hält die sichtbare App-Version synchron zu `pubspec.yaml`.
- Actionlint und `git diff --check` ohne Befund. Gitleaks ohne Befund für den
  pristinen Quellstand und den isolierten gebauten Stand. Zwei Treffer im
  kanonischen Gesamtordner betreffen ausschließlich die lokale, ignorierte und
  nicht versionierte `android/key.properties` mit Modus 600.
- Main-CI, Tag-CI, native Workflows sowie Backend- und Hub-Deploy sind Bestandteil
  der gesonderten Release-Abnahme.
- Nicht ausgeführt: physische Gerätetests und echter Garmin-Livetest. Die
  Play-Store-Veröffentlichung ist nicht Bestandteil dieses Releases.

## [1.1.2], 27.12.2026

### Behoben
- Die Kompaktvariante aus 1.1.1 bestand aus zwei gleich hohen vertikalen Blöcken
  und einem Querbalken und wirkte deshalb besonders bei 16 und 24 Pixeln weiter
  wie ein H. Die neue fünfteilige Hantel besitzt niedrigere äußere und höhere
  innere Scheiben, die mit dem Griff überlappen.

### Geändert
- Generator-Prüfungen kontrollieren die Höhenstaffelung jetzt zusätzlich in den
  gerasterten Größen 16, 24, 32 und 48 Pixel. Die Safe-Zone-Prüfung misst den
  tatsächlichen Alpha-Umriss statt der leeren Ecken der Bounding Box.
- App-Version 1.1.2+112. Die Server-Version bleibt 1.1.0.

### Verifikation am 27.12.2026
- Flutter-Analyse ohne Errors oder Warnings, 35 Deprecation-Infos; 83 von 83
  App-Tests und 72 von 72 visuelle Tests erfolgreich. Die Golden-Hashes blieben
  im Wiederholungslauf unverändert.
- Backend-Check und Build sowie 50 von 50 Backend-Tests erfolgreich.
- Generator-Selbsttests, Raster-Staffelung, Safe-Zone und Idempotenz bestanden.
- Signierte APK und AAB bestehen die statischen Signatur-, Paket-, Zipalign-,
  16-KB-, Ressourcen- und Schriftprüfungen. Alle 20 APK-Grafiken und fünf AAB-
  Benachrichtigungsgrafiken sind pixelgleich zu den Quellen; der APK-Kontaktabzug
  wurde direkt sichtgeprüft.
- Android-Emulator mit Release-Smoke-APK: Statusleiste und Benachrichtigungszentrale
  sichtbar geprüft. Titel, Kanal und ic_stat_vrtx sind über dumpsys bestätigt,
  kein FATAL EXCEPTION aufgetreten.
- Actionlint, Gitleaks und git diff --check ohne Befund.
- Nicht ausgeführt: native Laufzeittests auf physischem Android und unter
  Windows sowie ein echter Garmin-Livetest. Ein Backend-Produktivdeploy und die
  Play-Store-Veröffentlichung sind nicht Bestandteil dieses Releases.

## [1.1.1], 27.12.2026

### Geändert
- App-, Launcher-, Splash-, Windows- und Benachrichtigungssymbole verwenden eine
  zusammenhängende Hantel. Eine kompakte Variante sichert die Lesbarkeit in
  kleinen Darstellungen. Die Adaptive-Icon-Safe-Zone bleibt eingehalten.
- Unbekannte Cardio-Arten verwenden das neutrale Symbol Icons.more_horiz.
- Der Windows-Setup verwendet über SetupIconFile dieselbe App-ICO wie die
  installierte Anwendung.
- App-Version 1.1.1+111. Die Server-Version bleibt 1.1.0.

### Behoben
- Die Release-Optimierung entfernt ic_stat_vrtx nicht mehr. Eine Keep-Regel und
  verbindliche Ressourcenprüfungen in APK und AAB verhindern ein stilles
  Verschwinden der dynamisch aufgelösten Benachrichtigungsgrafik.
- Benachrichtigungsränder sind alpha-frei; die kompakte Silhouette bleibt in der
  Statusleiste und in der Benachrichtigungszentrale erkennbar.

### Verifikation am 27.12.2026
- Flutter-Analyse ohne Errors oder Warnings, 35 Deprecation-Infos; 83 von 83
  App-Tests und 72 von 72 visuelle Tests erfolgreich. Alle 88 Goldens blieben im
  Wiederholungslauf hash-identisch.
- Backend-Check und Build sowie 50 von 50 Backend-Tests erfolgreich.
- Generator-Selbsttests und Idempotenz bestanden. Signierte APK und AAB bestehen
  die statischen Signatur-, Paket-, Zipalign-, 16-KB-, Ressourcen-, Pixel- und
  Schriftprüfungen.
- Android-Emulator: Benachrichtigungszentrale und Statusleiste sichtbar geprüft;
  Titel, Kanal und ic_stat_vrtx zusätzlich über dumpsys bestätigt.
- Actionlint, Gitleaks und git diff --check ohne Befund.
- Nicht ausgeführt: native Laufzeittests auf physischem Android und unter
  Windows sowie ein echter Garmin-Livetest. Ein Backend-Produktivdeploy und die
  Play-Store-Veröffentlichung sind nicht Bestandteil dieses Releases.

## [1.1.0] - 2026-12-27

### Hinzugefügt
- Zentraler App-Einstieg mit Garmin-Anmeldung inklusive MFA und der Alternative
  „Ohne Garmin fortfahren“.
- VRTX-Registrierung und -Anmeldung mit validierter Adresse des eigenen
  Backends sowie rein lokale Nutzung ohne Konto und Server.
- Vierstufiges Onboarding für Anzeigename, Hauptziel, Training, Körperdaten und
  Kalorienziel.
- Personalisierte lokale Start-, Gesundheits-, Trainings-, Cardio- und
  Ernährungsseiten; Garmin-Daten sind ein optionaler Zusatzbereich.
- Trainingsbibliothek, wiederverwendbare Vorlagen, regelbasierter Plangenerator,
  persistente Trainingseinheiten, Resume und aktive Trainingsleiste.
- Adaptive Trainingsempfehlungen mit Progressive Overload, Deload und
  nachvollziehbarer Begründung auf Basis des erfassten Trainingsfeedbacks.
- Ernährungs-Schnellerfassung mit deterministischem Mengenparser, Portionen,
  Mikro-Nährstoffen und Mahlzeitenvorlagen.
- Garmin-Endpunktberichte, inkrementelle Historie, begrenzte Aktivitätsdetails,
  Status- und Aktivitätskarten mit Herzfrequenz und gefilterten Details.
- Dark-Lab-Farbsystem mit Graphit und Voltgrün #C7F464.
- Wiederherstellung von Garmin-only-Konten über ein separat festlegbares
  VRTX-Passwort.

### Geändert
- VRTX-Konto, Synchronisation, Server und Garmin sind in den Einstellungen
  verständlich getrennt.
- Lokale Datenbanken sind nach Identität getrennt. Bestehende Installationen
  behalten ihre Daten; ein späteres Konto übernimmt lokale Daten nicht still.
- Drift-Schema 1 wird daten-erhaltend auf 2 migriert; Postgres wird additiv bis
  Version 3 migriert. Sync unterstützt Updates, Löschungen und Tombstones.
- Garmin-Hintergrundabruf erfolgt im 30-Minuten-Takt mit vollem Abruf alle sechs
  Stunden; frische Historie wird übersprungen und Aktivitätsdetails begrenzt.
- Buttons, Chips, Karten, Abstände und maximale Inhaltsbreiten sind zwischen
  den Seiten und Farbschemata vereinheitlicht.
- App-Version 1.1.0+110 und Server-Version 1.1.0.

### Behoben
- Garmin ist keine Voraussetzung mehr für Onboarding oder lokale Funktionen.
- Technischer Sync-Abbruch, fachlicher Teilausfall und vollständiger Erfolg
  werden getrennt gemeldet; erfolgreiche Garmin-Bestandswerte bleiben erhalten.
- Offene Satzänderungen werden vor dem Trainingsfeedback gespeichert; Resume
  erzeugt keine doppelte Session.
- Ernährungsdialoge und Garmin-/Schlafkarten bleiben bei 320 px ohne Overflow.
- Async-Kontextzugriffe nach dem Verwerfen von Widgets sind durch mounted-Prüfungen
  abgesichert.
- Legacy-Zielwerte wie `muskelaufbau` werden zu `muskeln` migriert; unbekannte
  Werte fallen auf eine definierte Standardwahl zurück.
- „Konto hinzufügen“ öffnete fälschlich den Abmeldedialog. Beide zugehörigen
  Aktionen erklären jetzt den Konto-Wechsel und die nicht automatische
  Datenübernahme.
- Restkalorien zeigen Betrag, Einheit und Bedeutung; Cardio-Aktivitäten
  verwenden korrekten Singular und Plural.
- Der Hilfetext zur Server-Adresse wird auf schmalen Displays vollständig
  umgebrochen.

### Sicherheit
- JWT-Migration aus SharedPreferences in den plattformsicheren Schlüsselspeicher.
- Dedizierter Android-Release-Schlüssel außerhalb des Repositories; APK und App
  Bundle verwenden denselben Schlüssel, fehlende Signing-Konfiguration bricht
  den Build ab.
- Additive Postgres-Migration für Garmin-only-Konten, Profile und Onboarding.
- Kurzlebige, einmalig verwendbare MFA-Flows und persistierte Garmin-Token-
  Erneuerung ohne Protokollierung von Zugangsdaten.
- Garmin-Persistenz überschreibt vorhandene Werte nicht mit leeren Teildaten.

### Verifikation am 27.12.2026
- Flutter 3.50.4: `flutter analyze --no-fatal-infos` ohne Errors oder Warnings;
  34 Info-Befunde `deprecated_member_use` (Material-Import und
  `GlobalMaterialLocalizations`). 82 von 82 Flutter-Tests sowie TypeScript-Check,
  Backend-Build und 50 von 50 Backend-Tests erfolgreich.
- Visuelle Suite: 72 von 72 Tests und 88 hash-identische Goldens im
  Wiederholungslauf. Der Toolchain-Vergleich prüfte 88 Paare metrisch und in
  zehn Kontaktabzügen sichtbar; 16 waren byteidentisch, bei 72 zeigten sich
  ausschließlich geringfügige Rasterungsdifferenzen ohne Layout-, Inhalts-
  oder Farbänderung.
- Android Release-APK und App Bundle lokal mit dem dedizierten Schlüssel erzeugt;
  Signaturen, Paketmetadaten, Zipalign und 16-KB-Ausrichtung statisch geprüft.
- Actionlint ohne Befund für sämtliche Workflows.
- Nicht ausgeführt: native Laufzeittests auf physischem Android und unter
  Windows sowie ein echter Garmin-Livetest. Play-Store-Veröffentlichung und
  Produktions-Deploy sind nicht Bestandteil dieses Releases.

## [1.0.1] - 2026-12-24

### Behoben
- Falsches App-Icon auf Android: die von flutter_launcher_icons 0.13.1 erzeugten
  Launcher-Bitmaps (hdpi bis xxxhdpi sowie adaptiver Vordergrund) waren defekte
  Graustufen-Platzhalter. Alle Icon-Ressourcen liegen jetzt fertig im Overlay,
  die Icon-Generierung in der CI entfaellt; Monochrome-Icons sind ergaenzt.
- Barcode-Scanner auf Geraeten mit 16-KB-Seitengroesse (z. B. Pixel 10):
  MLKit wird auf barcode-scanning/vision-common 17.3.0 und CameraX auf 1.4.2
  erzwungen; die bisher gebuendelten Bibliotheken (barhopper_v3 aus MLKit
  17.2.0, image_processing_util_jni aus CameraX 1.3.3) hatten nur 4-KB-
  Ausrichtung. Die CI prueft die Ausrichtung aller arm64-Bibliotheken der
  APK statisch.
- Startabsturz beim Oeffnen der App: Der standardmaessig aktivierte
  WorkManager-Initializer (androidx.startup) scheiterte beim Anlegen seiner
  Room-Datenbank, weil R8 die reflexiv gesuchte Klasse WorkDatabase_Impl
  umbenennt. Der Initializer wird per Manifest-Merge entfernt; die App nutzt
  WorkManager nicht.

### Hinzugefuegt
- Android-Smoketest in der CI: prueft die 16-KB-Ausrichtung aller nativen
  arm64-Bibliotheken der APK und startet die App auf einem Emulator
  (Start, 30 Sekunden am Leben, kein FATAL EXCEPTION).

## [1.0.0] - 2026-12-23

### Hinzugefügt
- Erste vollständige Version: Flutter-App für Android und Windows mit
  Startbildschirm, Trainingsplänen und Satz-Player, GPS-Cardio mit
  Live-Karte, Ernährungstagebuch mit Barcode, Foto-Analyse und Suche,
  Gesundheitsbereich mit allen Garmin-Kennzahlen.
- Backend mit Postgres: Auth (bcrypt, HS256-JWT), Garmin-Login mit 2FA und
  verschlüsselten Tokens, 15-Minuten-Hintergrundtakt, OpenFoodFacts-Proxy,
  Vision-Analyse für Gerichtfotos, Sync-API.
- Drei Android-Home-Screen-Widgets (Tagesform, Training, Kalorien) mit
  AA-geprüfter Farbpalette für hell und dunkel.
- Benachrichtigungen auf Android (geplante Erinnerungen, Boot-Empfang) und
  Windows (local_notifier).
- Docker-Deployment (API und Postgres), CI mit Analyse, Tests und
  TypeScript-Prüfung, Release-Workflows für APK und Windows-Pakete.

### Behoben (nach den fehlgeschlagenen Erstläufen der Release-Workflows)
- Android: Core Library Desugaring im je Lauf frisch erzeugten Gradle-Gerüst
  aktiviert; flutter_local_notifications verlangt es, Groovy- und Kotlin-DSL
  werden beide abgedeckt.
- Windows: Inno-Setup-Syntax des Start-Eintrags korrigiert (Doppelpunkt
  statt Gleichheitszeichen bei Description) und die Setup-EXE aus dem
  tatsächlichen Ausgabepfad packaging/windows/dist hochgeladen.
- Listungssymbol für den Downloads-Hub ergänzt (public/icon-192.png).
