# Changelog

Alle nennenswerten Änderungen an diesem Projekt werden hier dokumentiert.
Format nach Keep a Changelog, Versionierung nach SemVer.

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
