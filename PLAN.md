# Plan: VRTX Tracker (Flutter, nativ)

Datum: 23.12.2026. Auftraggeber: Tim Nagraszus. Ziel: unabhängige native Neu-App
neben dem bestehenden webbasierten VRTX Fitness-Tracker, gleiche Marke VRTX.

## Grundsatzentscheidungen (von Tim bestätigt)

1. Unabhängige Neu-App neben VRTX (Web), kein Migrationsdruck.
2. Garmin-Anbindung über inoffiziellen Login (wie VRTX Web, Paket garminconnect-js,
   zweistufig mit 2FA-Unterstützung). Offizielle Health API bewusst nicht beantragt.
3. Komplettes neues Backend mit eigenem Postgres für die Flutter-App.
4. Marke: weiter VRTX. Akzentfarbe #1E7A4D, Hell-Standard, Dunkel über Einstellungen.

## Warum nativ (Begründung gegenüber der Web-App)

Die TWA-Hülle der Web-App kann kein verlässliches GPS-Tracking im Hintergrund,
keine echten Android-Home-Screen-Widgets mit Live-Daten und keine stabilen
lokalen Benachrichtigungen ohne laufenden Browser. Genau das fordert der Auftrag.

## Architektur

### App (Flutter, Android + Windows)

- Zustand: Riverpod. Datenbank: Drift (SQLite, lokal führend).
- GPS: geolocator mit AndroidSettings und ForegroundNotificationConfig
  (Dauerlauf im Hintergrund ohne Zusatzservice), Karte: flutter_map + OSM.
- Barcode: mobile_scanner (Kamera, Android; Windows nur manuelle Eingabe).
- Foto-Erkennung: image_picker -> Backend-Endpoint -> Vision-LLM.
- Widgets: home_widget, drei native Android-Widgets (Tagesform, Training, Kalorien).
- Benachrichtigungen: Android: flutter_local_notifications (zonedSchedule,
  tägliche Erinnerungen, Boot-Empfang), Windows: local_notifier (nur bei laufender
  App, dokumentierte Begrenzung).
- Sync: lokal führend, Push der eigenen Daten (Training, Cardio, Ernährung) als
  Backup auf den Server, Garmin-Daten werden vom Server gezogen und in Drift
  gecacht. Bidirektionale Konfliktlösung bewusst vertagt (offener Punkt).

### Backend (Node 20, TypeScript strict, Express, Postgres)

- Auth: Register/Login, bcryptjs, eigener HS256-JWT (crypto, ohne jsonwebtoken).
- Garmin: Login + 2FA (Zustand im Speicher, 10 Minuten), Tokens AES-256-GCM
  verschlüsselt in Postgres (Schlüssel aus JWT_SECRET abgeleitet, wie VRTX Web),
  Tagesdaten über usersummary/wellness-Endpunkte, Schlafstufen, Aktivitäten,
  15-Minuten-Timer für Heutig-Daten je Nutzer mit gültigen Tokens.
- Ernährung: OpenFoodFacts-Proxy (Suche + Barcode), eigene Lebensmittel,
  Foto-Analyse über konfigurierbares Vision-Modell (OpenAI-kompatibel, Standard
  Mistral), Nährwert-Normalisierung.
- Sync-Endpunkte für App-Push, Health-Übersicht, Health-/Ping-Endpunkte.
- requireEnv-Muster: harter Abbruch bei fehlenden Pflichtvariablen, keine
  erratenen Standardwerte.

### Infrastruktur

- Repo: Sarkei/vrtx-tracker (privat), kanonischer Workspace auf dem NAS.
- CI: ci.yml (Flutter: pub get, build_runner, analyze, test; Backend: tsc strict,
  Selftests), android.yml (APK), windows.yml (Portable-ZIP + Inno-Setup-EXE),
  alle an Release-Tags v* gebunden für Assets.
- Docker: Multi-Stage-Image (Builder mit npm ci + tsc + esbuild, Runtime mit
  Prod-Abhängigkeiten und Bundle), Compose-Stack mit Postgres 16, Healthcheck
  /api/ping, Health-Poll bestätigt Version und SHA.
- Deploy: gen-deploy.py-Muster (Rollback-Tag zuerst, Bau aus dem Workspace),
  Cloudflare-Tunnel-Ingress + DNS-CNAME, Stack-.env mit Rechten 600.

## Testplan

- App: flutter analyze ohne Befunde, flutter test mit Unit-Tests für e1RM
  (Epley), Kalorienverbrennung (MET), Pace-Formatierung, Makro-Summen,
  TDEE-Berechnung, Haversine-Distanz, Tagesform-Aggregation.
- Backend: tsc --noEmit strict null Fehler, node --test: Krypto-Roundtrip,
  JWT-Signatur und Manipulation, Garmin-Normalisierung an Fixtures,
  Fehlerdatext-Mapping, requireEnv, Route-Smoke mit Fake-Pool.
- Backend-Deploy: Health-Poll liefert Version und SHA; ein echter Endpunkt
  (Register/Login, Ping) wird manuell gegen die Produktion geprüft.
- Release: Beide Workflows bis success, Assets am Release, Downloads-Seite.

## Risiko und Rückweg

- Garmin kann den inoffiziellen Ablauf ändern: Fehlermeldung bleibt sichtbar,
  Tokens bleiben gespeichert, App läuft ohne Garmin weiter (lokale Daten).
  Rückweg: kein Rollback nötig, Nur-Lesen.
- Flutter-Build in CI kann an Versionskonflikten scheitern: Iteration über die
  Actions-Logs, Konkretisierung der Versionen in pubspec.yaml.
- Deploy-Rückweg: Rollback-Image-Tag vor jedem Deploy, compose up --no-build.

## Definition von fertig

CI grün, Backend live und healthy über den Tunnel, Release v1.0.0 mit APK und
Windows-EXE als Assets, jede nutzer Sichtbare Fläche geprüft (Hub-Listung
eingetragen, Icon geprüft), Logbuch und Bericht ehrlich.
