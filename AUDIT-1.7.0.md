# Funktionsaudit VRTX Tracker 1.7.0

Datum: 28.12.2026. Grundlage: App 1.7.0+170, Backend unverändert 1.6.0.
Dieses Protokoll trennt ausgeführte automatisierte und statische Prüfungen von
nicht ausgeführten physischen und externen Abnahmen.

Finaler Gesamtlauf am 28.12.2026: 33 geänderte oder neue Dart-Dateien
formatiert und geprüft, BuildRunner mit 48 Ausgaben, 156/156 Flutter-Tests,
150/150 visuelle Tests ohne Update-Modus und 224 byteidentische Golden-Hashes.
Die Analyse meldet 0 Fehler, 0 Warnungen und 58 bekannte Deprecation-Infos.
Backend nach frischem `npm ci`: TypeScript, Build, 63/63 Tests und
`npm audit` mit 0 Schwachstellen. Actionlint, `git diff --check`, statische
Callback-Inventur und Gitleaks ohne Befund.

Die Abschlussphase umfasste vier weitere Korrekturzyklen. Neben den unten
genannten Produkt- und Testbefunden wurde eine beim Kopieren ausgelassene
letzte Golden-Datei durch die tatsächliche Sichtprüfung gefunden und
hashgenau nachgezogen. Zwei Lint-Hinweise im visuellen Testcode wurden
beseitigt. Danach wurde der gesamte Zyklus erneut ohne Update-Modus
wiederholt und bestand vollständig.

## Matrix

| Bereich | Geprüfte Funktionen | Nachweis | Offene Grenze |
| --- | --- | --- | --- |
| Start und Dashboard | Garmin-Kacheln, Vollbilddetails, Pull-to-Refresh, Synchronisationstakt, Gesamtverbrauch, Navigation | Widget- und Logiktests, visuelle Suite | Echter Garmin-Liveabruf und physische Bedienung |
| Training | Einheiten, Sätze, Pläne, Generator, Ruhetage, Planeditor, Trainingsstatistiken | Generator-, Engine-, Statistik- und Navigationstests | Physische End-to-End-Bedienung |
| Ernährung | Tagebuch, Mahlzeiten, Echtzeit-Suche, Online-Treffer, Revisionsschutz, Kamera, Galerie, Barcode, Budget | Echtzeit- und Scanner-Tests, vorhandene Ernährungstests | Echte Kamera, Barcode-Hardware und OpenFoodFacts-Erreichbarkeit |
| Vital | Heute-Block, Garmin-Tageswerte, zugehörige Werte, Zeiträume, Diagramme, Historie, eigene Messungen | Garmin-, Detail- und visuelle Tests | Echter Garmin-Login und Datenabgleich mit der Garmin App |
| Statistiken | Ausschließlich Trainingseinheiten, Zeit, Muskelgruppen und Wochenumfang | Statistik- und Logiktests | Fachliche Stichprobe mit echten Bestandsdaten |
| Einstellungen | Akzentfarben, Design, Profil, Konto, Garmin, Sync und Datenfunktionen | Akzent- und vorhandene Einstellungstests | Formale Fokus-, Tastatur- und Screenreader-Prüfung |
| Android-Widgets | Gesamtverbrauch, separates Budget, Updates, null gegenüber 0 | Widget-Tests, native Diff-Prüfung, Plugin-Quellcodeprüfung | Physisches Widget und tatsächlicher Home-Screen-Zyklus |
| Backend und Sync | Health, Authentifizierung, vorhandene Routen und Fehlerfälle | Frisches npm ci, TypeScript, Build, 63/63 Tests, npm audit | Echter Garmin-Login, MFA und externe Wiederholung |
| Navigation und System | Fünf Reiter, Vollbild-Einstellungen, Rücknavigation, responsive Layouts | Widget-, Geometrie- und visuelle Tests | Physische Zurück-Taste und formale Tastaturprüfung |
| Statische Inventur | UI-Callbacks und offensichtliche Platzhalter | 204 onPressed-/onTap-Callbacks inventarisiert, keine leeren Rümpfe, TODOs, FIXMEs oder UnimplementedError | Statische Inventur beweist keine externe Funktion |

## Festgestellte und behobene Befunde

- Der Scanner übernahm einen ausgetauschten Controller im bestehenden
  Plugin-Widget-Zustand nicht zuverlässig. Ein KeyedSubtree mit ValueKey erzwingt
  die Neuerstellung. Fokussierte Scanner-Tests: 8/8 bestanden.
- Die Akzent-Auswahlfläche war mit 44 × 44 px kleiner als das eigene
  48 × 48 px Ziel. Sie wurde vergrößert. Fokussierte Akzent-Tests: 3/3 bestanden.
- Dashboard, Ernährung und Widgets interpretierten Kalorien uneinheitlich. Die
  gemeinsame Logik verwendet jetzt Garmin-Gesamtverbrauch und ein separates
  Essensbudget.
- Die native home_widget-Prüfung bestätigt: null entfernt den
  SharedPreferences-Schlüssel, ein echter Zahlenwert 0 bleibt erhalten.

- Im Cardio-Bereich fehlte der gemeinsame Einstellungen-Zugang. Er wurde
ergänzt, mit einem Regressionstest abgesichert und in zehn finalen
visuellen Referenzen sichtgeprüft.
- Die Garmin-Onboarding-Goldens waren nicht deterministisch, weil stellenweise
die Plattformdatenbank statt einer isolierten In-Memory-Datenbank verwendet
wurde. Jeder Test überschreibt jetzt die Datenbank und räumt sie auf. Die 66
aktualisierten Referenzen ändern sich ausschließlich im Fortschrittskopf.

## Nicht als durchgeführt dargestellt

- Physische Android- und Windows-Installation, Updatepfad und Laufzeitbedienung.
- Echte Kamera-, Barcode- und Android-Widget-Nutzung.
- Echter Garmin-Login, MFA, Liveabgleich und reale Netzwerkwiederholung.
- Formale Fokus-, Tastatur- und Screenreader-Abnahme.
- Play-Store-Veröffentlichung, nicht freigegeben und nicht durchgeführt.
