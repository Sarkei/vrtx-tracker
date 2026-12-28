# Phase-0-Plan VRTX Tracker 1.7.0

Stand: 2026-12-28
Basis: main, Commit 9e661f495a5a2fdf25ec29cfb1d89bec752df8df
Freigabe: Version 1.7.0, GitHub Release mit nativen Downloads und Downloads-Hub. Kein Play-Store-Release. Keine Garmin-Zugangsdaten anfordern oder protokollieren.

## 1. Bestandsaufnahme

- Produktion Backend 1.6.0/9e661f4, Downloads-Hub 1.2.6/213b333, beide Health-Endpunkte HTTP 200.
- Aktuelles GitHub Release v1.6.0, Release-ID 501129516.
- Flutter 3.50.4, mobile_scanner 5.2.3, image_picker 1.2.4, fl_chart 0.69.2; pub get mit Lockfile erfolgreich.
- Die früheren Werte 134/134 Flutter-, 76/76 visuelle und 63/63 Backend-Tests sind historische Baseline, kein aktueller Testlauf.
- Dashboard-Garmin-Kacheln sind nicht durchgehend anklickbar. vrtxDetailsAnzeigen oeffnet ein Bottom Sheet mit maximal 88 Prozent Hoehe.
- StatistikScreen vermischt Training und Garmin-Gesundheit. GesundheitScreen heisst in der Navigation noch Gesundheit, Vital ist nur der Kurztitel.
- Dashboard addiert Aktivkalorien zum Essensbudget, Ernaehrung nicht. Android-Widgets nutzen ebenfalls Aktivkalorien und aktualisieren nicht zuverlaessig bei neuen Garmin-Daten.
- Lebensmittelsuche reagiert nur auf Submit. Foto oeffnet nicht direkt die Kamera. Mobile Scanner zeigt ohne eigene Builder bei Initialisierung und Fehlern Schwarz.
- PlanGeneratorDialog mischt Konfiguration und lange Vorschau in einem AlertDialog. Wochentage werden fortlaufend ab Montag statt mit Ruhetagen verteilt.
- SupplementKarte steht irrtuemlich innerhalb von if (syncStatus.isNotEmpty).
- Orange und Rot sind in beiden Designs zu aehnlich. Akzent wird als Enum-Name persistiert.
  - Alt-Farben-Grep: Akzentwerte nur in lib/core/akzent.dart. #FFB4AB in lib/core/theme.dart ist die semantische Material-Fehlerfarbe und bleibt bewusst unveraendert.

## 2. Ziele und Abnahme

1. Alle Garmin-Kacheln auf dem Dashboard sind anklickbar und oeffnen eine Vollbild-Detailseite.
2. Der bisherige Werte-Reiter heisst Statistiken und enthaelt ausschliesslich Trainingsauswertung.
3. Vital buendelt alle Garmin-Tagesdaten. Der Heute-Block bleibt erhalten. Eigene Messungen bleiben ein separater sekundaerer Bereich ohne Trainings- und Cardio-Verknuepfungen.
4. Jede Garmin-Detailseite zeigt aktuellen Wert, zugehoerige Werte, Zeitraumauswahl, beschriftetes Diagramm und vollstaendige vorhandene Historie.
5. Orange und Rot sind in hellem und dunklem Design eindeutig unterscheidbar und kontrastreich.
6. Dashboard, Ernaehrung und Android-Widgets verwenden denselben Garmin-Gesamtverbrauch und dieselbe Budgetlogik.
7. Die Lebensmittelsuche zeigt waehrend der Eingabe nach kurzer Verzoegerung lokale und online Treffer.
8. Foto oeffnet beim Betreten direkt einmalig die Kamera. Galerie bleibt alternative Aktion.
9. Der Barcode-Scanner steuert Kamera-Lifecycle selbst und zeigt Lade-, Berechtigungs-, Fehler- und Wiederholungszustaende statt Schwarz.
10. Der Trainingsplangenerator wird eine Vollbildseite mit getrennten Schritten Konfiguration, Vorschau und Speichern. Nach dem Speichern oeffnet direkt der PlanEditorScreen.
11. Alle vorhandenen App-Funktionen werden anhand einer Audit-Matrix auf Ausfuehrbarkeit und fachliche Korrektheit geprueft. Gefunden Fehler werden vor Release behoben.
12. Release 1.7.0 ist auf GitHub und im Downloads-Hub verfuegbar und die Download-Artefakte sind verifiziert.

Nicht-Ziele: keine erfundenen oder interpolierten Garmin-Intrady-Zeitreihen, kein Play-Store-Release, keine Aenderung an App-Icon und Hub-Symbol, keine Garmin-Zugangsdaten in Logs oder Tests.

## 3. Architektur und fachliche Festlegungen

### Navigation

- Fuünf Hauptreiter auf allen Breiten: Start, Training, Essen, Vital, Statistiken.
- Einstellungen wird nicht mehr als sechstes Bottom-Navigation-Ziel gefuehrt. Ein gemeinsames Zahnrad in den App-Bars oeffnet die Einstellungen als eigene Vollbildroute mit Ruecknavigation. Die breite NavigationRail erhaelt zusaetzlich einen Zahnrad-Zugang am unteren Rand.
- Unter 360 px wird die Bottom-Navigation-Beschriftung moderat von 12 auf 11 px und ohne zusaetzliche Laufweite gesetzt. Bei 320, 375, 768 und 1280 px wird geometrisch getestet, dass keine Beschriftung ueberlaeuft oder abschneidet.
- appTabProvider und alle sprungen Tab-Ziele werden auf fuenf Reiter umgestellt und mit Tests abgesichert.

### Statistik, Vital und Details

- StatistikScreen nur noch Trainingseinheiten, Trainingszeit, Muskelgruppen und Wochenumfang.
- GesundheitScreen wird sichtbar zu Vital umbenannt. Heute bleibt der primaere Block. Eigene Messungen werden sekundär und ohne Trainings-/Cardio-Verknuepfungen dargestellt.
- vrtxDetailsAnzeigen wird von showModalBottomSheet auf eine vollbildige Navigator-Seite umgestellt. Alle Aufrufer werden migriert.
- Neue wiederverwendbare GarminDetailSeite: aktueller Tageswert, zugehoerige Werte, Zeitraumauswahl, beschriftetes Tagesdiagramm und Historie.
- Die App erhaelt nur Garmin-Tageswerte. Es werden keine stuendlichen Verlaeufe erfunden. Der vorhandene 5-Minuten-App-Takt aktualisiert den aktuellen Tagesgesamtwert.
- Das vorhandene Liniendiagramm aus statistik_screen.dart wird in eine wiederverwendbare Komponente ausgelagert und von Statistik und Garmin-Details genutzt.

### Kalorien und Widgets

- Essensbudget ueberall: Ziel minus aufgenommene Kalorien. Weder Aktiv- noch Gesamtverbrauch werden automatisch zum Essensbudget addiert, weil der Garmin-Gesamtverbrauch bereits den Grundumsatz enthaelt.
- Anzeige: kcalGesamt als Garmin-Gesamtverbrauch mit Aktiv- und Ruheanteil sowie Datenstand.
- Eine gemeinsame Komponente und eine gemeinsame Berechnungslogik werden auf Dashboard und Ernaehrung verwendet.
- widget_dienst.dart uebergibt kuenftig kcalGesamt statt Aktivkalorien. CaloriesWidgetProvider.kt und die Kopie unter platform-overlays/ werden synchron korrigiert.
- Beide widget_calories.xml erhalten eine separate Garmin-Gesamtverbrauchszeile. Die Budgetformel im Widget wird auf Ziel minus gegessen umgestellt, der Gesamtverbrauch wird separat angezeigt.
- Widget-Aktualisierung erfolgt auch nach erfolgreichen Garmin-Syncs, nicht nur bei Tagebuchaenderungen.
- Native Dateien und Overlay-Kopien werden diff-geprueft und gegen das gebaute APK verifiziert.

### Suche, Foto und Scanner

- Lebensmittelsuche mit etwa 320 ms Debounce, lokalen Treffern zuerst, Online-Treffern danach und Revisionspruefung gegen veraltete Antworten.
- Foto-Ansicht startet beim Oeffnen einmalig direkt die Kamera. Der Picker wird fuer Widget-Tests injizierbar.
- MobileScannerController mit autoStart false, eigenem WidgetsBindingObserver, kontrolliertem Start, Stopp bei Erkennung und Dispose.
- errorBuilder, placeholderBuilder, sichtbarer Suchrahmen, Lade-, Berechtigungs-, Fehler- und Wiederholungszustand. Kein schwarzer Standardzustand.
- Ein KeyedSubtree mit ValueKey(controller) erzwingt nach einem Controller-Wechsel die echte Neuerstellung des Plugin-Widgets, weil mobile_scanner 5.2.3 den ausgetauschten Controller sonst nicht im bestehenden State uebernimmt.
- Scanner-Tests ueber den Method-Channel dev.steenbakker.mobile_scanner/scanner/method.

### Trainingsplaene

- plan_generator_dialog.dart wird durch eine Vollbildseite mit klar getrenntem Konfigurations- und Vorschau schritt, Tageskarten und Speichern-Zustand ersetzt.
- Nach dem Speichern wird die Plan-ID zurueckgegeben und direkt der vorhandene PlanEditorScreen geoeffnet.
- Wochentage werden mit Ruhetagen verteilt, bei drei Trainingstagen beispielsweise Montag, Mittwoch, Freitag. Verteilung und Ruhetage werden getestet.
- training_hub_screen.dart oeffnet die neue Seite statt des Dialogs.

### Akzentfarben

- Orange bleibt unveraendert. Rot wird auf ein eindeutiges Himbeerrot umgestellt:
  - Hell: primary #BE123C, onPrimary #FFFFFF, primaryContainer #FFE4E6, onPrimaryContainer #4C0519.
  - Dunkel: primary #FF7A90, onPrimary #4C0519, primaryContainer #881337, onPrimaryContainer #FFE4E6.
- Rechnerische Pruefung: DeltaE CIE76 Orange/Rot 33,01 im hellen und 33,45 im dunklen Design. Kontrast Rot auf Weiss 6,29:1, dunkles Rot auf #0B0D0C 7,83:1 und auf onPrimary 6,28:1.
- Akzent-Auswahlflaechen messen 48 × 48 px und sind per Regressionstest abgesichert.
- Da der Enum-Name persistiert wird, aendern sich nur Farbwerte, keine gespeicherten Schluessel.
- Native Widget-Farben, App-Icons und Hub-Symbol bleiben unveraendert und werden live verifiziert.

## 4. Betroffene Dateien

- lib/ui/shell.dart, lib/ui/common.dart, lib/core/akzent.dart, lib/core/theme.dart
- lib/ui/start/start_screen.dart und weitere Dashboard-Komponenten
- lib/ui/statistik/statistik_screen.dart, neue gemeinsame Diagrammkomponente
- lib/ui/gesundheit/gesundheit_screen.dart, neue wiederverwendbare Garmin-Detailseite
- lib/ui/ernaehrung/ernaehrung_screen.dart, hinzufuegen_screen.dart und Suchservice
- lib/ui/training/training_hub_screen.dart, plan_generator_dialog.dart bzw. neue Generatorseite, PlanEditorScreen-Anbindung
- lib/services/widget_dienst.dart und Garmin-Sync-/State-Dateien fuer gemeinsame Kalorienwerte und Widget-Aktualisierung
- android/app/src/main/kotlin/com/sarkei/vrtx_tracker/CaloriesWidgetProvider.kt
- android/app/src/main/res/layout/widget_calories.xml und ihre Kopien unter platform-overlays/
- App-Bars der fuenf Hauptreiter fuer den gemeinsamen Einstellungen-Zugang
- vorhandene und neue Tests unter test/ sowie tool/visual_review/visual_review_test.dart
- pubspec.yaml, CHANGELOG und Release-Metadaten fuer 1.7.0

## 5. Datenmigration

- Keine Datenbank- oder Schema-Migration. Trainings-, Ernaehrungs-, Garmin-Tages- und Einstellungsdaten bleiben erhalten.
- Der persistierte Akzent-Enum-Name bleibt gueltig; nur die hinterlegten Farbwerte aendern sich.
- Neue Detail-, Such- und Generatorzustaende sind fluechtig. Keine alten Bottom-Sheet- oder Dialogdaten muessen migriert werden.
- Vor Release wird ein Backup der produktiven Backend-Daten und der Release-Metadaten erstellt.

## 6. Recherche und verifizierte Grundlagen

- mobile_scanner 5.2.3 Quelle geprueft: autoStart, start, stop, errorBuilder, placeholderBuilder, scanWindow und overlayBuilder sind verfuegbar.
- Bei externem Controller bricht didChangeAppLifecycleState sofort ab. Die App steuert Lifecycle und Start/Stopp deshalb selbst.
- Der bisherige schwarze Bildschirm ist bei diesem Plugin der Standard fuer Initialisierung und Fehler ohne eigene Builder.
- image_picker 1.2.4 und fl_chart 0.69.2 sind ueber das Lockfile verifiziert.
- Garmin-Lieferumfang ist auf Tageswerte begrenzt; keine Intrady-Zeitreihen werden vorgetaeuscht.

## 7. Funktionsaudit-Matrix

Vor Release wird jede Funktion mit Erwartung, tatsaechlichem Ergebnis, Testnachweis und Status dokumentiert:

- Start/Dashboard: Garmin-Kacheln, Pull-to-Refresh, 5-Minuten-Takt, Kalorienanzeige, Navigation.
- Training: Trainingsliste, aktive Trainingseinheit, Satzerfassung, Trainingsplaene, Generator, PlanEditor, Statistiken.
- Ernaehrung: Tagebuch, manuelle Echtzeit-Suche, Online-Suche, Foto-Kamera, Galerie, Barcode, Mahlzeiten, Supplements, Kalorienbudget.
- Vital: Heute-Block, alle Garmin-Kacheln, Vollbilddetails, Zeitraeume, Historien, eigene Messungen.
- Einstellungen: Akzentfarben, Design, Garmin-Verbindung und -Trennung, Sync, Widgets, Daten- und Debug-Funktionen.
- Android: Kalorien-Widget, weitere vorhandene Widgets, Update nach Garmin-Sync und Tagebuchaenderung.
- Backend und Sync: Health, Authentifizierung ohne Protokollierung von Zugangsdaten, vorhandene API-Routen und Fehlerfaelle.
- Navigation und System: Android-Ruecknavigation, tiefe Links soweit vorhanden, breite und schmale Layouts.

Jede Abweichung wird vor dem Release behoben oder als ausdruecklich akzeptierte Einschraenkung mit Grund dokumentiert. Nicht ausgefuehrte physische Geraetetests und echter Garmin-Login werden nicht als durchgefuehrt behauptet.

## 8. Testplan und Qualitaets-kaskade

1. Formatierung und statische Analyse ohne neue Warnungen.
2. Vollstaendige Flutter Unit- und Widget-Tests inklusive neuer Regressionstests.
3. Backend-Tests vollstaendig, sofern Backend-Dateien betroffen sind; sonst ausdruecklicher Unveraendert-Nachweis und Health-Check.
4. Visuelle Review-Tests mit echten Screenshots bei 320, 375, 768 und 1280 px, hellem und dunklem Design.
5. Geometrietests fuer fuenf Bottom-Navigation-Ziele und Statistiken-Beschriftung.
6. Tests fuer Vollbilddetails, Garmin-Historien, Kalorienkonsistenz, Widget-Budget, Supplement-Sichtbarkeit, Suche-Debounce und Revisionsschutz, Foto-Autostart, Scanner-Lifecycle und Generator-Verteilung.
7. Native Pruefung der Widget-Dateien und Overlay-Kopien sowie Inspektion des gebauten APK.
8. design-review laden und echte Screenshots sichtpruefen, bevor der Release als fertig gilt.
9. Wiederholung des vollständigen Testzyklus bis ein kompletter Lauf ohne eine einzige Failure durchlaeuft.
10. Nach Deployment Health-Endpunkte, Release-Seite, Downloads-Hub-Eintrag und tatsaechliche Download-Artefakte verifizieren.

## 9. UI-Kaskade

- Zuerst gemeinsame Grundlagen: Navigation, Akzentfarben, Detailnavigation, Diagramm und Kalorienlogik.
- Danach Dashboard, Vital und Statistiken.
- Danach Ernaehrung mit Suche, Foto und Scanner.
- Danach Trainingsplan-Generator und PlanEditor-Uebergang.
- Danach native Widgets und Overlay-Kopien.
- Zuletzt visuelle Review, Funktionsaudit und Release.

## 10. Risiken und Rollback

- Risiko: fuenf Reiter mit langer Statistiken-Beschriftung auf 320 px. Gegenmassnahme: geometrische Tests und moderate Label-Anpassung unter 360 px.
- Risiko: Scanner-Lifecycle und Kamera-Berechtigungen geraeteabhaengig. Gegenmassnahme: eigener Observer, ausdrueckliche Zustaende, Method-Channel-Tests; physische Geraetepruefung wird separat ausgewiesen.
- Risiko: abweichende native Widget-Kopien. Gegenmassnahme: synchronisierte Aenderungen, Diff und APK-Inspektion.
- Risiko: falsche Kalorieninterpretation. Gegenmassnahme: gemeinsame Formel und Tests fuer Dashboard, Ernaehrung und Widget.
- Risiko: keine Intrady-Daten. Gegenmassnahme: ausschliesslich vorhandene Tageshistorie, keine Interpolation.
- Rollback: Release-Branch und Tag v1.6.0 bleiben erhalten. Backend- und Hub-Backup vor Deployment. Bei Fehler Rueckdeploy des letzten stabilen Stands und GitHub-Release v1.6.0 als aktuelle stabile Version kennzeichnen.

## 11. Release-Phasen

1. Phase-0-Plan committen, Arbeitsbranch fuer 1.7.0 anlegen.
2. Implementation in den oben genannten Schritten.
3. Vollstaendige Test- und Screenshot-Kaskade bis fehlerfrei.
4. Version 1.7.0, Changelog und Release-Notizen.
5. Native Android-Builds und pruefbare Download-Artefakte erstellen.
6. Commit und Push mit den vorgeschriebenen Release-Mechanismen.
7. GitHub Release v1.7.0 mit nativen Downloads.
8. Downloads-Hub aktualisieren und deployen, soweit fuer den Hub erforderlich.
9. Backend nur deployen, wenn sich Backend-Code geaendert hat.
10. Health, Release, HubListing und Downloads verifizieren. Abschluss mit Logbuch und Projekte-Wissen.

## 12. Finales Audit-Protokoll

Implementierung, Versionierung und lokales Quality Gate sind abgeschlossen.
Final nachgewiesen sind 156/156 Flutter-Tests, 150/150 visuelle Tests ohne
Update-Modus, 224 stabile Golden-Hashes sowie 63/63 Backend-Tests nach frischem
`npm ci`. Die Analyse meldet 0 Fehler, 0 Warnungen und 58 bekannte
Deprecation-Infos. Actionlint, `git diff --check`, statische Callback-Inventur
und Gitleaks sind ohne Befund.

Vier weitere Korrekturzyklen betrafen den Cardio-Einstellungen-Zugang, die
Onboarding-Testdatenbank, die vollständige Golden-Übernahme und zwei
Lint-Korrekturen. Der komplette Zyklus wurde danach wiederholt und bestand.
Commit, Push, annotierter Tag, native Builds, Release-Artefaktprüfung und
Downloads-Hub-Verifikation folgen in der ausdrücklich freigegebenen
Release-Pipeline. Backend-Deploy, Play Store sowie Icon- und Hub-Symboländerung
sind nicht Bestandteil. Physische Geräte-, Kamera-, Widget- und Garmin-
Livetests bleiben offen.
