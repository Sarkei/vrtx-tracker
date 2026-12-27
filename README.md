# VRTX Tracker

Native Fitness-App für Training, GPS-Cardio, Ernährung und Gesundheit. Flutter
für Android und Windows, lokaler Drift-/SQLite-Datenbestand, optionales eigenes
Backend mit Node.js, TypeScript und Postgres. Garmin ist eine optionale
Anmelde- und Datenquelle, niemals eine Voraussetzung für die App.

## Drei Zugänge

1. Mit Garmin: Garmin-E-Mail und Passwort direkt am Willkommensbildschirm,
   einschließlich MFA. Ein vorhandenes Garmin-Konto wird gefunden oder ein
   neues VRTX-Konto angelegt. Für die spätere Anmeldung ohne Garmin kann ein
   separates VRTX-Passwort hinterlegt werden.
2. Mit VRTX-Konto: Über „Ohne Garmin fortfahren“ stehen Anmeldung und
   Registrierung mit E-Mail und Passwort bereit. Die Server-Adresse bezeichnet
   das eigene VRTX-Backend, nicht Garmin. Sie wird vor dem ersten Request
   validiert und gespeichert.
3. Nur auf diesem Gerät: Kein Konto, kein Server und keine Netzwerkverbindung
   erforderlich. Alle lokalen Funktionen und das Onboarding bleiben verfügbar.

Nach der Anmeldung führt ein vierstufiges Onboarding durch Profil und Hauptziel,
Trainingserfahrung und Trainingstage, Körperdaten sowie Kalorienziel und
modusspezifischen Abschluss. Das Onboarding lässt sich später wiederholen.

## Funktionen

- Personalisierte Startseite mit Tagesbudget, Mahlzeiten, Makros, geplantem
  Training, Körperdaten, Wasser und letzten Aktivitäten.
- Trainingsbibliothek, wiederverwendbare Vorlagen, regelbasierter Plangenerator,
  Satz-Player, Pausen, Verlauf und eine aktive Trainingsleiste zum Fortsetzen.
- Adaptive Trainingsempfehlungen auf Basis von Schlaf, Muskelkater, Schmerzen
  und Satzleistung, einschließlich Progressive Overload und Deload. Die
  Empfehlungen sind regelbasiert und keine medizinische Beurteilung.
- GPS-Cardio für Laufen, Radfahren, Wandern und weitere Aktivitäten, inklusive
  Live-Karte, Distanz, Dauer und Pace.
- Ernährungstagebuch mit Schnellerfassung, natürlichen Mengenangaben,
  Mahlzeiten, Makros und Mikro-Nährstoffen, eigenen Lebensmitteln, Suche,
  Barcode, optionaler Foto-Analyse und Mahlzeitenvorlagen.
- Lokale Gesundheits- und Körpererfassung ohne Garmin. Garmin-Status,
  Endpunktberichte und Aktivitätsdetails erscheinen nur als optionaler
  Zusatzbereich; Teilausfälle werden nicht als vollständiger Erfolg gemeldet.
- Verständlich getrennte Einstellungen für Profil, VRTX-Konto und
  Synchronisation, Garmin, Erinnerungen und Darstellung.
- Android-Home-Screen-Widgets sowie Trainings- und Wassererinnerungen.

## Konten und lokale Daten

Der lokale Modus speichert in einer eigenen SQLite-Datenbank. VRTX- und
Garmin-Konten verwenden identitätsspezifische Datenbankdateien. Bestehende
Installationen behalten ihre bisherige Datei. Abmelden oder Garmin trennen
löscht keine lokalen Daten. Beim späteren Hinzufügen eines Kontos werden lokale
Daten nicht automatisch in dieses Konto übertragen; die Oberfläche weist vor
dem Wechsel ausdrücklich darauf hin.

Das JWT wird nach der Migration aus SharedPreferences in den plattformsicheren
Schlüsselspeicher verschoben. Server-seitige Garmin-Tokens bleiben verschlüsselt.
Die Drift-Migration von Version 1 auf 2 und die additiven Postgres-Migrationen
bis Version 3 sind durch Tests mit Bestandsdaten abgedeckt.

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

## Qualitätsstand am 27.12.2026

- Flutter 3.50.4: `flutter analyze --no-fatal-infos` ohne Errors oder Warnings;
  34 Info-Befunde `deprecated_member_use` (Material-Import und
  `GlobalMaterialLocalizations`).
- Flutter: 82 von 82 Tests bestanden.
- Backend: TypeScript-Prüfung und Build erfolgreich, 50 von 50 Tests bestanden.
- Visuelle Suite: 72 von 72 Tests und 88 hash-identische Goldens im
  Wiederholungslauf. Der Toolchain-Vergleich prüfte 88 Paare metrisch und in
  zehn Kontaktabzügen sichtbar; 16 waren byteidentisch, bei 72 zeigten sich
  ausschließlich geringfügige Rasterungsdifferenzen ohne Layout-, Inhalts-
  oder Farbänderung. Hell und Dunkel sowie 375, 768, 1024 und 1440 px
  sind abgedeckt.
- Android: Release-APK und App Bundle wurden mit dem dedizierten Schlüssel
  erzeugt. Signatur, Paketmetadaten, Zipalign und die 16-KB-Ausrichtung der
  arm64-Bibliotheken sind statisch geprüft.
- Actionlint prüft sämtliche Workflows ohne Befund.
- Nicht ausgeführt: native Laufzeittests auf einem physischen Android-Gerät und
  unter Windows sowie ein Garmin-Livetest mit echten Zugangsdaten. Statische
  Artefaktprüfungen und Widget-Tests ersetzen diese Prüfungen nicht.

## Releases und Selbsthosting

APK, App Bundle sowie portable Windows-ZIP- und Setup-EXE-Pakete werden über
GitHub Actions für Tags `v*` erzeugt. Selbsthosting und Pflichtvariablen sind in
`SELFHOSTING.md` beschrieben.

Der freigegebene Stand ist App 1.1.0+110 und Server 1.1.0. Android-APK und App
Bundle verwenden denselben dedizierten privaten Release-Schlüssel. Die
Schlüsseldaten liegen nicht im Repository. Produktion und Downloads-Hub sind
nicht Bestandteil dieser Freigabe.

### Android-Installation

1. Die APK aus dem GitHub Release `v1.1.0` auf das Android-Gerät übertragen.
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
