# Selbsthosting

Der VRTX Tracker besteht aus der nativen App für Android und Windows, einem
Backend mit Node.js und Postgres sowie einem internen Valhalla-Routing-Dienst.
Garmin, KI und OpenFoodFacts sind optionale Datenquellen. Der lokale Modus
benötigt kein Backend.

## Voraussetzungen

- Docker mit Compose-Plugin
- Ein Reverse-Proxy mit HTTPS, im Referenzaufbau Cloudflare-Tunnel
- Für Routing der unter deploy/VALHALLA.md dokumentierte Tile-Bestand

## Betrieb

1. Ordner deploy/docker-compose.yaml und eine .env daneben mit Rechten 600:

   ```
   JWT_SECRET=<langer zufälliger Wert, mindestens 32 Zeichen>
   ENCRYPTION_KEY=<optionaler getrennter Schlüssel, sonst leer>
   PGPASSWORD=<langer zufälliger Wert>
   PGUSER=vrtx
   PGDATABASE=vrtx
   APP_VERSION=2.1.0
   GIT_SHA=<commit>
   VISION_API_URL=https://api.mistral.ai/v1/chat/completions
   VISION_API_KEY=<Schlüssel oder leer lassen>
   VISION_MODEL=mistral-small-latest
   VISION_TIMEOUT_MS=110000
   TEXT_AI_API_URL=https://api.mistral.ai/v1/chat/completions
   TEXT_AI_API_KEY=<separater Schlüssel oder leer für VISION_API_KEY>
   TEXT_AI_MODEL=mistral-small-latest
   VALHALLA_URL=http://vrtx-valhalla:8002
   VALHALLA_ALLOWED_HOSTS=vrtx-valhalla
   VALHALLA_TIMEOUT_MS=20000
   ```

   Ohne KI-Schlüssel bleiben die manuellen Funktionen und der Serverstart
   erhalten. KI-Endpunkte melden ihre fehlende Konfiguration ausdrücklich.

2. Valhalla zunächst nach deploy/VALHALLA.md bauen. Der Dienst erhält keinen
   öffentlichen Port. Erst danach den Stack starten:

   ```
   docker build -t vrtx-tracker-api:latest server/
   docker compose up -d
   ```

3. Health prüfen: GET /api/ping antwortet mit Version und SHA.
   GET /api/routing/status benötigt außerdem eine authentifizierte Sitzung.

## Wichtige Regeln

- JWT_SECRET muss mindestens 32 Zeichen lang sein, sonst startet der
  Server nicht (harte Prüfung in der Konfiguration).
- JWT_SECRET niemals ändern, solange Garmin-Tokens gespeichert sind und
  kein ENCRYPTION_KEY gesetzt ist. Die Zugangsdaten sind mit einem daraus
  abgeleiteten Schlüssel verschlüsselt. Mit gesetztem ENCRYPTION_KEY
  (empfohlen) hängt die Verschlüsselung an diesem eigenen Schlüssel;
  bereits gespeicherte Werte bleiben per Fallback auf die alte Ableitung
  lesbar, neu gespeicherte Werte nutzen den neuen Schlüssel.
- Postgres-Daten liegen im Bind-Mount des Service vrtx-db. Vor Migrationen oder
  Deploys ist ein Custom-Format-Dump mit pg_dump und SHA-256-Nachweis nötig.
- APP_VERSION und GIT_SHA in der Stack-.env müssen zum gebauten Image passen.
  Die env_file-Werte überschreiben sonst die Image-Umgebung.
- VALHALLA_URL ist durch eine Host-Allowlist begrenzt. Kein öffentlicher
  Valhalla-Port, kein Cloudflare-Ingress und keine öffentliche Nominatim-Suche.
- Der Server liest Garmin-Daten und verarbeitet ausdrücklich freigegebene
  Write-Back-Jobs. Fehler und Teilausfälle bleiben sichtbar. Ein automatischer
  Neu-Login ohne Tokens findet niemals statt.
- VISION_TIMEOUT_MS und VALHALLA_TIMEOUT_MS begrenzen Upstream-Anfragen. Die App
  verwirft lokale Eingaben bei einem Timeout nicht.

## Migration und Rollback

- Schema 7 (F6, Auth-Lebenszyklus) migriert PostgreSQL additiv von 6 auf 7:
  neue Spalte `users.token_version` (Default 0) und neue Tabelle
  `refresh_tokens` (nur Hashes). Bestehende Konten, Access-Tokens und
  verschlüsselte Garmin-Tokens bleiben ohne Zutun gültig.
- Release 2.1.0 migriert lokales Drift und PostgreSQL additiv von Schema 5 auf 6.
  Neu sind unter anderem Cardio-Pläne, Routen und Readiness-Checks. Bestehende
  Trainings-, Satz-, Cardio- und Mahlzeiten-Daten erhalten kompatible Defaults.
- Vor dem produktiven Deploy den Dump in einer isolierten Instanz ohne öffentliche
  Ports wiederherstellen, die Migration ausführen und Schemaversion sowie alle
  Bestandszählungen vergleichen. Den destruktiven Migrationstest dafür nicht
  verwenden.
- Vor dem Deploy ein Rollback-Image-Tag des bisherigen Live-Standes setzen.
  Eine produktive Datenbank-Rücksicherung erfolgt nicht automatisch, sondern
  erst nach gesonderter Ursachenprüfung aus dem geprüften Dump.
- Valhalla besitzt einen eigenen dokumentierten Backup- und Rollback-Pfad.
  Runtime-Dateien und PBF-Stand gemeinsam sichern.
- Nach dem Deploy muss GET /api/ping HTTP 200 mit APP_VERSION 2.1.0 und dem
  finalen Short-SHA liefern. Container-Health allein reicht nicht.
