# VRTX Tracker

Native Fitness-App für Training, GPS-Cardio, Ernährung und Gesundheit. Flutter
für Android und Windows, lokaler Drift-/SQLite-Datenbestand, optionales eigenes
Backend mit Node.js, TypeScript und Postgres. Garmin ist eine optionale
Anmelde- und Datenquelle, niemals eine Voraussetzung für die App.

## Drei Zugänge

1. Mit Garmin: Garmin-E-Mail und Passwort direkt am Willkommensbildschirm,
   einschließlich MFA. Der Codeschritt erklärt den gemeldeten Übertragungsweg;
   bei E-Mail verweist er ausdrücklich auf die hinterlegte Adresse und das
   Postfach. Ein vorhandenes Garmin-Konto wird gefunden oder ein neues
   VRTX-Konto angelegt. Für die spätere Anmeldung ohne Garmin kann ein
   separates VRTX-Passwort hinterlegt werden.
2. Mit VRTX-Konto: Über „Ohne Garmin fortfahren“ stehen Anmeldung und
   Registrierung mit E-Mail und Passwort bereit. Die Server-Adresse bezeichnet
   das eigene VRTX-Backend, nicht Garmin. Sie wird vor dem ersten Request
   validiert und gespeichert.
3. Nur auf diesem Gerät: Kein Konto, kein Server und keine Netzwerkverbindung
   erforderlich. Alle lokalen Funktionen und das Onboarding bleiben verfügbar.

Nach der Anmeldung führt ein fünfstufiges Onboarding durch Profil und Hauptziel,
Trainingserfahrung und Trainingstage, Körperdaten, Ernährungsstil sowie
Kalorienziel und modusspezifischen Abschluss. Das Onboarding lässt sich später wiederholen.

Nach einem Garmin-Login werden ein zuverlässiger Name und die späteste
plausible Wiegung als editierbare Vorschläge mit Herkunft und Wiegedatum
angezeigt. Fehlende Angaben bleiben Pflichtfelder. Ein Vorschau-Fehler
beendet den Login nicht. Lokale Profile werden durch einen additiven
Snapshot bei Kontowechsel und Neustart von Kontoprofilen getrennt.

Bei SMS und Authenticator zeigt der MFA-Schritt den jeweils passenden Hinweis.
Fehlt eine verwertbare Methodenangabe oder ist das Backend älter, erscheint
ein neutraler Text ohne geratenen Kanal. Dasselbe Verhalten gilt beim
Verknüpfen von Garmin in den Einstellungen.

## Funktionen

- Personalisierte Startseite mit Tagesbudget, Garmin-Gesamtverbrauch, Mahlzeiten,
  Makros, geplantem Training, Körperdaten, Wasser und letzten Aktivitäten.
  Garmin-Kacheln öffnen Vollbilddetails mit Diagramm und vorhandener Historie.
- Trainingsbibliothek, wiederverwendbare Vorlagen, regelbasierter
  Vollbild-Plangenerator mit Ruhetagen und aktive Trainingsleiste. Der
  strukturierte Editor und Player unterstützen Satztypen, Supersätze, Zirkel,
  EMOM und AMRAP. Deutsche Sprachausgaben besitzen Warteschlange, Stopp und
  Wiederholung.
- Adaptive Trainingsempfehlungen auf Basis von Schlaf, Muskelkater, Schmerzen
  und Satzleistung, einschließlich Progressive Overload und Deload. Die
  Empfehlungen sind regelbasiert und keine medizinische Beurteilung.
- GPS-Cardio mit Qualitätsfilter, Live-Karte, Distanz, Dauer und Pace sowie
  Readiness-basierten Cardio-Plänen. Internes Valhalla-Routing für Bayern und
  Österreich liefert Shapes, Manöver, Navigation und reale Distanzabweichung.
- Ernährungstagebuch mit Echtzeit-Suche, natürlichen Mengenangaben, Mahlzeiten,
  Makros und Mikro-Nährstoffen, eigenen Lebensmitteln, Kamera, Barcode, optionaler
  Text- und Foto-Analyse, Mahlzeiten- und Tagesvorlagen sowie skalierbaren
  Rezepten. Automatische Entwürfe bleiben editierbar und mit Quellen gekennzeichnet.
- Vital bündelt lokale Messungen und optionale Garmin-Tagesdaten. Statistiken
  enthält ausschließlich Training. Teilausfälle werden nicht als vollständiger
  Erfolg gemeldet; es werden keine Intrady-Verläufe erfunden.
- Eigener Gewichtsverlauf, verdichtete Schlafphasen und Trainingslast als
  Volumen aus erledigten Sätzen. Fehlende Messwerte werden nicht interpoliert,
  die Formel und Ausschlussregeln der Trainingslast sind sichtbar.
- Einstellungen als Vollbildroute mit sieben fachlichen Gruppen, schmaler
  Bereichsnavigation und breiter Master-Detail-Darstellung für Profil,
  VRTX-Konto und Synchronisation, Garmin, Funktionen und Grenzen, Erinnerungen
  und Darstellung.
- Android-Home-Screen-Widgets mit Garmin-Gesamtverbrauch sowie Trainings- und
  Wassererinnerungen.

## Konten und lokale Daten

Der lokale Modus speichert in einer eigenen SQLite-Datenbank. VRTX- und
Garmin-Konten verwenden identitätsspezifische Datenbankdateien. Bestehende
Installationen behalten ihre bisherige Datei. Abmelden oder Garmin trennen
löscht keine lokalen Daten. Beim späteren Hinzufügen eines Kontos werden lokale
Daten nicht automatisch in dieses Konto übertragen; die Oberfläche weist vor
dem Wechsel ausdrücklich darauf hin.

Das JWT wird nach der Migration aus SharedPreferences in den plattformsicheren
Schlüsselspeicher verschoben. Server-seitige Garmin-Tokens bleiben verschlüsselt.
Die Drift-Migrationen bis zum lokalen Schema 6 (App) und die additiven
Postgres-Migrationen bis Version 7 (Server) sind durch Tests mit
Bestandsdaten abgedeckt.
Tagesvorlagen und deren Einträge werden dabei additiv ergänzt.

## Architektur

```
App (Flutter, Android + Windows)
 ├── Drift/SQLite: lokal führend, alle Kernfunktionen auch offline
 ├── Riverpod für Zustand, Auth-Routing und Onboarding
 └── HTTP gegen das optionale eigene Backend
Server (Node 20, TypeScript strict, Express, Postgres 16)
 ├── VRTX-Konten, Profile und Synchronisation
 ├── Garmin-Login mit MFA, verschlüsselte Tokens und Hintergrundtakt
 └── OpenFoodFacts-Proxy und optionale Vision-Analyse
```

## Qualitätsstand von Release 2.0.0 am 30.12.2026

Flutter: 42/42 Testdateien in getrennten Prozessen mit 212 bestandenen Tests
und 0 übersprungenen Tests. Die Analyse meldet 0 Errors, 0 Warnings und 206
nicht fatale Infos. Zwei visuelle Läufe bestanden jeweils 484 Tests mit 832
stabilen Golden-Hashes und leerem Hash-Diff.

Alle 332 neuen oder geänderten Goldens wurden einzeln klassifiziert und in zwei
dokumentierten Runden tatsächlich sichtgeprüft. Alle 500 unveränderten Dateien
sind durch geöffnete Kontaktbögen oder ältere Sichtnachweise abgedeckt.

Backend: frisches npm ci, TypeScript-Check, Build, 74/74 Tests und npm audit
mit 0 Schwachstellen. PostgreSQL-Migration und isolierte Produktionskopie
bestätigten Schema 5 bei erhaltenen Bestandszählungen. Reale COMMIT- und
ROLLBACK-Proben bestätigten die atomaren Sync-v2-Schreibzugriffe. Actionlint,
git diff --check sowie Gitleaks für Git-Historie und Release-Verzeichnis waren ohne Befund.

Der native Barcode-Ablauf wurde auf dem Android-Emulator mit EAN 4006381333931
einschließlich Kamera-Start, Doppel-Detection, Portionsdialog, Abbruch, Rescan
und Speichern geprüft. Details stehen in RELEASE-NOTES-2.0.0.md.

Physische Android-/Windows-Tests einschließlich Installation und Updatepfad,
echte Android-Benachrichtigung, reale Netzwerkwiederholung und der echte
Garmin-Login bleiben offen. Der Barcode-Nachweis gilt nicht für physische
Hardware oder jeden nativen Foto-/Galerie-Fehlerpfad.

### Stand nach Release 2.1.0 (Januar 2027)

Seit 2.1.0 auf dem Server umgesetzt: Fehlerbehandlung über asyncRoute in
allen Routen (F1), SQL-Fixes in den Ernährungs- und
Mahlzeitenvorlagen-Endpunkten (F2/F5), ein Postgres-Integrationstest für die
Schreib-Endpunkte, Sync-Konfliktregeln mit updated_at-Vergleich und
Tombstone-Abgleich (F7), Pull-Endpunkt und Konto-Export (F4),
Auth-Lebenszyklus mit Refresh-Tokens, Token-Version und getrenntem
Encryption-Key (F6), Konto-Löschung mit Passwort-Bestätigung sowie
angeglichene Vision-Rate-Limits und Login-Timing (F12/F13).

Server-Tests: 133/133 bestanden (npm test im Verzeichnis `server/`).

### Stand nach Release 2.2.0 (Januar 2027)

2.2.0 bringt die Server-Grundlagen aus 2.1.0 in die App: Pull-Client mit
„Daten wiederherstellen“, Konto-Bereich (Passwort ändern, Export, Konto
löschen), lokales JSON-Backup und GPX-Export, Undo-SnackBars an zentralen
Lösch-Stellen, PR-Historie und Scheibenrechner, Einkaufsliste aus Rezepten,
Intervallfasten-Timer und ein i18n-Gerüst (30 migrierte Strings, de/en).
Server-Schema 7 und Drift-Schema 7 (jeweils additive Migrationen).
Die neuen App-Funktionen sind per GitHub-Actions-CI verifiziert
(flutter analyze + 390 Tests), aber noch nicht auf einem echten Gerät
getestet. Details im CHANGELOG.

### Stand nach Release 2.3.0 (Januar 2027)

2.3.0 ergänzt Health Connect als zweite Gesundheits-Datenquelle neben
Garmin (führend bleibt Garmin), die vorbereitete, ohne Server-Konfiguration
inaktive Strava-Anbindung (OAuth + GPX-Upload, Server-Schema 8), das
vollständige Backup-Format v2 (Trainingspläne, Übungsbibliothek,
Einstellungen; Import versteht weiter v1), Datei-Teilen für Export/Backup
sowie gesicherte GPS-Tracking-Entwürfe (Drift-Schema 8). Der
CI-Smoketest klickt die Kernflows auf dem Emulator durch. App-Funktionen
sind per lokaler Flutter-Toolchain und GitHub-Actions-CI verifiziert
(flutter analyze + 422 Tests, Server 143 Tests); **Health Connect und die
übrigen neuen App-Funktionen sind noch nicht auf einem echten Gerät
getestet.** Details im CHANGELOG.

## Releases und Selbsthosting

APK, App Bundle sowie portable Windows-ZIP- und Setup-EXE-Pakete werden über
GitHub Actions für Tags `v*` erzeugt. Selbsthosting und Pflichtvariablen sind in
`SELFHOSTING.md` beschrieben.

Der aktuelle Release-Stand ist App 2.3.0+230 und Server 2.3.0.
Android-APK und App Bundle verwenden denselben dedizierten privaten
Release-Schlüssel. Über den Downloads-Hub werden APK, Windows-Setup und das
portable Windows-ZIP angeboten.

### Android-Installation

1. Die APK aus dem GitHub Release `v2.3.0` auf das Android-Gerät übertragen.
2. Für den verwendeten Browser oder Dateimanager die Installation aus
   unbekannten Quellen einmalig erlauben.
3. Die APK öffnen und die Installation bestätigen.

Wichtig zur Update-Grenze: Android akzeptiert ein Update nur, wenn die bisherige
App mit demselben Schlüssel signiert wurde. Frühere Debug-Builds oder Builds mit
einem anderen Schlüssel können mit dieser APK nicht direkt aktualisiert werden.
In diesem Fall verlangt Android eine Deinstallation. Dabei können lokale
App-Daten verloren gehen; vor einer Deinstallation ist die Datenlage gesondert
zu sichern. Künftige Builds verwenden denselben dedizierten Schlüssel und
ermöglichen dadurch reguläre Updates.

## Wichtige Hinweise

- Der Garmin-Login ist inoffiziell und kann sich durch Garmin ändern. Lokale
  Funktionen bleiben davon unabhängig.
- Eine Play-Store-Veröffentlichung ist nicht Bestandteil dieses Releases.
- Windows-Erinnerungen erscheinen nur, während die App läuft.
