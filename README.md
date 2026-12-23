# VRTX Tracker

Native App für Fitness, GPS-Cardio, Ernährung und Gesundheit mit direkter
Garmin-Anbindung. Flutter für Android und Windows, eigenes Backend mit
Postgres, Selbsthosting über Docker.

## Funktionen

- Startbildschirm als Kommandozentrale: Tagesform, Schritte, Kalorien, Schlaf,
  Body Battery, heutiges Trainingsziel, Kalorienbudget.
- Training: Trainingspläne mit Wochentagen und Übungen (Sätze, Wiederholungen,
  Gewicht, Pausen), Satz-Player mit Pausen-Countdown, Haptik-Dreifachimpuls am
  Pausenende, Wischen zwischen Übungen, Verlauf.
- Cardio: GPS-Aufzeichnung für Laufen, Radfahren, Wandern mit Live-Karte
  (OpenStreetMap), Distanz, Pace, Kalorienschätzung; Vordergrunddienst hält das
  Tracking am Leben.
- Ernährung: Tagebuch mit Mahlzeiten und Makros; Erfassung per Barcode-Scan
  (OpenFoodFacts), Foto des Gerichts (Vision-Analyse) oder Suche und manueller
  Eingabe; eigene Lebensmittel; Gewicht und Wasser.
- Gesundheit: alle Garmin-Werte (Ruhepuls, HRV, Stress, Body Battery, SpO2,
  Atemfrequenz, Etagen, VO2max, Training Readiness, Schlafphasen) mit Verlauf.
- Garmin-Login in der App (inoffizieller Weg über mobile SSO, mit 2FA-Schritt);
  der Server holt die Daten alle 15 Minuten.
- Android-Home-Screen-Widgets: Tagesform, Training heute, Kalorien.
- Benachrichtigungen: Trainings- und Wassererinnerungen auf Android
  (überleben App-Ende und Geräterestart) und Windows (während die App läuft).

## Architektur

```
App (Flutter, Android + Windows)
 ├── Drift/SQLite: lokal führend, alle Daten auch offline nutzbar
 ├── Riverpod für Zustand, HTTP gegen das eigene Backend
 └── Push eigener Daten (Training, Cardio, Ernährung) als Sicherung
Server (Node 20, TypeScript strict, Express, Postgres 16)
 ├── Garmin: Login mit 2FA, Tokens AES-256-GCM-verschlüsselt,
 │           Tages-/Schlaf-/Aktivitätsdaten, 15-Minuten-Hintergrundtakt
 ├── Ernährung: OpenFoodFacts-Proxy, eigene Lebensmittel,
 │              Foto-Analyse über konfigurierbares Vision-Modell
 └── Sync-API für die App, Auth mit bcrypt und HS256-JWT
```

## Releases

APK (Android) und Windows-Pakete (portable ZIP und Setup-EXE) entstehen über
GitHub Actions bei jedem Tag `v*` und hängen automatisch am Release.

## Selbsthosting

Siehe `SELFHOSTING.md`. Kurz: `deploy/docker-compose.yaml` mit Postgres und
dem API-Container, Pflichtvariablen in der `.env` (Rechte 600).

## Wichtige Hinweise

- Der Garmin-Login ist inoffiziell (gleicher Weg wie die Garmin-App-SSO).
  Garmin kann den Ablauf ändern; die App funktioniert ohne Garmin mit allen
  lokalen Funktionen weiter.
- Die APK ist mit dem Debug-Schlüssel signiert (für Selbsthosting ausreichend).
  Für den Play Store wäre ein eigener Keystore zu hinterlegen.
- Erinnerungen auf Windows erscheinen nur, während die App läuft
  (Systemgrenze ohne Hintergrunddienst).
