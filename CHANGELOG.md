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
