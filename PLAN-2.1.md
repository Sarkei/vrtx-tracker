# VRTX Tracker 2.1.0: Verbindlicher Implementierungsplan

- Stand: 30.12.2026
- Zielrelease: App und Backend 2.1.0+210, lokales Drift-Schema 6 und Postgres-Schema 6
- Arbeitsbranch: feature/2.1.0, ausgehend vom verifizierten main-Stand 1d62ab6c3a7e5c354f70941708b9ff36d9a30462

## 1. Ausgangsstand und verbindlicher Rahmen

- GitHub main, Workspace-HEAD und origin/main sind auf Release 2.0.0, Commit 1d62ab6c3a7e5c354f70941708b9ff36d9a30462, abgestimmt.
- Die Live-API meldet Version 2.0.0 und SHA 1d62ab6. App-Container und Postgres sind healthy.
- Produktiv sind lokales Schema 5 und Postgres-Schema 5 mit 25 Tabellen und 777 Bestandszeilen im Einsatz.
- Der kanonische Workspace ist ausschließlich die Git-Arbeitskopie des Repositories Sarkei/vrtx-tracker. Builds erfolgen niemals aus der Compose-Kopie.
- Vorheriger Rollback-Stand: vrtx-tracker-api:rollback-20261230-9e661f4. Vor diesem Release wird zusätzlich ein neuer Rollback-Tag auf dem dann aktuellen Image gesetzt.
- Android und Windows werden parallel umgesetzt und parallel geprüft. Ein Play-Store-Release ist nicht Bestandteil dieses Auftrags.
- Vor der ersten Codeänderung werden dieser Plan und der Recherchebericht abgeschlossen. Nach jedem Inkrement läuft der vollständige Quality-Zyklus. Ein Produktivdeploy erfolgt erst nach bestandenen automatisierten Tests, erfolgreicher Bestandsdatenmigration und isolierter Wiederherstellungsprobe.

## 2. Zielbild

Nach 2.1.0 kann Tim:

1. Registrierung, Login, Onboarding, Start, Training, Cardio, Ernährung, Vital, Statistiken und Einstellungen durchgehend auf Android und Windows benutzen.
2. Workouts mit normalen Sätzen, Aufwärm-, Drop-, Pause- und weiteren klar definierten Satztypen, Supersätzen, Zirkeln, EMOM und AMRAP erstellen, synchronisieren und mit einem geführten Satzplayer abarbeiten.
3. Während des Trainings deutsche Sprachausgaben für nächste Übung, Satz, Gewicht, Wiederholungen, Intervall und Pause erhalten. Die wichtigsten Aktionen sind auch ohne ständige Handybedienung erreichbar.
4. Cardio-Pläne manuell anlegen oder regelbasiert erzeugen lassen. Bei Krankheitssymptomen, schlechtem Schlaf oder schlechter Tagesform erhält er eine erklärbare Pause-, Reduktions- oder Verschiebungsempfehlung, die er ausdrücklich bestätigen oder ablehnen muss.
5. Wanderungen und Radtouren mit GPS aufzeichnen, Geschwindigkeit und weitere Live-Werte sehen, gespeicherte Routen und Manöver nutzen und verzögerte Garmin-Daten mit sichtbarem Datenstand einsehen.
6. Routen nach Start, optionalem Ziel, Zieldistanz und Profil Rennrad, Gravel, Mountainbike oder Wanderung berechnen lassen. Die tatsächliche Routendistanz und die Abweichung vom Zielwert werden angezeigt.
7. Ernährung manuell, per Text-KI, Foto-KI und Barcode erfassen, auch für vergangene Tage. Rezepte manuell oder per KI aus Suche, Foto, Text und Barcodes erstellen und als komplette Mahlzeit wiederholt tracken.
8. Ist-Gesamtverbrauch, zielangepasstes Kalorienbudget, Restbetrag, Offset, Quelle und Sync-Zeitstempel getrennt sehen. Der Offset ist im Bereich von minus 500 bis plus 500 kcal konfigurierbar.
9. Korrekte Texte, Benachrichtigungen und Widgets mit erkennbarer Datenaktualität verwenden. Fehlende oder veraltete Werte erscheinen als solche, niemals als aktuelle Null.

## 3. Fachliche Grenzen und bewusste Korrekturen

- Die App diagnostiziert keine Krankheit. Sie fragt Symptome und subjektive Werte ab und gibt konservative, regelbasierte Empfehlungen. Auffällige oder schwere Symptome führen zur Empfehlung, das Training auszulassen und medizinisch abklären zu lassen.
- Garmin-Daten sind nicht echtzeitfähig. Maßgeblich ist die Synchronisation zwischen Uhr und Garmin Connect. Die App zeigt Datenstand, letzte Synchronisation und Verzögerung. Fehlt eine passende Aktivität, steht dort „keine aktuellen Garmin-Daten“, nicht 0 und kein erfundener Herzfrequenzwert.
- OpenFoodFacts sowie Text-, Foto- und Rezept-KI können falsch liegen. Jede automatische Übernahme zeigt Quelle, Schätzungsgrad beziehungsweise Konfidenz und bleibt vor dem Speichern bearbeitbar.
- Eine Zieldistanz ist ein Zielwert, keine garantierte exakte Strecke. Kandidatenrouten werden nach tatsächlicher Distanz und Profil ausgewählt; Abweichung und reale Distanz bleiben sichtbar.
- Die Online-Basemap und die gespeicherte Routengeometrie sind getrennt. Gespeicherte Shape- und Manöverdaten bleiben ohne Basemap-Kacheln nutzbar. Es gibt keine unklare Bulk-Nutzung von OSM-Kartenkacheln und keine öffentliche Nominatim-Adresssuche.
- Unit-, Golden-, Integrations- und Emulatortests ersetzen keine Tests auf physischen Android- und Windows-Geräten, keine echte GPS-/Sprach-/Widget-/Benachrichtigungsprüfung und keinen echten Garmin-Login. Der Abschlussbericht trennt diese Nachweise strikt.
- „Alles funktioniert“ wird nicht pauschal behauptet. Definition of Done verlangt einen fehlerfreien vollständigen Testlauf und eine ehrliche Liste der noch offenen physischen Abnahmen.

## 4. Architektur

### 4.1 Grundprinzipien

- Additive Migrationen, keine Löschung oder Neuerzeugung von Bestandsdaten.
- Offline-first für lokale Trainings-, Ernährungs-, Cardio- und Readiness-Daten. Serverfunktionen für Routing und KI sind austauschbare Adapter; ohne sie bleiben manuelle Funktionen nutzbar.
- Reine Dart-Module für Trainingszustand, Readiness, Kalorienmodell, GPS-Qualität, Routenkandidaten und Rezeptskalierung. Reine TypeScript-Module für API-Validierung, Valhalla-Antworten, KI-Antworten und Kandidatenauswahl.
- zod validiert jede neue API-Grenze. TypeScript bleibt strict. Secrets liegen ausschließlich in Umgebungsdateien mit Rechten 600.
- Die vorhandene MealTemplates-/MealTemplateItems-Struktur wird für Rezepte erweitert. Es entsteht kein zweites Rezeptsystem.
- Vorhandene Garmin-Aktivitätsdetails und Herzfrequenzsamples werden wiederverwendet. Es gibt keine parallele erfundene Live-HR-Pipeline.

### 4.2 Neue Kernmodule

- lib/core/workout_structure.dart: Satztypen, Supersätze, Zirkel, EMOM/AMRAP, Validierung und Serialisierung.
- lib/core/workout_player.dart: deterministische State-Machine für Übung, Satz, Runde, Arbeit, Pause, Überspringen und Abschluss.
- lib/core/readiness.dart: erklärbare Regeln, fehlende Werte als null, Empfehlung und Bestätigungsstatus.
- lib/core/calorie_budget.dart: Ist-Verbrauch, Grundumsatz-/Aktivitätsquellen, Ziel-Offset, Budget und Rest mit Datenfrische.
- lib/core/gps_quality.dart: Genauigkeitsfilter, Duplikate, Sprünge und plausible Distanzberechnung.
- lib/core/route_models.dart: Route, Shape, Manöver, Profile, Zieldistanz und Abweichung.
- lib/core/recipe_scaling.dart: Portionsskalierung und wiederholtes Komplett-Tracking.
- lib/services/sprachausgabe.dart: austauschbarer TTS-Adapter mit deutscher Sprache, Warteschlange, Stopp und Wiederholung.
- lib/services/routing_dienst.dart: eigene Backend-API, Timeouts und verständliche Fehlerzustände.
- lib/services/ernaehrung_ki_dienst.dart: Text- und Rezept-Endpunkte mit Quelle und Konfidenz.

### 4.3 Neue Server-Module

- server/src/routing.ts: zod-Schemas, Profil-mapping, Kandidatenbau, Valhalla-Aufruf, Antwortnormalisierung und Attribution.
- Die reinen Helfer werden in server/test/routing.test.ts geprüft.
- server/src/text-ai.ts: strukturierte Text- und Rezeptanalyse mit striktem JSON-Schema, Normalisierung und Konfidenz.
- server/src/garmin-aktivitaeten.ts wird um den lesenden Detailabruf mit Sync-Zeitstempel erweitert.
- server/src/config.ts erhält VALHALLA_URL, Routing-Timeout und optionale getrennte Text-KI-Konfiguration. Fehlende KI-Zugangsdaten deaktivieren nur KI-Funktionen, nicht den Serverstart.

## 5. Datenmodell und Migration auf Schema 6

### 5.1 Training

Bestehende Tabellen bleiben erhalten und werden additiv erweitert:

- TemplateExercises beziehungsweise training_vorlagen_uebungen: block_client_id, block_typ, block_position, gruppe_key, satz_typ, work_sec, interval_sec, rounds, duration_min und coach_text.
- SessionSets beziehungsweise trainings_saetze: block_client_id, block_typ, runde, gruppe_key, satz_typ und completed_at.
- WorkoutSessions beziehungsweise trainings_sess: struktur_json als unveränderlicher Snapshot der tatsächlich gestarteten Trainingsstruktur.
- Standardwerte lauten block_typ single und satz_typ normal. Bestandszeilen bleiben dadurch unverändert nutzbar.
- EMOM und AMRAP werden als Blocktypen mit Intervall- beziehungsweise Zeitvorgabe gespeichert. Supersätze und Zirkel verwenden eine gemeinsame Block- und Gruppenkennung plus Position. Der Player erzeugt daraus echte Satz- und Rundenzustände, keine nur kosmetischen Texte.

### 5.2 Cardio, Routen und Readiness

Neue lokale und serverseitige Tabellen:

- CardioPlans beziehungsweise cardio_plaene: userId, clientId, name, typ, tagYmd, zieldistanzM, zieldauerS, intensitaetJson, status, quelle, readinessHinweis, updatedAt, deletedAt, synced.
- CardioRoutes beziehungsweise cardio_routen: userId, clientId, name, profil, startUndZielKoordinaten, waypointsJson, zielDistanzM, tatsaechlicheDistanzM, dauerS, shape, manoeverJson, attribution, updatedAt, deletedAt, synced.
- ReadinessChecks beziehungsweise readiness_checks: userId, clientId, tagYmd, schlafDauerS, schlafQualitaet, symptomeJson, stress, muskelkater, score, empfehlung, erklaerung, nutzerEntscheidung, createdAt, updatedAt.
- CardioActivities erhält optional route_client_id und garmin_activity_id. Die Verknüpfung ist nullable, damit Bestandsaktivitäten unverändert bleiben.
- Eindeutigkeit und Soft-Delete folgen den vorhandenen user_id/client_id- und Tombstone-Mustern. Alle neuen Syncs laufen transaktional.

### 5.3 Rezepte und Kalorien

- MealTemplates beziehungsweise mahlzeiten_vorlagen: portionen, anleitung, quelle, ki_konfidenz und ki_hinweis.
- MealTemplateItems bleibt die Zutaten- und Nährwertstruktur. Gramm, Portionsamount und Einheit reichen für skalierbare Zutaten; fehlende Nährwerte bleiben nullable beziehungsweise werden vor der Übernahme sichtbar markiert.
- Der Kalorien-Offset wird im vorhandenen lokalen Profil und in users.profile_json gespeichert und per zod auf -500 bis +500 begrenzt. Bestehende Werte -400 für Abnehmen und +250 für Muskelaufbau bleiben die Ausgangsdefaults.
- HealthDays mit datenBis, kcalAktiv, kcalGesamt und kcalRuhe bleibt die Garmin-Tagesquelle. tagesform() und das Kalorienmodell geben bei fehlenden Daten null statt einer irreführenden 0 zurück.

### 5.4 Migrationsnachweis

- Drift-Migration 5 zu 6 und Postgres-Migration 5 zu 6 erhalten eigene Tests.
- Vor dem Produktivdeploy wird ein Custom-Format-Dump mit SHA-256 erstellt.
- Die Migration läuft zunächst gegen eine isolierte Kopie mit den 777 Bestandszeilen. Tabellen- und Zeilenzählungen, Stichproben und neue Defaultwerte werden verglichen.
- Ein kompletter Rollback mit alter App-Version und wiederhergestelltem Backup wird in der isolierten Umgebung praktisch geprüft.

## 6. API-Änderungen

- POST /api/routing/route: authentifiziert und rate-limitiert; validiert Koordinaten, Profil, optionale Waypoints und Zieldistanz; ruft ausschließlich den internen Valhalla-Dienst auf; liefert Shape, Manöver, reale Distanz, Dauer, Profil, Datenstand und OSM-Attribution.
- GET /api/routing/status: meldet erreichbar/nicht erreichbar und Valhalla-Datenstand ohne interne Secrets.
- POST /api/ernaehrung/text: authentifiziert, rate-limitiert und zod-validiert; liefert editierbare Lebensmittelentwürfe mit Quelle und Konfidenz.
- POST /api/rezepte/generate: authentifiziert, rate-limitiert und zod-validiert; erzeugt einen Rezeptentwurf aus Text, vorhandenen Suchtreffern, Foto oder Barcodes. Nichts wird ohne Bestätigung gespeichert.
- GET /api/garmin/aktivitaeten/:id/details: liest vorhandene Details und Samples mit updated_at und Sync-Status. Die Route erfindet keine Live-Werte.
- /api/sync/training, /api/sync/cardio und /api/sync/ernaehrung werden abwärtskompatibel um die neuen Felder und Entitäten erweitert.
- Alle neuen Endpunkte erhalten Negativtests für Authentifizierung, Validierung, Rate-Limit, Timeout, fehlerhafte Upstream-Antworten und SSRF-Schutz. VALHALLA_URL ist auf den internen Dienst beziehungsweise eine explizite Allowlist beschränkt.

## 7. Umsetzung je Maske

### Registrierung, Login und Onboarding

- Bestehende Abläufe bleiben kompatibel. Neue Pflichtangaben werden nicht rückwirkend erfunden.
- Onboarding erklärt Garmin-Verzögerung, optionale KI, Standortfreigaben und den Unterschied zwischen Online-Basemap und gespeicherter Route.
- Fehler-, Lade-, Offline- und Bestätigungszustände werden auf beiden Plattformen geprüft.

### Start und Vital

- Startkarte zeigt Trainings-/Cardio-Empfehlung, Readiness-Gründe und Kalorienmodell mit Quelle und Zeitstempel.
- Vital erhält Readiness-Abfrage und Garmin-Datenfrische. Keine medizinische Diagnose und keine fehlenden Werte als 0.

### Training

- Template-Editor erhält Blockauswahl, Satztyp, Gruppen, Runden, Arbeits-/Pausenzeiten und Validierung.
- Session-Screen erhält die neue State-Machine, gut erreichbare Aktionen, TTS-Steuerung, Pausenanzeige und klare Anzeige von EMOM/AMRAP-Zeit.
- Trainingsstruktur und tatsächlich ausgeführte Sätze werden synchronisiert. Ein nachträglicher Vorlagenwechsel verändert keine laufenden oder alten Sessions.

### Cardio und Routing

- Cardio-Screen erhält Pläne, manuellen Editor, Generator, Readiness-Empfehlung und Bestätigung.
- Neue Routenplanung mit Karte, Start/Ziel, optionalem Ziel, Zieldistanz, Waypoints und vier Profilen. Zielauswahl erfolgt über Karte, Favoriten und Koordinaten, nicht über öffentliche Nominatim-Autovervollständigung.
- Tracking-Screen erhält Tacho, GPS-Qualität, Route/Manöver, nächste Ansage, gespeicherte Offline-Geometrie und Garmin-Karte mit Sync-Stand.
- Android nutzt den vorhandenen Vordergrunddienst und die Standortberechtigungen. Windows zeigt Betriebssystemgrenzen offen an; Hintergrundtracking und Android-Widgets werden nicht vorgetäuscht.

### Ernährung und Rezepte

- Hinzufügen-Screen erhält Text-KI, Foto-KI, Barcode, manuelle Erfassung und Datumsauswahl für vergangene Tage.
- Rezeptbereich erstellt und bearbeitet MealTemplates, skaliert Portionen und trackt alle Zutaten auf einen bestätigten Tag und eine Mahlzeit.
- Jede KI-/OFF-Übernahme zeigt Quelle, Konfidenz beziehungsweise Schätzhinweis und bleibt editierbar.
- Ernährungsübersicht trennt Ist-Verbrauch, zielangepasstes Budget, Rest, Offset, Quelle und Sync-Zeit.

### Statistiken und Einstellungen

- Statistiken berücksichtigen neue Block- und Routentypen, ohne alte Auswertungen zu verfälschen.
- Einstellungen erhalten Kalorien-Offset, TTS, Benachrichtigungen, Routing-Status, Datenfrische und platformaafhängige Hinweise.
- Benachrichtigungen werden über eigene IDs verwaltet. cancelAll() darf keine fremden oder übrigen eigenen Erinnerungen löschen. Wassererinnerung wiederholt sich tatsächlich alle zwei Stunden; der erste Windows-Tick erfolgt nicht sofort.
- Widgets zeigen Werte nur mit Quelle und Aktualitätszeitstempel. Standardwerte werden nicht als Messwerte dargestellt.

## 8. Dateiumfang

### Bestehende Dateien, gezielt zu ändern

- pubspec.yaml, pubspec.lock: Version 2.1.0+210 und flutter_tts in einer mit Flutter 3.50.4 kompatiblen Version; vor Nutzung Context7-Doku zur exakten Version.
- lib/core/profil.dart, lib/core/calc.dart: Offset und ehrliches Kalorien-/Tagesformmodell.
- lib/data/db.dart, lib/data/db.g.dart: Schema 6, neue Tabellen/Felder und Drift-Migration; db.g.dart ausschließlich über BuildRunner.
- lib/data/api.dart, lib/data/garmin.dart, lib/state/app_state.dart, lib/state/dienste.dart, lib/state/garmin.dart: neue Adapter, Zustände und Syncs.
- lib/services/benachrichtigungen.dart, lib/services/widget_dienst.dart: ID-Verwaltung, Intervalle, Datenfrische und Plattformgrenzen.
- lib/ui/training/template_editor_screen.dart, lib/ui/training/session_screen.dart, lib/ui/training/training_hub_screen.dart, lib/ui/training/training_screen.dart: Trainingsstruktur und Player.
- lib/ui/cardio/cardio_screen.dart, lib/ui/cardio/tracking_screen.dart: Pläne, Routing, Navigation, Tacho und Garmin-Stand.
- lib/ui/ernaehrung/hinzufuegen_screen.dart, lib/ui/ernaehrung/ernaehrung_screen.dart, lib/ui/ernaehrung/ernaehrung_editor.dart, lib/ui/ernaehrung/tagesvorlagen.dart: KI, Rezepte und Kalorienanzeige.
- lib/ui/start/start_screen.dart, lib/ui/gesundheit/gesundheit_screen.dart, lib/ui/gesundheit/garmin_panel.dart, lib/ui/statistik/statistik_screen.dart, lib/ui/einstellungen/einstellungen_screen.dart, lib/ui/onboarding/onboarding_screen.dart: neue Zustände und Hinweise.
- lib/main.dart, lib/ui/shell.dart, lib/ui/common.dart: Navigation, gemeinsame Datenfrische-/Fehlerbausteine und Plattformbehandlung.
- server/src/db.ts, server/src/config.ts, server/src/server.ts, server/src/sync-v2.ts, server/src/garmin-aktivitaeten.ts, server/src/vision.ts: Migrationen, Konfiguration, Routen und Syncs.
- server/package.json: Version 2.1.0, keine unnötigen Abhängigkeiten.
- deploy/docker-compose.yaml: interner Valhalla-Service ohne öffentlichen Port, persistentes Volumen, Ressourcenlimits und Healthcheck; API bleibt auf 127.0.0.1:22241:3000.
- platform-overlays/android/app/src/main/AndroidManifest.xml: TTS-Service-Query und nur tatsächlich benötigte Berechtigungen.
- platform-overlays/android/app/src/main/kotlin/com/sarkei/vrtx_tracker/CaloriesWidgetProvider.kt, TodayWidgetProvider.kt, WorkoutWidgetProvider.kt sowie die drei Widget-Layouts: Aktualität und fehlende Werte.
- packaging/windows sowie die Windows-spezifischen Overlay-Dateien nur soweit für TTS, notifications und sichtbare Plattformhinweise erforderlich.
- PRODUCT.md, STAND.md, DESIGN.md, README.md, SELFHOSTING.md, CHANGELOG.md, RELEASE-NOTES-2.1.0.md: verbindlicher Endstand.
- .github/workflows/ci.yml, android.yml, windows.yml, android-smoke.yml nur bei nachgewiesener Notwendigkeit; vorhandene Quality Gates dürfen nicht abgeschwächt werden.

### Neue Dateien

- Die unter Architektur genannten Kern-, Service- und Server-Module samt Tests.
- lib/ui/cardio/route_planner_screen.dart und lib/ui/cardio/cardio_plan_editor.dart.
- lib/ui/ernaehrung/rezept_editor_screen.dart und lib/ui/ernaehrung/rezept_karte.dart.
- lib/ui/common/daten_frische.dart und lib/ui/training/workout_block_editor.dart.
- test/core/workout_structure_test.dart, workout_player_test.dart, readiness_test.dart, calorie_budget_test.dart, gps_quality_test.dart, route_models_test.dart, recipe_scaling_test.dart.
- test/widget/workout_structure_test.dart, workout_player_test.dart, cardio_plan_test.dart, route_planner_test.dart, rezept_test.dart, daten_frische_test.dart.
- tool/visual_review/workout_21_visual_test.dart, cardio_21_visual_test.dart, ernaehrung_21_visual_test.dart, einstellungen_21_visual_test.dart.
- server/test/routing.test.ts, text-ai.test.ts, migration-6.test.ts, sync-21.test.ts und API-Negativtests.
- deploy/VALHALLA.md: Betrieb, gleich datierte Geofabrik-Extrakte, Osmium-Merge, Tile-Bau, Attribution, Backup und Rollback.
- tool/release/: wiederholbare Migrations-, Backup-, Restore- und Live-Prüfskripte, soweit für den nachweisbaren Release-Zyklus erforderlich.

Große Bestandsdateien werden nicht ungeprüft komplett neu geschrieben. Änderungen erfolgen in kleinen, reviewbaren Schritten mit anschließendem vollständigem Testlauf.

## 9. Routing-Betrieb auf dem NAS

1. Interner Valhalla-Dienst auf Basis des offiziell dokumentierten Images ghcr.io/valhalla/valhalla-scripted:latest, zuerst auf einen unveränderlichen, geprüften Digest pinnen.
2. Keine öffentlichen Ports und kein Cloudflare-Ingress. Nur das interne Docker-Netz; die API erreicht Valhalla über den Service-Namen.
3. Gleich datierte Geofabrik-Extrakte für Bayern und Österreich beschaffen. Zum Recherchezeitpunkt 30.12.2026 wurden Bayern mit 822 MB und Österreich mit 781 MB ausgewiesen. Deutschland mit 4,6 GB wird nicht verwendet.
4. Merge mit Osmium: osmium merge bayern-latest.osm.pbf austria-latest.osm.pbf -o vrtx-region.osm.pbf. Vor dem Tile-Bau werden Datum, Prüfsummen und regionale Abdeckung kontrolliert. Nicht gleich datierte Extrakte werden nicht gemischt.
5. Tile-Bau einmalig nach offizieller Valhalla-Dokumentation; danach force_rebuild=false und use_tiles_ignore_pbf=true, damit nicht bei jedem Start neu gebaut wird.
6. Persistent Volume unter dem vorhandenen VRTX-Konfigurationsbereich, ausreichend freier Speicher und Ressourcenlimits. Vor Download und Tile-Bau werden Speicherplatz und Laufzeit als eigener Gate geprüft.
7. Online-Basemap mit OSM-Attribution. Gespeicherte Shape- und Manöverdaten sind separat offline lesbar. Keine öffentliche Adress-Autovervollständigung über Nominatim.
8. Rennrad, Gravel, Mountainbike und Wanderung werden auf die in der aktuellen Valhalla-Doku belegten Costing-Optionen abgebildet. Vor Code wird die exakte Option für Gravel erneut gegen die Dokumentation geprüft.
9. Rollback: API auf previous Image, Valhalla-Container stoppen und previous Compose/Valhalla-Datenstand reaktivieren. Routing bleibt dann ehrlich als nicht verfügbar gemeldet, der Rest der App bleibt nutzbar.

## 10. Plattformmatrix

| Funktion | Android | Windows |
| --- | --- | --- |
| Training, Ernährung, Pläne, Rezepte, Statistiken | voll | voll |
| Deutsche TTS | flutter_tts, inkl. Manifest-Query und Audio-Fokus-Test | flutter_tts mit installierter Windows-Sprachausgabe, realer Gerätetest |
| GPS-Tracking | Vordergrunddienst und Hintergrundregeln | nur mit OS-Standortfreigabe und sichtbarer Plattformgrenze |
| Routing | eigenes Backend, gespeicherte Route offline | eigenes Backend, gespeicherte Route offline |
| Garmin | verzögerter Sync mit Datenstand | verzögerter Sync mit Datenstand |
| Benachrichtigungen | Systembenachrichtigungen und exakte Pausen | nur im tatsächlich unterstützten App-Zustand, keine Hintergrundzusage |
| Widgets | native Android-Widgets mit Datenfrische | nicht vorhanden und nicht als verfügbar dargestellt |

## 11. Implementierungsinkremente

1. Plan, Research, Branch, Versionsgerüst und reine Kernmodule mit Tests.
2. Schema 6 lokal und serverseitig, Migrationstests und abwärtskompatible Syncs.
3. Trainingsstruktur, State-Machine, Editor, Player und TTS.
4. Readiness, Cardio-Pläne und Kalorienmodell.
5. Valhalla-Adapter, Routenplanung, GPS-Qualität, Tracking und Garmin-Datenfrische.
6. Text-KI, Rezepteditor, Portionsskalierung und wiederholtes Komplett-Tracking.
7. Benachrichtigungen, Widgets, Texte, Einstellungen und Plattformhinweise.
8. Vollständige UI-Sichtprüfung, Migrationsprobe, Builds, Release und Deploy.

Jedes Inkrement endet mit Formatierung, Analyse, sämtlichen Flutter- und Server-Tests, Build und sichtgeprüften betroffenen Screens. Bei einem Fehler beginnt der Zyklus mit Ursachenanalyse und erweitertem Plan von vorn.

## 12. Testplan

### Statische Prüfung und Builds

- Flutter 3.50.4: dart format --output=none --set-exit-if-changed, flutter analyze ohne Errors/Warnings, flutter test vollständig, BuildRunner mit anschließendem sauberem Diff.
- Server: frisches npm ci, tsc --noEmit mit explizitem Exit-Code und Fehlerzählung, node --import tsx --test test/*.test.ts, esbuild als eigener Lauf mit Exit-Code.
- android.yml, windows.yml, android-smoke.yml und main-/tag-CI bis success verfolgen. Keine Pipe darf einen Fehler maskieren.
- Actionlint, Gitleaks, git diff --check, npm audit und Abhängigkeitsprüfung. Keine Secrets in Code, Logs, Chat oder Knowledge.

### Fachliche Tests je Funktion

- Training: jeder Satztyp, Supersatz, Zirkel, EMOM, AMRAP, Pause, Überspringen, Abbruch, Wiederaufnahme, Rotations-/Neustartfall und Sync-Konflikt.
- TTS: korrekte deutsche Ansage, Reihenfolge, keine doppelten Ansagen, Stopp, Pause, fehlende Engine und Plattformfehler.
- Readiness: fehlende Werte, guter/mittelmäßiger/schlechter Schlaf, Symptome, Reduktion, Verschiebung, Pause und ausdrückliche Nutzerbestätigung.
- Kalorien: Ist gegen Budget, positive/negative Offsets bis ±500, fehlende und veraltete Garmin-Daten, Restbetrag und Quellenanzeige.
- GPS/Routing: inaccurate Punkte, Duplikate, Sprünge, reale Distanz, Zielabweichung, alle vier Profile, Waypoints, Timeout, Offline-Bestand und keine erfundenen Koordinaten.
- Garmin: vorhandene Details/Samples, verzögerter Sync, fehlende Aktivität, veralteter Stand und kein falscher Live-HR-/kcal-Wert.
- Ernährung: manuell, Text, Foto, Barcode, vergangene Tage, OFF-/KI-Fehler, Konfidenz, Rezeptskalierung und komplettes wiederholtes Tracking.
- Benachrichtigungen/Widgets: eigene IDs, Zwei-Stunden-Intervall, kein Sofort-Tick, Löschverhalten, Null-/Standardwerte und Zeitstempel.

### Maskenmatrix

Für Registrierung/Login, Onboarding, Start, Training, Cardio, Ernährung, Vital, Statistiken und Einstellungen existieren jeweils normale, leere, Fehler-, Offline-, Lade- und Bestätigungsfälle. Neue Widget- und Golden-Tests decken mobil und desktop sowie hell und dunkel ab. Bestehende Goldens dürfen sich nur aus gewollten, dokumentierten UI-Änderungen unterscheiden.

### Migrations- und End-to-End-Nachweise

- Isolierte Postgres-Kopie mit Bestandsdaten, Schema 5 zu 6, Zählungen und Stichproben.
- Isolierter Restore und kompletter Rollback.
- Echter interner Valhalla-Aufruf mit einer kurzen Testroute und Prüfung von Shape, Manövern, Distanz und Attribution.
- Echte API-Prüfung der neuen Endpunkte gegen den Kandidatenstack, einschließlich Auth und Validierung.
- Echte KI-Anfrage nur mit vorhandener serverseitiger Konfiguration, ohne Secret-Ausgabe; Ergebnis wird fachlich auf Plausibilität und Bearbeitbarkeit geprüft.
- Physische Checkliste für Android und Windows: Installation, GPS, Hintergrund/Foreground, TTS, Benachrichtigungen, Widgets, Kamera/Barcode, Offline-Verhalten und Garmin. Tim führt Garmin-Login und Geräteabnahme mit seinem eigenen Konto durch; Zugangsdaten werden nie angefordert oder protokolliert.

## 13. UI-Verifikation

- Vor sichtbaren Änderungen werden DESIGN.md und die vorhandenen Golden-/Visual-Review-Muster gelesen; für die Designprüfung werden die verfügbaren Skills design-review beziehungsweise impeccable angewendet.
- Screenshots der tatsächlich gerenderten Screens auf mobilen und desktop-großen Viewports, hell und dunkel, mit realen und leeren Zuständen.
- Prüffelder: Responsive Layout, Touch-Ziele, Kontrast, Semantik, Theme, Fehler-/Lade-/Leerzustände, Textkürzung, Überlappungen, tastatur- und mausbedienbare Desktop-Aktionen.
- Mindestens Sichtprüfstufe C mit tatsächlich geöffneten Screenshots. Golden-Tests allein gelten nicht als Sichtprüfung.
- Android- und Windows-Artefakte werden nach dem Build nochmals auf Version, sichtbare Texte und offensichtliche Layoutfehler geprüft.

## 14. Risiken und Rückweg

| Risiko | Maßnahme | Rückweg |
| --- | --- | --- |
| Migration verändert Bestandsdaten | nur additive Defaults, Dump, isolierte Probe, Zählvergleich | Backup-Restore und previous Image |
| Valhalla-Tile-Bau belastet NAS | Speicher-/Ressourcen-Gate, einmalig, Limits, kein öffentlicher Port | Dienst stoppen, API und Rest-App bleiben auf previous Stand |
| Routing liefert ungenaue Zieldistanz | Kandidatenvergleich und sichtbare reale Distanz/Abweichung | Route nicht speichern, manuelle Aktivität bleibt möglich |
| KI erfindet Nährwerte | strukturierte Antwort, Konfidenz, Pflichtprüfung vor Speichern | Entwurf verwerfen, manuell/OFF nutzen |
| TTS oder Hintergrunddienst plattformabhängig | Adapter, Manifeste, echte Gerätetests, sichtbare Grenzen | TTS abschaltbar, manueller Player bleibt voll nutzbar |
| Sync-Konflikte durch neue Felder | transaktionale, abwärtskompatible Schemas und Tombstones | previous Backend mit Schema-kompatiblem Rollback nur nach Restore-Probe |
| Benachrichtigungen löschen fremde IDs | IDs statt cancelAll, Regressionstests | vorige Service-Version, keine Datenmigration nötig |
| Release ohne echte Geräteabnahme als fertig dargestellt | getrennte Nachweisliste und ehrlicher Bericht | Release als technisch verifiziert, nicht als physisch abgenommen kennzeichnen |

Rollback-Tag vor jedem Deploy. Stack-.env wird auf APP_VERSION/GIT_SHA und neue nicht-geheime Routing-Werte geprüft, weil env_file Image-ENV überschreiben kann. Nach Service- oder Netzwerkänderungen wird das remote konfigurierte Tunnel-Ziel gegen den tatsächlichen API-Service geprüft.

## 15. Release-Playbook, Phasen 0 bis 6

- Phase 0: Baseline, Flächen und Plan sind vermessen. Design-/Farbwechsel ist nicht Auftrag; Icons, PWA, TWA, Mails und Service-Worker werden deshalb explizit als nicht betroffen geprüft, nicht still übersprungen. Widget-Layouts und Android-Manifest sind betroffen.
- Phase 1: Nur erforderliche UI-/Plattformdateien ändern. Kein Icon-Wechsel, daher kein Hub-Symbol-Rebuild allein wegen dieses Features; das vorhandene Hub-Symbol wird am Release dennoch per Pixelprobe gegen das Repo-Icon geprüft.
- Phase 2: Vollständiger Quality-Zyklus nach Abschnitt 12 und 13, alles grün, keine bekannte rote Prüfung.
- Phase 3: Version, CHANGELOG, STAND und Release-Notes vor Commit. Commit-Autor Tim Nagraszus, deutsche Message mit Verifikationszeile. Push nur mit Token-Datei-Bind, danach Token-Transportdatei löschen und Hygiene prüfen.
- Phase 4: Neuer Rollback-Tag, Postgres-Dump und Restore-Probe, Build aus Workspace mit APP_VERSION/GIT_SHA, Compose-Deploy, Health-Poll auf Version und SHA, Stack-.env- und Tunnelprüfung.
- Phase 5: Annotierter Tag v2.1.0 auf finalen Commit, Android- und Windows-Workflows bis success, APK/AAB/portable ZIP/Setup-EXE am konkreten Release prüfen, Release-Notes per API PATCH auf die konkrete Release-ID. Downloads-Hub auf beide Systeme, Version, Assets und unverändertes Symbol prüfen.
- Phase 6: Temporäre Skripte/Logs entfernen, Aktivitäten-Verlauf und Projekte-Apps wahrheitsgemäß aktualisieren, formaler Abschlussbericht mit Version, SHA, Tests, Iterationen und offenen physischen Tests.

## 16. Abbruchkriterien

- Eine Bestandsdatenmigration verliert oder verändert unerwartet Daten.
- Ein vollständiger Testlauf bleibt rot oder ein Build-/Release-Workflow schlägt fehl.
- Ein neuer Endpunkt ist unauthentifiziert, unvalidiert oder kann interne Adressen beliebig aufrufen.
- Valhalla wird öffentlich exponiert oder OSM-/Nominatim-Nutzung verstößt gegen die geklärten Regeln.
- Fehlende Garmin-, GPS- oder KI-Daten werden als präzise Live-Messung dargestellt.
- Ein Rollback- oder Restore-Nachweis fehlt vor dem Produktivdeploy.

Bei einem Abbruchkriterium wird nicht deployt. Der Befund wird analysiert, der Plan erweitert und der komplette Zyklus wiederholt.

## 17. Definition of Done

1. Alle unter Zielbild genannten Funktionen sind auf Android und Windows implementiert oder eine Betriebssystemgrenze ist ausdrücklich sichtbar und vom Auftraggeber akzeptiert.
2. Lokales und serverseitiges Schema 6 migrieren Bestandsdaten additiv; Dump, Restore und Rollback sind praktisch nachgewiesen.
3. Sämtliche bestehenden und neuen Tests, statischen Prüfungen, Builds und CI-Workflows laufen in einem vollständigen Lauf ohne einzigen Fehler.
4. Alle Masken und neuen Zustände wurden auf mobil/desktop und hell/dunkel tatsächlich sichtgeprüft.
5. Routing läuft ausschließlich über den internen Valhalla-Dienst; reale Distanz, Zielabweichung, Attribution und Offline-Grenzen sind sichtbar.
6. Garmin-, KI- und OFF-Daten zeigen Quelle, Datenstand und Unsicherheit. Es gibt keine erfundenen Live-Werte und keine Krankheitsdiagnose.
7. Backend ist nach Health-Poll mit Version 2.1.0 und finalem SHA produktiv; Android- und Windows-Release-Assets sowie Downloads-Hub sind verifiziert.
8. Der Abschlussbericht nennt Iterationen und trennt automatisierte Nachweise von noch offenen physischen Android-/Windows-, GPS-, TTS-, Widget-, Benachrichtigungs- und Garmin-Tests. Erst mit diesen offenen Punkten darf nicht von einer vollständigen Geräteabnahme gesprochen werden.
