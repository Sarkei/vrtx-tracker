# Plan: VRTX Tracker 1.1, Zugang und Personalisierung

> Historischer Planungsstand. Verbindlich ist STAND.md. Commit, Push, Tag und
> GitHub Release v1.1.0 wurden am 27.12.2026 ausdrücklich freigegeben;
> Produktions-Deploy und Downloads-Hub-Eingriffe bleiben ausgeschlossen.

Datum: 25.12.2026. Auftraggeber: Tim Nagraszus.
Status: umgesetzt und verifiziert am 25.12.2026. Kein Deploy, kein Release,
kein Push und kein Tag ohne ausdrückliche Freigabe.

## 1. Ausgangsbefund

Die bisherige App startet direkt in die AppShell. Es gibt kein zentrales Auth-
oder Onboarding-Gate. Garmin-Login und „Server und Konto“ liegen tief in den
Einstellungen. Die Garmin-Routen setzen bereits ein VRTX-JWT voraus. Dadurch
entsteht ein Henne-Ei-Problem: Ohne vorheriges VRTX-Konto kann sich niemand per
Garmin anmelden, und ohne Garmin wirkt die App leer.

Weitere Befunde: „Hallo Tim“ und die Versionsnummer sind fest verdrahtet,
Einstellungen werden asynchron nachgeladen, ohne dass die Oberfläche einen
Initialisierungszustand kennt, das JWT liegt unverschlüsselt in
SharedPreferences, die Server-URL wird erst nach dem Login gespeichert, und die
Gesundheitsseite ersetzt ohne Garmin fast den gesamten Inhalt durch eine
Sackgasse. Der Backend-Testscript führt wegen „node --test test/" null Tests aus;
der explizite Glob lauf hat 25 von 25 Tests bestanden.

Baseline: Repo Sarkei/vrtx-tracker, Branch main, HEAD
9b5e15abd067d924436501e87b53a306483bdb47, Arbeitsbaum sauber. Flutter-Analyse
und 21 Flutter-Tests sowie Backend-Check und 25 Backend-Tests sind grün.
Produktiv läuft weiterhin unverändert Version 1.0.0 beziehungsweise App 1.0.1.

## 2. Bestätigte Produktentscheidungen

1. Der erste Bildschirm bietet die Anmeldung mit dem Garmin-Konto an.
2. Darunter steht „Ohne Garmin fortfahren“. Dieser Weg bietet ein VRTX-Konto
   mit Registrierung/Login oder die rein lokale Nutzung ohne Server.
3. Garmin kann damit der primäre App-Login sein. Diese Entscheidung wird
   umgesetzt, obwohl eine entkoppelte Verbindung robuster wäre. Als Ausgleich
   erhält jedes Garmin-Konto einen Wiederherstellungsweg über ein später
   verknüpfbares VRTX-Passwort.
4. Ein gemeinsames Onboarding erfasst Anzeigename, Ziel, Trainingserfahrung,
   Trainingstage sowie Körperdaten. Der letzte Schritt unterscheidet Garmin,
   VRTX-Konto und lokale Nutzung.
5. Start, Gesundheit, Training, Cardio und Ernährung bleiben ohne Garmin voll
   nutzbar. Garmin-Daten sind eine optionale Erweiterung, kein Zugangstor.
6. Die vorhandene VRTX-Markenwelt bleibt: Akzent #1E7A4D, Dunkel-Akzent
   #57B887, Hell-Standard, dunkle Oberfläche #0D1210, Kartenradius 16 und
   Buttons mit Radius 12. Die neuen Abläufe erhalten eine ruhige, hochwertige
   native Gestaltung statt einer Ansammlung gleichförmiger Karten.

## 3. Zielarchitektur

### 3.1 Zentraler App-Einstieg

main.dart zeigt nach dem asynchronen Laden der Einstellungen einen kurzen
Initialisierungszustand und verteilt dann eindeutig:

- kein Auth-Modus: Welcome-/Anmeldebereich;
- Auth-Modus vorhanden, Onboarding unvollständig: Onboarding;
- Onboarding abgeschlossen: AppShell.

Benachrichtigungen, Sync und Garmin-Abfragen starten erst nach diesem Gate und
nur in dem für den Modus geeigneten Umfang. Der lokale Modus benötigt weder
Server-URL noch Token.

Neue beziehungsweise maßgeblich geänderte App-Dateien:

- lib/main.dart: Initialisierung und zentrales Routing;
- lib/core/profil.dart: Profilmodell, Ziele, Validierung, Kalorienziel;
- lib/core/version.dart: eine gemeinsame sichtbare App-Version;
- lib/state/settings.dart: Auth-Modus, Profil, Onboarding, sichere Token-Ablage
  und Migration bestehender Installationen;
- lib/state/app_state.dart: kontospezifische lokale Datenbank und Sync-Guard;
- lib/data/api.dart: Garmin-App-Login, MFA-Flow-ID, Profil- und Passwort-Routen;
- lib/data/db.dart: öffnen einer identitätsspezifischen SQLite-Datei;
- lib/ui/auth/anmeldung_screen.dart: Garmin-Login, MFA, VRTX-Login/
  Registrierung und lokale Nutzung;
- lib/ui/onboarding/onboarding_screen.dart: validierter mehrstufiger Flow;
- lib/ui/common.dart: wiederverwendbare Marken- und
  Inhaltsbausteine;
- lib/ui/start/start_screen.dart: personalisierte, lokal zuerst funktionierende
  Tagesübersicht;
- lib/ui/gesundheit/gesundheit_screen.dart: lokale Körper- und Aktivitätsdaten
  plus optionaler Garmin-Bereich;
- lib/ui/einstellungen/einstellungen_screen.dart: verständliche Bereiche Profil,
  VRTX-Konto und Sync, Garmin, Erinnerungen, Darstellung;
- lib/ui/shell.dart sowie die übrigen sichtbaren Bereiche: konsistente
  Überschriften, Abstände, Leerzustände und Handlungsoptionen.

### 3.2 Konten und Garmin

Das Backend erhält neue unauthentifizierte Routen:

- POST /api/auth/garmin: Garmin-Zugangsdaten prüfen; bei MFA eine zufällige,
  kurzlebige Flow-ID zurückgeben; bei Erfolg VRTX-JWT und Profil zurückgeben;
- POST /api/auth/garmin/mfa: Flow-ID und Code prüfen, Flow nach Erfolg
  invalidate, VRTX-JWT und Profil zurückgeben.

Die bisherigen authentifizierten Routen /api/garmin/login und
/api/garmin/mfa bleiben dem ausdrücklichen Verknüpfen innerhalb eines bereits
angemeldeten VRTX-Kontos vorbehalten. Sie verwenden denselben Flow-ID-Mechanismus.

Kontoregeln:

- Ein erfolgreicher Garmin-Login sucht zuerst über die gespeicherte
  garmin_email. Ein Treffer meldet genau dieses Konto an.
- Existiert nur ein VRTX-Passwortkonto mit derselben E-Mail, erfolgt keine
  stille Übernahme. Die Antwort verlangt den angemeldeten Link-Flow.
- Existiert kein Konto, wird ein Garmin-Konto mit nullable passwort_hash
  angelegt. Garmin-Zugangsdaten werden nicht in der VRTX-Datenbank gespeichert;
  nur die verschlüsselten Garmin-Tokens werden abgelegt.
- Ein Garmin-Konto kann authentifiziert ein VRTX-Passwort setzen. Damit bleibt
  die Wiederherstellung möglich, wenn Garmin-Tokens ablaufen.
- Eine bereits vergebene garmin_email kann nicht auf ein zweites Konto
  verschoben werden.

Weitere neue Routen:

- GET /api/auth/me: Profil, Auth-Provider, Onboarding- und Garmin-Status;
- PUT /api/profile: validiertes Onboarding-/Profilprofil speichern;
- POST /api/auth/passwort: Passwort für ein angemeldetes Garmin-Konto setzen
  oder ändern.

### 3.3 Postgres-Migration Version 2

den bisherigen All-or-nothing-Migrationsblock ersetzt eine versionierte
Schrittfolge. Version 0 erzeugt den Bestand als Version 1; danach laufen die
Version-2-Schritte auch für bestehende produktive Datenbanken:

- users.passwort_hash DROP NOT NULL;
- auth_provider text not null default 'password';
- display_name text not null default '';
- onboarding_completed boolean not null default false;
- onboarding_version integer not null default 0;
- profile_json jsonb not null default '{}'::jsonb;
- garmin_email text nullable;
- eindeutiger partieller Index auf garmin_email.

Bestandskonten behalten E-Mail, Passwort-Hash, Trainings-, Ernährungs- und
Garmin-Daten. Die Migration löscht keine Nutzerdaten. Vor einem späteren Deploy
ist ein Postgres-Backup und ein Rollback-Image-Tag Pflicht.

### 3.4 Garmin-Zuverlässigkeit

- MFA-Zustand liegt nur zehn Minuten im Speicher, ist an eine kryptographisch
  zufällige Flow-ID gebunden, wird aufgeräumt und nach erfolgreicher Nutzung
  gelöscht. Fehlversuche sind begrenzt und die Routen sind rate-limitiert.
- garminconnect-js darf Tokens erneuern. Nach Login, Validierung, Tages-, Historie-
  und Aktivitätsabrufen werden veränderte vollständige Tokens einschließlich
  expires_at und refresh_token_expires_at wieder verschlüsselt persisted. Der
  15-Minuten-Timer nutzt denselben Mechanismus.
- Die Normalisierung verwirft legitime Nullwerte nicht mehr. Optionale Felder
  werden mit != null statt Truthiness behandelt.
- Garmin-Fachdienste sind über eine injizierbare Schnittstelle fakbar. Tests
  verwenden niemals echte Zugangsdaten.

### 3.5 Lokale Daten und Identität

Bisher teilten alle Modi eine SQLite-Datei. Das wäre bei Kontowechsel ein
Datenschutzproblem. Neue Installationen verwenden:

- vrtx_local.sqlite für die lokale Nutzung;
- vrtx_user_<id>.sqlite für ein VRTX-/Garmin-Konto.

Eine bestandene Installation wird beim ersten Start einmalig migriert und
behält ihre bisherige vrtx.sqlite-Datei. dadurch gehen keine Bestandsdaten
verloren. Ein Kontowechsel öffnet eine andere Datei und mischt keine Daten.
Lokale Daten werden beim Anlegen eines Kontos nicht stillschweigend in ein
anderes Profil kopiert; diese Grenze wird in der Oberfläche erklärt.
Abmelden löscht keine lokalen Trainings-, Cardio- oder Ernährungsdaten.

Das JWT wandert beim Update aus SharedPreferences in den plattformsicheren
Schlüsselspeicher. Vor der Aufnahme von flutter_secure_storage werden Android-
und Windows-Unterstützung sowie Backup-Hinweise gegen die aktuelle Doku geprüft.
Ein vorhandenes Klartext-Token wird einmalig übernommen und danach aus
SharedPreferences entfernt.

## 4. Onboarding und sichtbare Flächen

Onboarding in vier klar benannten Schritten:

1. Name und Hauptziel;
2. Trainingserfahrung und realistische Trainingstage;
3. Gewicht, Größe, Alter, Geschlecht und daraus abgeleitetes, ändbares
   Kalorienziel nach Mifflin-St Jeor;
4. modusspezifischer Abschluss: Garmin-Sync, VRTX-Sync oder lokale Nutzung,
   jeweils mit Erinnerungen.

Jeder Schritt hat Validierung, zurück/weiter, Lade-, Fehler- und
Erfolgszustand. Der Abschluss speichert zuerst lokal. Ein temporärer
Serverfehler sperrt die App nicht aus; der Profilabgleich kann später wiederholt
werden.

Start und Gesundheit zeigen ohne Garmin echte lokale Inhalte: Kalorienbudget,
geplante oder fehlende Trainingseinheit mit Aktion, Körperdaten, Wasser,
Trainings- und Cardio-Aktivitäten. Garmin-Kennzahlen erscheinen nur, wenn sie
vorhanden sind. Leere Zustände erklären den nächsten Schritt statt Striche und
Null-Tagesform zu zeigen.

Einstellungen ersetzen „Server und Konto“ durch selbsterklärende Texte:
„VRTX-Konto und Synchronisation“ beschreibt Server-Adresse, Konto und
Datenabgleich getrennt. Garmin-Status, Wiederherstellung, Profilbearbeitung,
Onboarding wiederholen und Abmelden erhalten eigene sichtbare Aktionen.

## 5. Design Contract und Surface Brief

PRODUCT.md hält Funktionsumfang und Nicht-Ziele fest. DESIGN.md hält die
verbindliche visuelle Richtung, Tokens, Typografie, Abstände, Komponenten und
zu prüfende Oberflächen fest. Die Richtung erbt die bestehende Marke und
verwendet keine Emoji-Icons, keine Gradient-Texte, keine dekorativen
Glass-Effekte und keine gleichförmigen Icon-Heading-Text-Kartenraster.

Vor der Umsetzung wurde craft-floor.md erneut gelesen. Die nicht vorhandenen
Referenzdateien android.md und audit.native.md wurden als Umgebungsgrenze
registriert. Die Abschlussprüfung erfolgt zusätzlich mit web-design-guidelines.

## 6. Test- und Qualitätsplan

Backend:

- Testscript auf „node --import tsx --test test/*.test.ts“ korrigieren;
- Migration 0→1→2 und Bestandsfall 1→2;
- Registrierung/Login weiterhin kompatibel;
- direkter Garmin-Login mit Fake-Service, Kontoanlage, bestehendes Garmin-Konto,
  Kontokonflikt ohne stille Übernahme und authentifizierter Link-Flow;
- MFA mit Flow-ID, Ablauf und Einmalverwendung;
- Profil lesen/schreiben, Validierung und Passwort-Wiederherstellung;
- Token-Refresh-Persistenz und legitime Nullwerte;
- anschließend npm run check, npm test und npm run build.

Flutter:

- reine Tests für Profilvalidierung, Ziel-/Kalorienlogik, Auth-Routing und
  Settings-Migration einschließlich Klartext-Token-Migration;
- Widget-Tests für Garmin/MFA, VRTX-Registrierung/Login, lokalen Modus,
  Onboarding-Abschluss sowie Start und Gesundheit ohne Garmin;
- Drift-Codegenerierung, flutter analyze --no-fatal-infos und flutter test.

Visuell:

- Widget-Goldens/Screenshots für Anmeldung, Onboarding, Start und Gesundheit
  ohne Garmin, jeweils mobil und breit sowie hell und dunkel;
- reale Inhalte, lange Texte, Fehler-, Lade- und Leerzustände, Fokus,
  Tastatur, Touch-Ziele und Contrast prüfen;
- native Laufzeit auf Android/Windows nur als tatsächlich ausgeführter Test
  behaupten. Falls kein Emulator verfügbar ist, diese Grenze ausdrücklich
  melden und nicht mit Widget-Goldens verwechseln.

Jede neue Funktion erhält Tests. Der vollständige Zyklus aus Änderung,
Analyse, Codegenerierung und sämtlichen Tests wiederholt sich, bis ein
vollständiger Lauf ohne einen einzigen Fehlschlag grün ist.

## 7. Risiken und Rückweg

- Inoffizieller Garmin-Login kann sich ändern oder MFA abweichend ausfallen.
  Fehler bleiben verständlich, lokale Nutzung bleibt unabhängig. Ein echter
  Garmin-Livetest ist ohne Tims eigene Anmeldung nicht möglich und wird nicht
  als verifiziert dargestellt. Zugangsdaten werden weder erfragt noch protokolliert.
- Kontomigration: Version 2 ist additiv; Passwort-Hashes und Bestandsdaten
  bleiben erhalten. Vor Deploy Backup und Rollback-Tag.
- Lokale Datenbank: identitätsspezifische Dateien verhindern Vermischung.
  Bestandsdatei wird nicht gelöscht. Vor Deploy Beispielinstallation mit
  Bestandsdaten testen.
- Sichere Token-Ablage: plugin- und plattformabhängig. Migration ist
  fehlertolerant; ein Fehler darf bestehende lokale Daten nicht löschen.
- Scope: Der Umbau ändert Auth, Onboarding und zentrale sichtbare Flächen. Ein
  späterer Release ist ein eigener, freigabepflichtiger Schritt.

Rollback ohne Deploy: Änderungen ausschließlich im kanonischen Workspace,
Git-Diff vor jedem Schritt prüfen. Kein Commit/Push während der Umsetzung.
Rollback eines späteren Deploys: vorheriges Container-Image und Postgres-Backup;
die additive DB-Migration wird nicht durch Löschen von Spalten „zurückgebaut“.

## 8. Version und Definition von fertig

Voraussichtlich App 1.1.0+110 und Server 1.1.0, weil Bestehende migriert werden
und neue Abläufe hinzukommen. pubspec.yaml, server/package.json,
server/package-lock.json, lib/core/version.dart, CHANGELOG.md, STAND.md,
README.md, PRODUCT.md und DESIGN.md werden synchronisiert.

Fertig bedeutet: Plan und Designdokumente vorhanden, Backend und Flutter
vollständig grün, neue Flows und Bestandsmigration getestet, sichtbare Flächen
in hell/dunkel und mobil/breit tatsächlich geprüft, Doku und Version konsistent,
Git-Diff frei von temporären Artefakten. Nicht Bestandteil dieses Auftrags:
Commit, Push, Tag, Release, Deployment oder Veröffentlichung.

## 9. Umsetzungs- und Prüfprotokoll

Der Stand ist am 25.12.2026 implementiert. Die Flutter-Analyse meldet keine
Befunde; 52 Flutter-Tests sowie 37 Backend-Tests bestehen. TypeScript-Check und
Backend-Build sind erfolgreich. Die separate visuelle Suite umfasst 72 Tests
mit 88 Screenshots und ist ebenfalls grün.

Die Screenshots wurden bei 375, 768, 1024 und 1440 px in Hell und Dunkel
tatsächlich gesichtet. Dazu gehören die Garmin-Startmaske, „Ohne Garmin
fortfahren“, VRTX-Anmeldung und Registrierung, Onboarding und alle zentralen
App-Seiten. Die dritte Runde korrigierte unter anderem Tonal-Button-Kontraste,
die Trainingsbreite, Kalorientexte, Cardio-Singular, Legacy-Zielwerte und den
Konto-hinzufügen-Dialog. Der Server-Hilfetext bricht auf Mobilgeräten jetzt
vollständig über zwei Zeilen um.

Nicht verifiziert sind ein nativer Android-/Windows-Laufzeittest dieses genauen
Stands und ein Garmin-Livetest mit echten Zugangsdaten. Beides bleibt ausdrücklich
offen. Version und Dokumentation sind auf App 1.1.0+110 und Server 1.1.0
synchronisiert. Release-Aktionen bleiben gesperrt.
