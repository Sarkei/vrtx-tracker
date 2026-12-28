# Design Contract: VRTX Tracker Dark Lab

Stand: 28.12.2026. Verbindliche visuelle Richtung für den aktuellen Umbau.
Die frühere Richtung „Ruhige Präzision“ aus dem 1.1-Vertrag ist durch diese
Dark-Lab-Fassung ersetzt.

## Richtung

Die Navigation folgt dem MCI-Vorbild: Dashboard als Kommandozentrale, ein
vereinter Trainingsbereich mit Kraft- und Cardio-Umschalter, Ernährung, ein
eigener Auswertungsbereich für Trainings-, Schlaf- und Gesundheitsverläufe,
die Garmin-Gesundheit und Einstellungen. Garmin ist die bevorzugte
Live-Datenquelle (Server-Takt 10 Minuten, App-Takt 5 Minuten im Vordergrund,
Pull-to-Refresh).

VRTX macht den aktuellen Trainingszustand und die nächste konkrete Handlung
sofort erfassbar. Die Oberfläche ist ein kompaktes Arbeitswerkzeug, kein
austauschbares Fitness-Dashboard. Garmin bleibt eine optionale Datenquelle und
niemals ein Fehlzustand der gesamten App.

Dark Lab kombiniert Graphitflächen, Voltgrün und warme Weißwerte. Heller Modus
nutzt warmes Nebelgrau statt Reinweiß. Neue Flächen entstehen aus Typografie,
Abstand, feinen vollständigen Linien und klarer Handlungshierarchie.

## Farbe

- Akzent hell: #385000, auf hellem Grund mit weißem Text.
- Akzent dunkel und Volt: #C7F464, auf dunklem Grund mit Text #11170A.
- Hintergrund hell: #E9ECE7; Karte hell: #F7F8F4.
- Fenster dunkel: #0B0D0C; Karte dunkel: #141816.
- Text hell: #151814; Text dunkel: #F1F5EC.
- Sekundärtext hell: #4B5348; Sekundärtext dunkel: #A8B3A4.
- Linien hell: #CBD1C7; Linien dunkel: #303830.
- Warnungen: #FFB86B; Fehler verwenden die semantischen ColorScheme-Farben.

Body- und Placeholder-Kontrast mindestens 4,5:1, große Texte mindestens 3:1.
Voltgrün wird für primäre Aktionen und aktive Zustände eingesetzt, nicht als
dekorative Füllfarbe großer Flächen.

## Typografie

IBM Plex Sans wird lokal als Regular, Medium, SemiBold und Bold einschließlich
OFL-Lizenz gebündelt. Keine Laufzeit-Abhängigkeit von einem Font-Dienst.

- Seitentitel: Bold, 28 bis 34 px, enge negative Laufweite.
- Abschnittstitel: SemiBold, 20 px.
- Kartentitel und Messwerte: SemiBold, 16 px.
- Body: Regular, 14 bis 16 px, Zeilenhöhe 1,5.
- Labels: SemiBold, 14 px.

Auth- und Onboarding-Inhalte bleiben auf maximal 520 px begrenzt, Arbeitsbereiche
auf maximal 1180 px zentriert. Lange Inhalte und 320-px-Dialoge dürfen nicht
überlaufen.

## Raster und Form

Abstandsraster: 4, 8, 12, 16, 24, 32, 48 px. Kartenradius und primäre
Eingabeflächen: 10 px; Chips: 8 px. Touch-Ziele mindestens 48 × 48 px.

Karten haben einen feinen vollständigen Rand, keine Elevation und keine
Surface-Tint-Färbung. Keine verschachtelten Karten, dekorativen Gradienten,
Glass-Effekte oder farbigen Halo-Scheine. Kompakte Datenzeilen haben Vorrang
vor großem leerem Kartenraum.

## Komponenten

- VrtxWortmarke: konsistente Wortmarke für Auth und breite Navigation.
- VrtxPage und VrtxSeitenKopf: zentrierte Arbeitsfläche, Titel, Beschreibung und
  optionale Aktion.
- VrtxAbschnitt: Überschrift und optionaler Text außerhalb von Karten.
- VrtxLeerZustand: Icon, kurze Erklärung und konkrete nächste Aktion.
- VrtxStatusBand: Lade-, Fehler-, Erfolgs- und Hinweiszustände; fachliche
  Teilausfälle werden als Hinweis mit benannten Endpunkten dargestellt.
- VrtxFortschritt: linearer Onboarding-Fortschritt mit Schrittname.
- VrtxKennzahl: kompakter Messwert mit einheitlicher Typografie; nur bei
  vorhandener Detailaktion mit Semantics, InkWell und Detail-Chevron.
- VrtxDetailEintrag und vrtxDetailsAnzeigen: wiederverwendbare, responsive
  Bottom Sheets für Kennzahlen, Gesundheitswerte, Aktivitäten und Diagramme.
- AktiveTrainingsleiste: dauerhafter Zugang zur laufenden Einheit ohne
  Doppel-Session; mobil Bottom Navigation, breit Navigation Rail.

Material Icons bleiben die einzige Icon-Familie. Keine Emojis oder Unicode-
Symbole als Icons, keine Gradient-Texte und keine rein dekorative Bewegung.

## Surface-Regeln

### Anmeldung und MFA

Der Codeschritt erklärt den gemeldeten Übertragungsweg direkt am Eingabefeld.
Bei E-Mail nennt er die hinterlegte Adresse und das Postfach, bei SMS die
Nachrichten-App und bei Authenticator die Authenticator-App. Der Hilfetext
darf bis zu vier Zeilen umbrechen und darf die primäre Aktion nicht überdecken.
Ohne verwertbare Methodenangabe erscheint ein neutraler Text statt eines
geratenen Kanals. Dieselbe Regel gilt für Anmeldung und Garmin-Verknüpfung.

### Training

Aktive oder nächste Einheit und ihre primäre Aktion stehen im Zentrum. Sätze
sind direkt editierbar; Speichern, Pause, Resume und Abschluss geben eindeutige
Rückmeldung. Adaptive Empfehlungen erklären ihre Begründung.

### Ernährung

Schnellerfassung, Mahlzeiten und Nährwerte bleiben auf schmalen Displays
bedienbar. Bestätigen-Dialoge verwenden responsive Breiten. Garmin-Aktivkalorien
werden separat ausgewiesen und nicht pauschal zum Kalorienziel addiert.

### Auswertung

„Training“ und „Gesundheit und Erholung“ bleiben fachlich getrennt. Der
gewählte Zeitraum gilt für Kennzahlen, Muskelgruppen und Diagramme gleichermaßen.
Anklickbare Karten und Diagramme öffnen Detail-Sheets statt zusätzlicher
ständig sichtbarer Zusatzkarten auf der Seite. Linien- und Balkendiagramme
beschriften Datums- und Werteachsen mit Einheiten, zeigen ein ruhiges Raster
und Tooltips und
ermöglichen Einzelwertdetails. Leerzustände erklären fehlende Messwerte ohne
geratenen Trend. Unter 420 px verwendet die Navigation Kurztitel; Vollname,
Tooltip und Screenreader-Bezeichnung bleiben erhalten.

### Gesundheit und Garmin

Die Seite gliedert sich in „Heute“, „Erfassen und Verwalten“ und „Garmin“.
Formulare sind standardmäßig eingeklappt, doppelte Diagramme werden nicht
wiederholt. Zahlen verwenden deutsche Tausender- und Dezimaltrennzeichen;
Einheiten wie bpm, ms, kcal, ml/kg/min und „/ 100“ sind eindeutig. „Serververlauf
laden“ liest nur den VRTX-Serverbestand. Ein externer Garmin-Abruf ist eine
separate ausdrückliche Aktion. Lokale Inhalte bleiben ohne Garmin sichtbar.
Status, letzter Sync und Endpunktfehler sind getrennt erfassbar.
Aktivitätskarten zeigen nur sinnvolle formatierte Details, keinen rohen
JSON-Dump. Bei Teilausfällen bleiben
Bestandswerte sichtbar. Gespeicherte Aktivitäten sind über das VRTX-Konto auch
bei getrennter Garmin-Verbindung erreichbar.

### Einstellungen

Profil, VRTX-Konto und Synchronisation, Garmin, Erinnerungen und Darstellung
sind getrennt benannt. Erfolg, Teilausfall und technischer Abbruch erzeugen
unterschiedliche Meldungen.

## App-Symbole und Benachrichtigung

- tool/icons-bauen.py ist die einzige Quelle der App-Grafiken. Die große und die
  kompakte Variante sind zusammenhängende, fünfteilige Hanteln. Die kompakte
  Variante verwendet kräftigere Formen mit niedrigeren äußeren und höheren inneren
  Scheiben. Gleich hohe Endblöcke sind nicht zulässig, weil sie mit dem Griff ein
  „H“ bilden. Die Höhenstaffelung wird bei 16, 24, 32 und 48 Pixeln im Raster
  geprüft; zusätzlich bleibt eine Sichtprüfung der Kontaktabzüge verbindlich.
- Adaptive Vordergründe bleiben innerhalb der Safe Zone. Die Prüfung misst den
  tatsächlichen Alpha-Umriss. Benachrichtigungen nutzen
  eine weiße, kompakte Silhouette mit optischem Padding und alpha-freien Rändern.
- ic_stat_vrtx wird zur Laufzeit über ihren Ressourcennamen aufgelöst. Die
  Keep-Regel und die APK-/AAB-Prüfung im Android-Workflow sind deshalb verbindlich.
- Unbekannte Cardio-Arten erhalten Icons.more_horiz. Eine konkrete Sportart wird
  nicht ohne fachliche Grundlage vorgespiegelt.
- Windows-App und Setup verwenden dieselbe ICO-Quelle mit den Größen 16, 24, 32,
  48, 64, 128 und 256 Pixel.

## Prüfregeln und Finish-Status

Jede Surface ist mit realen Widget-Inhalten in mobilen und breiten Viewports
sowie hell und dunkel zu prüfen: Kontrast, Überläufe, Abstände, Typografie,
Fokus, Touch-Ziele sowie Lade-, Fehler-, Leer- und Aktivzustände. Widget-Tests
ersetzen keine native Laufzeitprüfung.

Für Auswertung und Gesundheit wurden zwei dokumentierte Sichtprüfungsrunden
mit tatsächlich geöffneten Bildern abgeschlossen. Abgedeckt sind 375, 768,
1024 und 1440 px in Hell und Dunkel sowie Detail-Sheets, Diagramme, Formulare
und Navigation bei 320 px. Die Prüfung fand und behob umbrechende
Navigationswörter und inkonsistente Zahlenformate.

Abschließend bestanden die Formatprüfung für elf überarbeitete UI- und
Testdateien, BuildRunner, die Flutter-Analyse mit 0 Fehlern und 0 Warnungen
sowie 134/134 Flutter-Tests. Die visuelle Suite bestand mit 76/76 Tests und
176 stabilen Goldens. Die abschließende Sichtkontrolle der geänderten
Gesundheits- und Detailbilder bestätigte die deutschen Zahlenformate ohne
abgeschnittene Inhalte. Die zusätzliche Achsenprüfung und die geometrischen
Navigationstests bei 320, 375 und 420 px bestätigten lesbare Achsen und
getrennte Navigationslabels.

Native Android-/Windows-Tests auf physischer Hardware, die echte Garmin-Abnahme
und eine formale Kontrast-, Fokus- und Tastaturprüfung bleiben ausdrücklich
offen.
