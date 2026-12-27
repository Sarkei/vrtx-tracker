# Design Contract: VRTX Tracker Dark Lab

Stand: 27.12.2026. Verbindliche visuelle Richtung für den aktuellen Umbau.
Die frühere Richtung „Ruhige Präzision“ aus dem 1.1-Vertrag ist durch diese
Dark-Lab-Fassung ersetzt.

## Richtung

VRTX macht den aktuellen Trainingszustand und die nächste konkrete Handlung
sofort erfassbar. Die Oberfläche ist ein kompaktes Arbeitswerkzeug, kein
austauschbares Fitness-Dashboard. Garmin bleibt eine optionale Datenquelle und
ever ein Fehlzustand der gesamten App.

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
Voltgrün wird fürprimäre Aktionen und aktive Zustände eingesetzt, nicht als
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
- VrtxKennzahl: kompakter Messwert mit einheitlicher Typografie.
- AktiveTrainingsleiste: dauerhafter Zugang zur laufenden Einheit ohne
  Doppel-Session; mobil Bottom Navigation, breit Navigation Rail.

Material Icons bleiben die einzige Icon-Familie. Keine Emojis oder Unicode-
Symbole als Icons, keine Gradient-Texte und keine rein dekorative Bewegung.

## Surface-Regeln

### Training

Aktive oder nächste Einheit und ihre primäre Aktion stehen im Zentrum. Sätze
sind direkt editierbar; Speichern, Pause, Resume und Abschluss geben eindeutige
Rückmeldung. Adaptive Empfehlungen erklären ihre Begründung.

### Ernährung

Schnellerfassung, Mahlzeiten und Nährwerte bleiben auf schmalen Displays
bedienbar. Bestätigen-Dialoge verwenden responsive Breiten. Garmin-Aktivkalorien
werden separat ausgewiesen und nicht pauschal zum Kalorienziel addiert.

### Gesundheit und Garmin

Lokale Inhalte bleiben ohne Garmin sichtbar. Status, letzter Sync und
Endpunktfehler sind getrennt erfassbar. Aktivitätskarten zeigen nur sinnvolle
formatierte Details, keinen rohen JSON-Dump. Bei Teilausfällen bleiben
Bestandswerte sichtbar.

### Einstellungen

Profil, VRTX-Konto und Synchronisation, Garmin, Erinnerungen und Darstellung
sind getrennt benannt. Erfolg, Teilausfall und technischer Abbruch erzeugen
unterschiedliche Meldungen.

## Prüfregeln und Finish-Status

Jede Surface ist mit realen Widget-Inhalten in mobilen und breiten Viewports
sowie hell und dunkel zu prüfen: Kontrast, Überläufe, Abstände, Typografie,
Fokus, Touch-Ziele sowie Lade-, Fehler-, Leer- und Aktivzustände. Widget-Tests
ersetzen keine native Laufzeitprüfung.

Für den Stand 27.12.2026 sind Flutter-Analyse und 82 Tests sowie 50 Backend-Tests
grün. Einzelne Widget-Tests decken 320 px bei Ernährung und Garmin ab. Eine
vollständige aktuelle Screenshot-Sichtprüfung in zwei Reviewrunden steht noch
aus. Das frühere Protokoll vom 25.12.2026 mit 72 Tests und 88 Screenshots wurde
nicht reproduziert. Der Finish-Status ist deshalb offen; native Android-/
Windows-Laufzeittests und der echte Garmin-Livetest bleiben ebenfalls offen.
