# Interner Valhalla-Betrieb für VRTX 2.1.0

Stand: 31.12.2026. Valhalla berechnet Routen ausschließlich über das interne
Compose-Netz. Der Dienst besitzt keinen Host-Port und keinen Cloudflare-Ingress.
Die API erlaubt standardmäßig nur den Host vrtx-valhalla.

## Gepinnter Stand

- Image: ghcr.io/valhalla/valhalla-scripted@sha256:f97373a92119a7addbd59d7dbf074a16bcebb518d1b65849639ecdc1d196c6ee
- Datenstand der Extrakte: 30.12.2026, 21:21:26 UTC
- Merge: Bayern und Österreich mit Osmium 1.15.0, ein Root-PBF
- Laufzeit: use_tiles_ignore_pbf=True, force_rebuild=False, vier Server-Threads
- Limits: acht CPUs, 24 GiB RAM, 512 PIDs, rotierende lokale Logs
- Elevation, Transit und externe Default-Speeds sind deaktiviert

Quellen und MD5:

- quellen/bayern-261230.osm.pbf: 1df19882017350ded466c581d390fd28
- quellen/austria-261230.osm.pbf: 279c07e474f0be30de2ec12fb5eac441
- bayern-oesterreich-261230.osm.pbf: 903ebfb27c93eb0aa9b467fc18cdf0fa

Beide Ausgangsdateien besitzen denselben Replication-Timestamp. Der Merge
enthält 168585177 Knoten, 21414757 Wege und 324555 Relationen. Durch die
Grenzüberschneidung wurden doppelte Objekte zusammengeführt. Der Merge-Header
übernimmt timestamp und osmosis_replication_timestamp ausdrücklich mit dem
oben genannten Wert. Die Abdeckung reicht ungefähr von 8,65 bis 18,35 Grad
östlicher Länge und 46,20 bis 51,20 Grad nördlicher Breite. Routen außerhalb
dieser Abdeckung sind nicht verfügbar und dürfen nicht als erfolgreiche
Berechnung dargestellt werden.

## Erstbau und Aktualisierung

Die Quellen liegen bewusst im Unterordner quellen. Das scripted Image liest nur
/custom_files/*.pbf. Im Root darf daher genau ein gemergtes PBF liegen. Mehrere
PBFs direkt an Valhalla zu übergeben wird von den Valhalla-Projektdokumenten
nicht empfohlen.

1. Neue Extrakte mit gleichem Datum herunterladen und deren MD5 sowie Header
   mit osmium fileinfo prüfen. Niemals Extrakte unterschiedlicher Datenstände
   mischen.
2. Mit Osmium in eine neue, datierte Datei mergen. timestamp und
   osmosis_replication_timestamp explizit aus dem geprüften gemeinsamen
   Quellenstand setzen. Die Ausgangsdateien in quellen behalten.
3. Vor dem Bau valhalla.json, valhalla_tiles.tar, admins.sqlite,
   timezones.sqlite und file_hashes.txt sichern. Den Runtime-Container stoppen.
4. Falls timezones.sqlite fehlt, diese einmal separat mit dem im Image
   enthaltenen valhalla_build_timezones erzeugen. Nur dieser Schritt lädt die
   offizielle timezone-boundary-builder Quelle 2026f nach. Danach SQLite
   Integrity-Check und Zeilenzahl prüfen. Für diesen Stand wurden 304 Zeilen
   und SHA-256 ac04ae8295fd05d8bfebb6dbaf4af5db05b0cd72dc8cd56550483316c7ea08fb
   nachgewiesen.
5. Den Tile-Bau als eigenen Container ohne Netzwerk und ohne Ports ausführen.
   Beim Erstbau force_rebuild=False, bei einem Update force_rebuild=True
   verwenden. serve_tiles=False sorgt für einen sauberen Exit-Code nach dem Bau.
6. Exit-Code 0, neue valhalla_tiles.tar sowie file_hashes.txt prüfen. Erst danach
   den Runtime-Stack starten. Der Runtime-Betrieb ignoriert PBF-Wechsel und
   baut nicht ungeplant bei jedem Neustart neu.

Der initiale Tile-Bau für diesen Stand verwendete acht CPUs, 24 GiB RAM,
--network none, build_admins=True, build_time_zones=True, build_elevation=False,
build_transit=False, use_default_speeds_config=False und serve_tiles=False.
Die geprüfte timezones.sqlite lag bereits vor, daher war kein Netzwerk nötig.

## Betrieb und Updates

- compose up -d vrtx-valhalla startet den gepinnten Runtime-Container.
- Der Healthcheck verlangt HTTP /status mit einem positiven
  tileset_last_modified. Valhalla 3.9.3 liefert kein has_tiles mehr.
- GET /api/routing/status benötigt ein VRTX-Login und zeigt Version, Kartenstand
  und Attribution. Bei fehlendem has_tiles gelten ein positiver
  tileset_last_modified zusammen mit available_actions=route als Tile-Nachweis.
  Ein explizites has_tiles=false bleibt maßgeblich. Ein fehlender Kartenstand
  wird nicht durch einen geratenen Wert ersetzt.
- Für ein Update gilt der obige Bauablauf. file_hashes.txt hasht bei diesem
  Image die Dateipfade, nicht verlässlich die Dateiinhalte. Es ist daher kein
  Ersatz für datierte Dateien, MD5-Prüfung und force_rebuild beim bewussten
  Update.
- Image-Updates erfolgen nur nach separater Prüfung und neuem Digest. Watchtower
  ist für Valhalla deaktiviert.

## Backup und Rollback

Die produktive Postgres-Sicherung ersetzt kein Valhalla-Backup. Sichern Sie vor
jedem Tile-Update mindestens valhalla.json, valhalla_tiles.tar, admins.sqlite,
timezones.sqlite und file_hashes.txt sowie die verwendete PBF und ihre MD5.
Die Quellen unter quellen können aus den datierten Geofabrik-Extrakten und dem
dokumentierten Merge reproduzierbar neu erzeugt werden.

Für ein Rollback Runtime-Container stoppen, die gesicherten Runtime-Dateien
zurückkopieren und denselben gepinnten Image-Digest starten. Anschließend
/status und eine echte kurze Route mit Shape, Manövern und realer Distanz
prüfen. Ein alter API-Stand allein macht neue Routendaten nicht ungeschehen.

## Karten- und Routinggrenzen

Online-Basemap-Kacheln und gespeicherte Routen-Shapes sind getrennt. Gespeicherte
Shape- und Manöverdaten bleiben ohne Basemap nutzbar. Es gibt keine öffentliche
Nominatim-Autovervollständigung und keine ungeklärte Bulk-Nutzung von OSM-Kacheln.
Eine Zieldistanz ist eine Suchvorgabe. Angezeigt werden müssen die tatsächliche
Distanz und ihre Abweichung.

OpenStreetMap-Daten stehen unter ODbL. Die App und API führen die Attribution
"© OpenStreetMap-Mitwirkende, ODbL". Beim Vertrieb oder einer öffentlichen
Kartenanzeige sind die Bedingungen unter https://www.openstreetmap.org/copyright
zu beachten.
