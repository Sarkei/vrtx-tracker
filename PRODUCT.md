# Produktvertrag: VRTX Tracker, Arbeitsstand 2.1

Stand: 31.12.2026. Der erste Abschnitt beschreibt den aktuellen Release-Stand
2.1.0. Die späteren Abschnitte halten das Bestandsprodukt und historische
Release-Abnahmen fest. PLAN-2.1 beschreibt das Zielbild.

## Aktueller Release-Stand 2.1.0

Status: App 2.1.0+210 und Backend 2.1.0. Der komplette Release einschließlich
Commit, Push, Tag, nativer Downloads, Downloads-Hub-Verifikation und
Backend-Deploy ist freigegeben. Ein Play-Store-Release ist nicht Bestandteil.

Die fünf Hauptreiter bleiben Start, Training, Essen, Vital und Statistiken.
Einstellungen öffnen als Vollbildroute und gliedern sich in sieben fachliche
Gruppen. Schmale Viewports verwenden eine Bereichsnavigation, breite Viewports
eine Master-Detail-Darstellung.

### Training, Readiness und Sprachausgabe

Workouts unterstützen normale und definierte besondere Satztypen, Supersätze,
Zirkel, EMOM und AMRAP. Der geführte Player speichert die tatsächlich ausgeführten
Sätze und Runden. Deutsche TTS-Ansagen laufen seriell, können gestoppt und die
letzte erfolgreiche Ansage wiederholt werden. Die physische Audioabnahme bleibt
ein eigener Nachweis.

Readiness und Cardio-Empfehlungen sind konservative Regeln, keine Diagnose.
Empfehlungen werden nur nach ausdrücklicher Bestätigung übernommen. Das
Kalorienbudget trennt Ist-Verbrauch, Ziel, Offset, Rest und Datenstand. Der
Offset ist auf minus 500 bis plus 500 kcal begrenzt.

### Routing, Rezepte und Datengrenzen

Der interne Valhalla-Dienst berechnet Rennrad-, Gravel-, Mountainbike- und
Wanderrouten für die dokumentierte Abdeckung Bayern und Österreich. Tatsächliche
Distanz und Abweichung vom Zielwert werden getrennt angezeigt. Valhalla hat
keinen öffentlichen Port. Gespeicherte Shapes und Manöver sind von Online-Karten-
kacheln getrennt.

Rezepte verwenden die vorhandenen Mahlzeitenvorlagen und unterstützen Skalierung
sowie komplettes Tracking. Text-, Foto-, Rezept-KI und OpenFoodFacts liefern
editierbare Entwürfe mit Quelle und Unsicherheit. Garmin-Werte erscheinen nur
mit tatsächlicher Quelle und Datenstand. Fehlende Werte sind nicht null.

### Ernährung und Tagesvorlagen aus 2.0.0

Tagesvorlagen speichern den vollständigen Tag mit Mahlzeiten, Portionen und
Nährwerten. Das Anwenden erzeugt ausschließlich neue Tagebucheinträge mit frischen
Client-IDs. Quellvorlage und bereits angewendete Tage bleiben unverändert.
Löschen verwendet eine Bestätigung und Tombstones; die Synchronisation ist über
den authentifizierten Endpunkt /api/sync/tagesvorlagen abgesichert.

Die Foto-Analyse erkennt JPEG, PNG und WebP anhand der Bytesignatur, prüft
Base64 und Dateigröße und verhindert eine falsche Data-URI. App und Server
verwenden aufeinander abgestimmte Timeouts mit verständlichen Fehlermeldungen.
Standardmodell ist mistral-small-latest, konfigurierbar über VISION_MODEL und
VISION_TIMEOUT_MS.

### Gesundheit und Trainingsauswertung

Der eigene Gewichtsverlauf unterstützt 30 Tage, 90 Tage und zwölf Monate.
Ausschließlich gespeicherte KoerperLogs werden verwendet. Fehlende Messtage
werden nicht interpoliert und keine Garmin-Werte untergeschoben.

Die Schlafübersicht zeigt Dauer, Score, Qualität, Tief-, Leicht-, REM- und
Wachphasen sowie vorhandene Nachtwerte. Fehlende Phasen bleiben als fehlend
sichtbar und werden nicht zu null oder zu erfundenen Anteilen.

Die Trainingslast ist ein Volumenverlauf aus Gewicht × Wiederholungen
erledigter lokaler Sätze. Offene Sätze sowie fehlende oder nicht positive
Angaben werden ausgeschlossen. Formel, einbezogene und ausgeschlossene Sätze
sind in den Details nachvollziehbar. Es werden keine Garmin-Lastwerte erfunden.

### Bedienung und native Erfassung

GPS-Tracking besitzt kontrollierte Zustände für Bereitschaft, aktive
Aufzeichnung, Pause, Fehler und Speichern. Eine gemeinsame responsive Dialoghülle
trennt Titel, scrollbaren Inhalt und Aktionen. Trainingseditor, Trainingsdialoge
und Tagesvorlagen verwenden sie. Karten besitzen eine einheitliche 10-px-Kontur.

Der native Barcode-Ablauf ist auf dem Android-Emulator mit einem unabhängig
dekodierten EAN-13-Fixture abgenommen. Dies ist kein Ersatz für physische
Gerätetests oder für jeden Foto-/Galerie-Fehlerpfad.

## Verifikationsnachweis von Release 2.1.0

Vor Commit und Tag bestanden mit Flutter 3.50.4 und Dart 3.14.4 BuildRunner mit
172 Ausgaben, die Analyse ohne Errors und Warnings sowie 296/296 Flutter-Tests.
Der abschließende visuelle Lauf bestand 554/554 Tests ohne Update-Modus mit 972
stabilen Golden-Hashes. Fünf dokumentierte Sichtprüfungsrunden öffneten die
neuen und geänderten Ansichten bei 320, 375, 768, 1024 und 1440 px in hell und
dunkel. Die 136 veränderten Bestandsbilder und zehn neuen TTS-Scrollbilder des
letzten Updates wurden pixelbasiert klassifiziert.

Backend: frisches npm ci, TypeScript-Check, Build, 95/95 Tests und npm audit
mit 0 Schwachstellen. Actionlint, git diff --check und Gitleaks für
Git-Historie und bereinigte Commit-Quelle waren ohne Befund.

Die isolierte Produktionskopie migrierte von Schema 5 mit 25 Tabellen und 779
Zeilen auf Schema 6 mit 28 Tabellen. Alle 25 Bestandszählungen blieben
erhalten, cardio_plaene, cardio_routen und readiness_checks kamen leer hinzu.
Der Wiederholungslauf war idempotent. Das Rollback-Image 2.0.0/1d62ab6 startete
gegen die migrierte Kopie erfolgreich. Produktivdaten wurden dabei nicht
verändert.

Native Workflows, Artefaktprüfungen, Produktivdeploy und Downloads-Hub-Abnahme
sind separate Release-Gates. Ihre finalen Nachweise liegen in der Release-
Evidence und werden nicht durch die oben genannten Tests vorweggenommen.

## Historischer Verifikationsnachweis von Release 2.0.0

Flutter: 42/42 Testdateien in getrennten Prozessen, 212 Tests bestanden und
0 übersprungen. Die Analyse meldet 0 Errors, 0 Warnings und 206 nicht fatale
Infos. Zwei visuelle Läufe bestanden jeweils 484 Tests mit 832 stabilen
Golden-Hashes und leerem Hash-Diff.

Alle 332 neuen oder geänderten Goldens wurden einzeln klassifiziert und in zwei
dokumentierten Runden tatsächlich sichtgeprüft. Alle 500 unveränderten Dateien
sind durch geöffnete Kontaktbögen oder ältere Sichtnachweise abgedeckt.

Backend: frisches npm ci, TypeScript-Check, Build, 74/74 Tests und npm audit
mit 0 Schwachstellen. PostgreSQL-Migration und isolierte Produktionskopie
bestätigten Schema 5. Dort blieben 23 Bestandszählungen und insgesamt 777 Zeilen
erhalten; nach der additiven Migration existierten 25 Tabellen. Ein
Wiederholungslauf war idempotent. Die produktive Datenbank blieb während der
Probe unverändert auf Schema 4. Reale COMMIT- und ROLLBACK-Proben
bestätigten außerdem die atomaren Sync-v2-Schreibzugriffe.

Der native Barcode-Test auf dem Android-Emulator bestand mit EAN 4006381333931,
Kamera-Start, Doppel-Detection und Stopp, Produktsuche, Portionsdialog, Abbruch,
Neustart, Rescan und Speichern. Actionlint, git diff --check sowie Gitleaks für
Git und Directory waren ohne Befund.

Physische Android-/Windows-Tests einschließlich Installation und Updatepfad,
echte Android-Benachrichtigung, echter Garmin-Login/MFA/Livetest und reale
Netzwerkwiederholung bleiben offen. Play Store ist nicht freigegeben.

## Historischer Verifikationsabschnitt Release 1.7.0

Vor Commit und Tag wurden mit Flutter 3.50.4 und Dart 3.14.4 alle 33
geänderten oder neuen Dart-Dateien formatiert und ohne weitere Änderung
geprüft. `flutter pub get --enforce-lockfile`, BuildRunner mit 48 Ausgaben,
`flutter analyze --no-fatal-infos` und `git diff --check` waren erfolgreich.
Die Analyse meldet 0 Fehler, 0 Warnungen und 58 bekannte Deprecation-Infos.
156/156 Flutter-Tests und 150/150 visuelle Tests bestanden ohne Update-Modus.
Alle 224 Golden-Hashes waren vor und nach dem Lauf byteidentisch.

Der Backend-Nachlauf bestand frisches `npm ci`, TypeScript, Build, 63/63 Tests
und `npm audit` mit 0 Schwachstellen. Actionlint, die statische Inventur von
204 UI-Callbacks, `git diff --check` und Gitleaks waren ohne Befund.

Die Abschlussphase umfasste vier weitere Korrekturzyklen: den fehlenden
Einstellungen-Zugang in Cardio, die deterministische Onboarding-Testdatenbank,
die bei der Sichtprüfung entdeckte unvollständige Golden-Übernahme und zwei
Lint-Korrekturen im visuellen Testcode. Nach jeder produktseitigen Korrektur
wurde der vollständige Zyklus wiederholt. Der abschließende Cardio-Kontaktabzug
mit zehn Ansichten und sechs Onboarding-Übersichten mit allen 66
Kopfänderungen wurden tatsächlich geöffnet und sichtgeprüft.

Native Workflows, Release-Artefakte und die Downloads-Hub-Anzeige werden in der
Release-Pipeline gesondert gegen die tatsächlich ausgelieferten Dateien
geprüft. Physische Geräte-, Kamera-, Widget- und Garmin-Livetests bleiben offen.

## Historischer Verifikationsabschnitt Release 1.6.0

Am 28.12.2026 bestanden 134/134 Flutter-Tests, 76/76 visuelle Tests mit 176
stabilen Goldens und 63/63 Backend-Tests nach frischem `npm ci`. BuildRunner,
Formatprüfung, TypeScript und Backend-Build waren erfolgreich. Die
Flutter-Analyse meldete 0 Fehler, 0 Warnungen und 49 bekannte
Deprecation-Hinweise. Actionlint, `git diff --check` und Gitleaks für
bereinigte Quelle, Git-Historie und Git-Konfiguration waren ohne Befund. Zwei
Sichtprüfungsrunden und die abschließende Kontrolle der geänderten Bilder
wurden tatsächlich durchgeführt. Eine zusätzliche Achsenprüfung mit 10/10
temporären Tests und 50 Aufnahmen sowie geometrische Navigationstests bei 320,
375 und 420 px ergänzten die Kontrolle. Physische native Tests, die echte
Garmin-Abnahme und eine formale Accessibility-Prüfung bleiben offen.

## Historischer Release-Abschnitt: Garmin-Profilvorschlag und MFA-Hinweis

Status: App 1.2.0+120 und Backend 1.2.0. Commit, Push, Tag, native
Release-Builds, Backend-Deploy und die Erweiterung des Downloads-Hubs wurden am
27.12.2026 ausdrücklich freigegeben. Die reale Garmin-Abnahme durch Tim bleibt
offen.

Nach Garmin-Login und optionalem MFA werden vorhandene, zuverlässige Werte als
editierbare Vorschläge angezeigt. Der Name folgt der Priorität `fullName`,
`displayName`, `userName`. Beim Gewicht wird der späteste plausible Einzel-Eintrag
verwendet, nicht ein Perioden-Durchschnitt. Herkunft und Wiegedatum sind sichtbar.

Fehlende Werte bleiben Pflichtfelder. Größe, Lebensalter und Geschlecht werden
nicht aus untypisierten Garmin-Feldern abgeleitet. Trainingsziel, Erfahrung,
Trainingstage und Geschlecht erfordern bei einem neuen Profil eine ausdrückliche
Auswahl. Es gibt keine stillen Standardwerte und keinen automatischen Abschluss.

Beim MFA-Schritt erklärt die App den von Garmin beziehungsweise der
Garmin-Bibliothek gemeldeten Übertragungsweg. Bei E-Mail steht ausdrücklich,
dass der Code an die hinterlegte Adresse gesendet wird und im Postfach zu
finden ist. SMS und Authenticator erhalten eigene Hinweise. Fehlt eine
verwertbare Methodenangabe in der API-Antwort oder verwendet die App ein
älteres Backend, erscheint ein neutraler Hinweis ohne geratenen Kanal.
Dieselbe Logik gilt beim Verknüpfen in den Einstellungen.

Bestandsprofile und Konten werden nicht vermischt. Ein additiver lokaler Snapshot
erhält das Lokalprofil über Kontowechsel und Neustart. Eine erste lokale Nutzung
nach einem Konto beginnt ohne dessen Profil. Die Settings-Version bleibt 2.
Ein Vorschau-Fehler verwirft den erfolgreichen Login nicht; Teilausfälle werden
getrennt angezeigt. Echte Garmin-Zugangsdaten werden nicht angefordert oder
protokolliert.

## Auftrag

VRTX soll ab dem ersten Start verständlich sein, sich mit wenigen Angaben an
den Nutzer anpassen und auch ohne Garmin einen vollen Nutzen bieten. Garmin ist
ein optionaler Anmelde- und Datenweg, keine Voraussetzung für die App. MCI dient
ausschließlich als funktionale Referenz; Code, Marke, Texte und Assets werden
nicht kopiert.

## Nutzerwege

### Mit Garmin

Garmin-E-Mail und Garmin-Passwort auf dem Willkommensbildschirm. Bei
Zwei-Faktor-Authentifizierung erscheint ein eigener Codeschritt, der den
bekannten Übertragungsweg und den Ort des Codes erklärt. Nach erfolgreicher
Anmeldung wird ein VRTX-Konto gefunden oder neu angelegt. Danach folgt das
Onboarding, sofern das Konto noch keins abgeschlossen hat.

### Mit VRTX-Konto

Über „Ohne Garmin fortfahren“ öffnet sich die Konto-Anmeldung mit Login und
Registrierung. Die Server-Adresse wird vor dem ersten Request gespeichert und
verständlich erklärt. Danach folgt das Onboarding.

### Lokal

Über „Ohne Garmin fortfahren“ und „Nur auf diesem Gerät“ startet direkt das
Onboarding. Es sind keine Server-Adresse, keine E-Mail und kein Passwort nötig.
Training, Cardio, Ernährung, Körperdaten und Erinnerungen funktionieren lokal.

## Aktueller sichtbarer Umfang

1. Initialisierung, zentrales Routing und drei getrennte Zugänge.
2. Fünfstufiges Onboarding mit Validierung und modusspezifischem Abschluss.
3. Personalisierte Startseite mit lokalen Inhalten und optionalem Garmin-Bereich.
4. Trainingsbibliothek, Vorlageneditor, Plangenerator, persistente Einheiten,
   Resume, Satzbearbeitung, Pausen und Verlauf.
5. Regelbasierte adaptive Empfehlungen und Progressive Overload nach erfasstem
   Trainingsfeedback. Schmerzen und Warnsignale führen nicht zu automatisch
   höherer Belastung.
6. Ernährungstagebuch mit vier Mahlzeiten, Echtzeit-Suche, Portionen,
   Mikro-Nährstoffen, Kamera, Barcode, Mahlzeiten- und Tagesvorlagen.
7. Statistiken für Trainingseinheiten, Trainingszeit, Muskelgruppen, Wochenumfang
   und nachvollziehbare Trainingslast aus erledigten lokalen Sätzen.
8. Vital mit Garmin-Tageswerten, Vollbilddetails, Zeiträumen, Historien und
   verdichteter Schlafübersicht ohne erfundene Fehlwerte.
9. Eigener Gewichtsverlauf für 30 Tage, 90 Tage und zwölf Monate ohne
   interpolierte Messtage oder untergeschobene Garmin-Werte.
10. Dark-Lab-Darstellung, fünf responsive Hauptreiter und aktive Trainingsleiste.
11. Einstellungen mit sechs Gruppen, schmaler Bereichsnavigation und breiter
    Master-Detail-Darstellung.
12. GPS-Tracking und gemeinsame responsive Dialoge mit erreichbaren Aktionen.

## Konten und Daten

- Garmin-Zugangsdaten werden nicht als VRTX-Passwort gespeichert oder protokolliert.
- Eine gleiche E-Mail allein verknüpft kein bestehendes Passwortkonto mit Garmin.
- Garmin-only-Konten können ein VRTX-Passwort zur Wiederherstellung setzen.
- Lokale Daten sind nach Identität getrennt. Abmelden oder Garmin trennen löscht
  keine lokalen Daten; eine stille Übertragung in ein anderes Konto findet nicht statt.
- Drift-Migrationen bis zum lokalen Schema 5 und Postgres-Migrationen bis 5 erhalten Bestandsdaten. Tagesvorlagen werden additiv ergänzt.
- Sync unterstützt Updates, Löschungen und Tombstones. Garmin-Teilausfälle
  überschreiben erfolgreiche Bestandswerte nicht mit leeren Werten.

## Nicht-Ziele und Grenzen

- Keine offizielle Garmin-Health-API und kein Wechsel des Garmin-Anbieters.
- Kein vollständiger mehrgeräteübergreifender Pull und keine vollständige
  bidirektionale Konfliktlösung.
- Adaptive Empfehlungen sind keine medizinische oder therapeutische Diagnose.
- Historische Release-Freigaben sind in CHANGELOG.md und STAND.md dokumentiert.
  Für Release 2.0.0 gilt die Freigabe im ersten Abschnitt.
- Kein echter Garmin-Livetest ohne freiwillige Anmeldung durch Tim.

## Historisches Abnahmeprotokoll Release 1.1.0 am 27.12.2026

Flutter 3.50.4: `flutter analyze --no-fatal-infos` ohne Errors oder Warnings;
34 Info-Befunde `deprecated_member_use` (Material-Import und
`GlobalMaterialLocalizations`). 82 von 82 Flutter-Tests sowie TypeScript-Check,
Backend-Build und 50 von 50 Backend-Tests sind grün.
Die visuelle Suite umfasst 72 von 72 Tests und 88 hash-identische Goldens im
Wiederholungslauf. Der Toolchain-Vergleich prüfte 88 Paare metrisch und in
zehn Kontaktabzügen sichtbar; 16 waren byteidentisch, bei 72 zeigten sich
ausschließlich geringfügige Rasterungsdifferenzen ohne Layout-, Inhalts-
oder Farbänderung.
Release-APK und App Bundle wurden mit dem dedizierten Schlüssel erzeugt und
statisch auf Signatur, Metadaten, Zipalign und 16-KB-Ausrichtung geprüft.
Actionlint ist für sämtliche Workflows ohne Befund.

Die vollständige Definition von fertig aus PLAN-2.0 ist für das gesamte
2.0-Zielbild weiter nicht erfüllt: native Android-/Windows-Laufzeittests, echter
Garmin-Livetest und restliche fachliche Abnahme bleiben offen. Release 1.1.0 ist
daher ein installierbarer Zwischenstand, kein abgeschlossener 2.0-Release und
keine Play-Store-Veröffentlichung.
