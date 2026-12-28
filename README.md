# VRTX Tracker

Native Fitness-App für Training, GPS-Cardio, Ernährung und Gesundheit. Flutter
für Android und Windows, lokaler Drift-/SQLite-Datenbestand, optionales eigenes
Backend mit Node.js, TypeScript und Postgres. Garmin ist eine optionale
Anmelde- und Datenquelle, niemals eine Voraussetzung für die App.

## Drei Zugänge

1. Mit Garmin: Garmin-E-Mail und Passwort direkt am Willkommensbildschirm,
   einschließlich MFA. Der Codeschritt erklärt den gemeldeten Übertragungsweg;
   bei E-Mail verweist er ausdrücklich auf die hinterlegte Adresse und das
   Postfach. Ein vorhandenes Garmin-Konto wird gefunden oder ein neues
   VRTX-Konto angelegt. Für die spätere Anmeldung ohne Garmin kann ein
   separates VRTX-Passwort hinterlegt werden.
2. Mit VRTX-Konto: Über „Ohne Garmin fortfahren“ stehen Anmeldung und
   Registrierung mit E-Mail und Passwort bereit. Die Server-Adresse bezeichnet
   das eigene VRTX-Backend, nicht Garmin. Sie wird vor dem ersten Request
   validiert und gespeichert.
3. Nur auf diesem Gerät: Kein Konto, kein Server und keine Netzwerkverbindung
   erforderlich. Alle lokalen Funktionen und das Onboarding bleiben verfügbar.

Nach der Anmeldung führt ein fünfstufiges Onboarding durch Profil und Hauptziel,
Trainingserfahrung und Trainingstage, Körperdaten, Ernährungsstil sowie
Kalorienziel und modusspezifischen Abschluss. Das Onboarding lässt sich später wiederholen.

Nach einem Garmin-Login werden ein zuverlässiger Name und die späteste
plausible Wiegung als editierbare Vorschläge mit Herkunft und Wiegedatum
angezeigt. Fehlende Angaben bleiben Pflichtfelder. Ein Vorschau-Fehler
beendet den Login nicht. Lokale Profile werden durch einen additiven
Snapshot bei Kontowechsel und Neustart von Kontoprofilen getrennt.

Bei SMS und Authenticator zeigt der MFA-Schritt den jeweils passenden Hinweis.
Fehlt eine verwertbare Methodenangabe oder ist das Backend älter, erscheint
ein neutraler Text ohne geratenen Kanal. Dasselbe Verhalten gilt beim
Verknüpfen von Garmin in den Einstellungen.

## Funktionen

- Personalisierte Startseite mit Tagesbudget, Garmin-Gesamtverbrauch, Mahlzeiten,
  Makros, geplantem Training, Körperdaten, Wasser und letzten Aktivitäten.
  Garmin-Kacheln öffnen Vollbilddetails mit Diagramm und vorhandener Historie.
- Trainingsbibliothek, wiederverwendbare Vorlagen, regelbasierter
  Vollbild-Plangenerator mit Ruhetagen, Satz-Player, Pausen, Verlauf, direkter
  Planeditor-Übergang und eine aktive Trainingsleiste zum Fortsetzen.
- Adaptive Trainingsempfehlungen auf Basis von Schlaf, Muskelkater, Schmerzen
  und Satzleistung, einschließlich Progressive Overload und Deload. Die
  Empfehlungen sind regelbasiert und keine medizinische Beurteilung.
- GPS-Cardio für Laufen, Radfahren, Wandern und weitere Aktivitäten, inklusive
  Live-Karte, Distanz, Dauer und Pace.
- Ernährungstagebuch mit Echtzeit-Suche, natürlichen Mengenangaben, Mahlzeiten,
  Makros und Mikro-Nährstoffen, eigenen Lebensmitteln, direkt startender Kamera,
  robustem Barcode-Scanner, optionaler Foto-Analyse und Mahlzeitenvorlagen.
- Vital bündelt lokale Messungen und optionale Garmin-Tagesdaten. Statistiken
  enthält ausschließlich Training. Teilausfälle werden nicht als vollständiger
  Erfolg gemeldet; es werden keine Intrady-Verläufe erfunden.
- Einstellungen als Vollbildroute für Profil, VRTX-Konto und Synchronisation,
  Garmin, Erinnerungen und Darstellung mit klar getrennten Akzentfarben.
- Android-Home-Screen-Widgets mit Garmin-Gesamtverbrauch sowie Trainings- und
  Wassererinnerungen.

## Konten und lokale Daten

Der lokale Modus speichert in einer eigenen SQLite-Datenbank. VRTX- und
Garmin-Konten verwenden identitätsspezifische Datenbankdateien. Bestehende
Installationen behalten ihre bisherige Datei. Abmelden oder Garmin trennen
löscht keine lokalen Daten. Beim späteren Hinzufügen eines Kontos werden lokale
Daten nicht automatisch in dieses Konto übertragen; die Oberfläche weist vor
dem Wechsel ausdrücklich darauf hin.

Das JWT wird nach der Migration aus SharedPreferences in den plattformsicheren
Schlüsselspeicher verschoben. Server-seitige Garmin-Tokens bleiben verschlüsselt.
Die Drift-Migrationen bis zum lokalen Schema 4 und die additiven
Postgres-Migrationen bis Version 4 sind durch Tests mit Bestandsdaten abgedeckt.

## Architektur

```
App (Flutter, Android + Windows)
 ├── Drift/SQLite: lokal führend, alle Kernfunktionen auch offline
 ├── Riverpod für Zustand, Auth-Routing und Onboarding
 └── HTTP gegen das optionale eigene Backend
Server (Node 20, TypeScript strict, Express, Postgres 16)
 ├── VRTX-Konten, Profile und Synchronisation
 ├── Garmin-Login mit MFA, verschlüsselte Tokens und Hintergrundtakt
 └── OpenFoodFacts-Proxy und optionale Vision-Analyse
```

## Qualitätsstand von Release 1.7.0 am 28.12.2026

Flutter 3.50.4 und Dart 3.14.4: 33 geänderte oder neue Dart-Dateien
formatiert und geprüft, BuildRunner mit 48 Ausgaben, 156/156 Flutter-Tests und
150/150 visuelle Tests ohne Update-Modus. Alle 224 Golden-Hashes blieben im
Wiederholungslauf byteidentisch. Die Analyse meldet 0 Fehler, 0 Warnungen und
58 bekannte Deprecation-Infos.

Backend: frisches `npm ci`, TypeScript, Build, 63/63 Tests und `npm audit`
mit 0 Schwachstellen. Actionlint, `git diff --check`, die statische Inventur
von 204 UI-Callbacks und Gitleaks waren ohne Befund. Die Abschlussphase mit
vier weiteren Korrekturzyklen und die tatsächliche Sichtprüfung des
Cardio-Kontaktabzugs sowie aller 66 Onboarding-Kopfänderungen sind in
`AUDIT-1.7.0.md` dokumentiert.

Native Release-Workflows und Download-Artefakte werden gesondert geprüft.
Physische Android-/Windows-Tests, echte Kamera- und Barcode-Nutzung, echte
Netzwerkwiederholung und der echte Garmin-Login bleiben offen.

## Releases und Selbsthosting

APK, App Bundle sowie portable Windows-ZIP- und Setup-EXE-Pakete werden über
GitHub Actions für Tags `v*` erzeugt. Selbsthosting und Pflichtvariablen sind in
`SELFHOSTING.md` beschrieben.

Der aktuelle Release-Stand ist App 1.7.0+170 und unveränderter Server 1.6.0.
Android-APK und App Bundle verwenden denselben dedizierten privaten
Release-Schlüssel. Über den Downloads-Hub werden APK, Windows-Setup und das
portable Windows-ZIP angeboten.

### Android-Installation

1. Die APK aus dem GitHub Release `v1.7.0` auf das Android-Gerät übertragen.
2. Für den verwendeten Browser oder Dateimanager die Installation aus
   unbekannten Quellen einmalig erlauben.
3. Die APK öffnen und die Installation bestätigen.

Wichtig zur Update-Grenze: Android akzeptiert ein Update nur, wenn die bisherige
App mit demselben Schlüssel signiert wurde. Frühere Debug-Builds oder Builds mit
einem anderen Schlüssel können mit dieser APK nicht direkt aktualisiert werden.
In diesem Fall verlangt Android eine Deinstallation. Dabei können lokale
App-Daten verloren gehen; vor einer Deinstallation ist die Datenlage gesondert
zu sichern. Künftige Builds verwenden denselben dedizierten Schlüssel und
ermöglichen dadurch reguläre Updates.

## Wichtige Hinweise

- Der Garmin-Login ist inoffiziell und kann sich durch Garmin ändern. Lokale
  Funktionen bleiben davon unabhängig.
- Eine Play-Store-Veröffentlichung ist nicht Bestandteil dieses Releases.
- Windows-Erinnerungen erscheinen nur, während die App läuft.
