# Selbsthosting

Der VRTX Tracker besteht aus der App (Android/Windows) und einem kleinen
Backend, das Garmin-Daten hält, die Foto-Analyse vermittelt und die
Sicherung der App-Daten übernimmt.

## Voraussetzungen

- Docker mit Compose-Plugin
- Ein Reverse-Proxy mit HTTPS (im Referenzaufbau: Cloudflare-Tunnel)

## Betrieb

1. Ordner `deploy/docker-compose.yaml` und eine `.env` daneben (Rechte 600):

   ```
   JWT_SECRET=<langer zufälliger Wert>
   PGPASSWORD=<langer zufälliger Wert>
   PGUSER=vrtx
   PGDATABASE=vrtx
   APP_VERSION=2.0.0
   GIT_SHA=<commit>
   VISION_API_URL=https://api.mistral.ai/v1/chat/completions
   VISION_API_KEY=<Schlüssel oder leer lassen>
   VISION_MODEL=mistral-small-latest
   VISION_TIMEOUT_MS=110000
   ```

   Ohne `VISION_API_KEY` läuft alles außer der Foto-Analyse (der Endpunkt
   antwortet dann mit einer klaren Meldung).

2. Image bauen (aus dem Repository, nicht aus einer Kopie):

   ```
   docker build -t vrtx-tracker-api:latest server/
   docker compose up -d
   ```

3. Health prüfen: `GET /api/ping` antwortet mit Version und SHA.

## Wichtige Regeln

- `JWT_SECRET` niemals ändern, solange Garmin-Tokens gespeichert sind: die
  Zugangsdaten sind mit einem daraus abgeleiteten Schlüssel verschlüsselt.
- Postgres-Daten liegen im Bind-Mount des Service vrtx-db beziehungsweise des
  Containers vrtx_tracker_db. Vor Migrationen oder Deploys ist ein
  Custom-Format-Dump mit pg_dump und SHA-256-Nachweis erforderlich.
- APP_VERSION und GIT_SHA in der Stack-.env müssen zum gebauten Image passen.
  Die env_file-Werte überschreiben sonst die Image-Umgebung.
- Der Server liest Garmin-Daten und verarbeitet ausdrücklich freigegebene
  Write-Back-Jobs für Gewicht, Wasser, Körperfett, Training, Cardio und
  Ernährung. Ernährung über Garmin erfordert Garmin Connect+. Fehler und
  Teilausfälle bleiben sichtbar. Ein automatischer Neu-Login ohne Tokens findet
  niemals statt.
- VISION_TIMEOUT_MS begrenzt die Serveranfrage, standardmäßig auf 110000 ms.
  Die App verwendet ein eigenes Zeitlimit von 120 Sekunden und meldet Timeouts
  verständlich, ohne lokale Eingaben zu verwerfen.

## Migration und Rollback

- Release 2.0.0 migriert PostgreSQL additiv von Schema 4 auf 5. Neu sind
  tages_vorlagen, tages_vorlagen_items und tages_vorlagen_items_vorlage.
- Vor dem produktiven Deploy Dump wiederherstellen, Migration auf der Kopie
  ausführen und Schemaversion sowie sämtliche Bestandszählungen vergleichen.
  Der vorhandene destruktive Migrationstest ist dafür nicht zu verwenden.
- Vor dem Deploy ein Rollback-Image-Tag des bisherigen Live-Standes setzen.
  Die additive Migration erlaubt grundsätzlich den alten Server mit Schema 5.
  Eine produktive Datenbank-Rücksicherung erfolgt nicht automatisiert, sondern
  erst nach gesonderter Ursachenprüfung aus dem geprüften Dump.
- Nach dem Deploy muss GET /api/ping HTTP 200 mit APP_VERSION 2.0.0 und dem
  finalen Short-SHA liefern. Container-Health allein reicht nicht.
