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
   APP_VERSION=1.0.0
   GIT_SHA=<commit>
   VISION_API_URL=https://api.mistral.ai/v1/chat/completions
   VISION_API_KEY=<Schlüssel oder leer lassen>
   VISION_MODEL=pixtral-12b-2409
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
- Postgres-Daten liegen im Volume der `vrtx-db`; Backups über
  `pg_dump` im Container.
- Der Server meldet sich mit den Garmin-Tokens nur lesend bei Garmin; ein
  automatischer Neu-Login ohne Tokens findet bewusst nie statt.
