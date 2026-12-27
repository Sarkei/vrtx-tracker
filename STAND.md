# Stand

Datum: 27.12.2026.

## Version und Freigabe

- App: 1.1.2+112 für den Tag v1.1.2.
- Server: 1.1.0, fachlich und produktiv unverändert.
- Android-APK und App Bundle verwenden einen dedizierten privaten
  Release-Schlüssel. Schlüsseldaten sind nicht Bestandteil des Repositories.
- Ein Produktions-Deploy des Backends ist nicht Bestandteil dieses Standes. Das
  Downloads-Hub-Listungssymbol wird separat in Downloads-Hub 1.2.4 aktualisiert.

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
- Zusammenhängende Hantel als App-, Launcher-, Splash-, Windows- und
  Benachrichtigungssymbol. Die kompakte Variante verwendet fünf überlappende
  Formen mit niedrigeren äußeren und höheren inneren Scheiben. Generator-Tests
  prüfen die sichtbare Höhenstaffelung bei 16, 24, 32 und 48 Pixeln. Adaptive
  Icons bleiben innerhalb der Safe Zone.
- Die Benachrichtigungsressource ic_stat_vrtx bleibt durch eine Keep-Regel im
  Release erhalten. Der Android-Workflow prüft ihre Registrierung in APK und AAB.
- Unbekannte Cardio-Arten verwenden das neutrale Symbol Icons.more_horiz statt
  einer fachlich falschen Sportart. Der Windows-Setup verwendet die App-ICO.

## Verifikation am 27.12.2026

- Flutter 3.50.4: flutter analyze --no-fatal-infos ohne Errors oder Warnings;
  35 Info-Befunde deprecated_member_use (Material-Import und
  GlobalMaterialLocalizations).
- Flutter: 83 von 83 Tests bestanden, einschließlich der Cardio-Regression.
- Backend: TypeScript-Check und Build erfolgreich, 50 von 50 Tests bestanden.
- Visuelle Suite: 72 von 72 Tests bestanden. Im Wiederholungslauf blieben alle
  88 Golden-Dateien hash-identisch. Gegenüber dem Ausgangsstand änderten sich
  ausschließlich die acht erwarteten Cardio-Goldens aus 1.1.1.
- Generator-Selbsttests und Idempotenz bestanden. Die sichtbaren Höhenstaffeln
  betragen innen/aussen 4/2 px bei 16, 8/4 px bei 24, 10/6 px bei 32 und 14/8 px
  bei 48 Pixeln. Die Safe-Zone-Maxima liegen bei 305,96 für die Standardform und
  326,73 für die Kompaktform bei einer Grenze von 338.
- Android: Signierte Release-APK und App Bundle 1.1.2+112 in einer isolierten
  Kopie erzeugt. APK-v2-Signatur, AAB-Signatur, Paketmetadaten, Zipalign und
  16-KB-Ausrichtung sind statisch geprüft. ic_stat_vrtx ist erreichbar und in
  APK und AAB registriert.
- Das tatsächliche lokale APK besteht den Pixelvergleich für 20 Launcher-,
  Foreground-, Splash- und Benachrichtigungsgrafiken auf drei Hintergründen.
  Das AAB enthält fünf pixelgleiche Benachrichtigungsgrafiken. Der Kontaktabzug
  des APK wurde in vergrößerter und nativer Rastergröße direkt sichtgeprüft.
- APK und AAB enthalten 88 Glyphen; alle 76 aktiven Referenzsymbole sind
  vorhanden. more_horiz ist enthalten, sports_handball entfernt. Die nicht
  geroutete TrainingScreen und ihre history_outlined-Referenz bleiben unverändert.
- Android-Emulator mit der Release-Smoke-APK: NOTIFICATION_SMOKE_OK. Die
  Benachrichtigung „VRTX Test“ erscheint mit Kanal vrtx_sonst und der Ressource
  drawable/ic_stat_vrtx. Statusleiste und Benachrichtigungszentrale wurden nach
  dem ausdrücklichen Öffnen der Zentrale wirklich sichtgeprüft. Kein FATAL
  EXCEPTION.
- Actionlint und git diff --check ohne Befund. Gitleaks ohne Befund für 245
  VRTX-Working-Tree-Dateien und die gesamte Git-Historie.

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
- Restliche fachliche Abnahme aus PLAN-2.0. Release 1.1.2 ist kein abgeschlossener
  2.0-Release.
- Vor einem Produktions-Deploy: Postgres-Backup, Bestandsinstallations-Test und
  Rollback-Image-Tag sowie eine separate ausdrückliche Freigabe.
- Fachlich weiterhin offen: Strava-Export, vollständiger mehrgeräteübergreifender
  Pull und Konfliktlösung, Play-Store-Freigabe und Apple-Plattform.
- Die Klassifizierung des portablen VRTX-ZIP im Downloads-Hub bleibt ein
  separater Auftrag.
