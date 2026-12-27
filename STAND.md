# Stand

Datum: 27.12.2026.

## Version und Freigabe

- App: 1.1.0+110.
- Server: 1.1.0.
- Status: freigegebener Release-Stand für das GitHub Release `v1.1.0`.
- Android-APK und App Bundle verwenden einen dedizierten privaten
  Release-Schlüssel. Schlüsseldaten sind nicht Bestandteil des Repositories.
- Produktions-Deploy und Downloads-Hub-Eingriffe sind nicht freigegeben. Das
  produktive System wurde durch diesen Arbeitsstand nicht verändert.

## Umgesetzt

- Zentraler Einstieg mit Garmin-Login und MFA sowie VRTX-Registrierung,
  VRTX-Login und rein lokaler Nutzung.
- Vierstufiges Onboarding, personalisiertes Profil, Kalorienziel und
  identitätsspezifische lokale Datenbanken.
- Trainingsbibliothek, wiederverwendbare Vorlagen, regelbasierter Plangenerator,
  persistent angelegte Trainingseinheiten, Resume über die aktive
  Trainingsleiste und unmittelbares Speichern offener Satzänderungen.
- Adaptive, regelbasierte Empfehlungen nach Training mit Schlaf, Muskelkater,
  Schmerzen und Satzleistung einschließlich Progressive Overload und Deload.
- Ernährungstagebuch mit Schnellerfassung, deterministischem Mengenparser,
  Bearbeiten, Verschieben, Löschen, Mikro-Nährstoffen, Portionen und
  Mahlzeitenvorlagen.
- Reale dateibasierte Drift-Migration von Schemaversion 1 auf 2 sowie additive
  Postgres-Migrationen bis Version 3 mit Update-, Delete- und Tombstone-Sync.
- Garmin-Sync mit Endpunktberichten, inkrementeller Historie, begrenzten
  Aktivitätsdetails und bestandsschonender Persistenz. Technischer Abbruch,
  fachlicher Teilausfall und vollständiger Erfolg werden getrennt angezeigt.
- Garmin-Status und Aktivitätskarten mit Herzfrequenz und gefilterten Details;
  bestehende Werte bleiben bei Teilausfällen sichtbar.
- Dark-Lab-Farbsystem mit Graphit und Voltgrün #C7F464 sowie responsiver
  Navigation und aktiver Trainingsleiste.

## Verifikation am 27.12.2026

- Flutter-Analyse: keine Befunde.
- Flutter: 82 von 82 Tests bestanden.
- Backend: TypeScript-Check und Build erfolgreich, 50 von 50 Tests bestanden.
- Visuelle Suite: 72 von 72 Tests bestanden und 88 Goldens hash-identisch. Zwei
  Reviewrunden über 24 Kontaktabzüge sind dokumentiert, ohne offenen visuellen
  Befund.
- Die Tests umfassen unter anderem die echte V1-zu-V2-Migration, Training und
  Resume, Save-Flush vor Feedback, Ernährung bei 320 px, Garmin-Parser,
  Garmin-Teilausfälle, Historien-Skip und bestandsschonende Persistenz.
- Android: Release-APK und App Bundle mit dem dedizierten Schlüssel erzeugt.
  APK-v2-Signatur, AAB-Signatur, Paketmetadaten, Zipalign und 16-KB-Ausrichtung
  der arm64-Bibliotheken sind statisch geprüft.
- Actionlint meldet für sämtliche Workflows keine Befunde; `git diff --check`
  ist sauber.

## Installation und Update-Grenze

- Die APK ist für eine direkte Android-Installation vorgesehen. Eine
  Play-Store-Veröffentlichung ist nicht Bestandteil des Releases.
- Ein Update setzt unter Android dieselbe Signatur voraus. Frühere Debug-Builds
  oder anders signierte Bestandsbuilds können nicht direkt überschrieben werden.
  Vor einer erforderlichen Deinstallation müssen lokale Daten gesondert
  gesichert werden, weil kein automatischer Export Teil dieses Releases ist.

## Offene Punkte

- Installation und nativer Laufzeittest auf Tims physischem Android-Gerät,
  einschließlich des Updatepfads ab künftigen gleich signierten Builds.
- Nativer Windows-Laufzeittest für diesen genauen Stand.
- Echter Garmin-Livetest mit freiwillig bereitgestellten Zugangsdaten durch Tim.
- Restliche fachliche Abnahme aus PLAN-2.0. Release 1.1.0 ist kein abgeschlossener
  2.0-Release.
- Vor einem Produktions-Deploy: Postgres-Backup, Bestandsinstallations-Test und
  Rollback-Image-Tag sowie eine separate ausdrückliche Freigabe.
- Downloads-Hub-Symbolabgleich und ein etwaiges Hub-Deployment benötigen eine
  eigene Freigabe.
- Fachlich weiterhin offen: Strava-Export, vollständiger mehrgeräteübergreifender
  Pull und Konfliktlösung, Play-Store-Freigabe und Apple-Plattform.
