# Design Contract: VRTX Tracker Dark Lab

Stand: 31.12.2026. Verbindliche visuelle Richtung für den aktuellen Umbau.
Die frühere Richtung „Ruhige Präzision“ aus dem 1.1-Vertrag ist durch diese
Dark-Lab-Fassung ersetzt.

## Richtung

Die Navigation folgt fünf klaren Arbeitsbereichen: Start als Kommandozentrale,
Training mit Kraft- und Cardio-Umschalter, Essen, Vital für Garmin-Tagesdaten
und Statistiken ausschließlich für Training. Einstellungen öffnen über ein
gemeinsames Zahnrad als Vollbildroute. Garmin ist eine optionale Datenquelle
(Server-Takt 10 Minuten, App-Takt typischerweise 5 Minuten, Pull-to-Refresh).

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
- Schlafphasen hell: Tief #24548A, Leicht #3E7C59, REM #76528F, Wach #A84B16.
  Dunkel: Tief #8FB7E8, Leicht #8BC7A5, REM #C5A3E0, Wach #FFB59B. Die Farben
  werden stets mit Phasennamen und Werten kombiniert, nicht allein als Code verwendet.
- Akzent Orange bleibt hell #C2410C und dunkel #FFB59B. Rot ist hell #BE123C
  und dunkel #FF7A90. Der CIE76-Abstand beträgt etwa 33,0 beziehungsweise 33,4.
  Dunkles Rot erreicht auf #0B0D0C einen Kontrast von etwa 7,83:1.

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
- VrtxDialog: gemeinsame responsive Hülle mit Titel, scrollbarem Inhalt und
  getrennten Aktionen für Trainingseditor, Trainingsdialoge und Tagesvorlagen.
- SchlafUebersicht: Dauer, Score, Phasen und Nachtwerte ohne erfundene Fehlwerte.
  GewichtsverlaufKarte und TrainingslastKarte verwenden gemeinsame WerteVerlauf-
  diagramme mit sichtbarer Datenherkunft und Ausschlussregeln.
- VrtxFortschritt: linearer Onboarding-Fortschritt mit Schrittname.
- VrtxKennzahl: kompakter Messwert mit einheitlicher Typografie; nur bei
  vorhandener Detailaktion mit Semantics, InkWell und Detail-Chevron.
- VrtxDetailEintrag und vrtxDetailsAnzeigen: responsive Details für Training.
  GarminDetailSeite: Vollbilddetails für Garmin-Werte mit Tageswert, zugehörigen
  Werten, Zeitraum, beschriftetem Diagramm und vorhandener Historie.
- GarminVerbrauchInfo: gemeinsame Darstellung des Garmin-Gesamtverbrauchs mit
  Aktiv- und Ruheanteil sowie Datenstand; das Essensbudget bleibt separat.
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

Mahlzeiten, Echtzeit-Suche und Nährwerte bleiben auf schmalen Displays bedienbar.
Foto startet direkt die Kamera; der Barcode-Scanner zeigt kontrollierte Lade-,
Berechtigungs- und Fehlerzustände. Der Garmin-Gesamtverbrauch wird separat
ausgewiesen. Das Essensbudget bleibt Ziel minus Aufnahme ohne zusätzliche
Aktiv- oder Gesamtkalorien.

### Statistiken

Statistiken enthält ausschließlich Trainingseinheiten, Trainingszeit,
Muskelgruppen und Wochenumfang. Der gewählte Zeitraum gilt für Kennzahlen,
Muskelgruppen und Diagramme gleichermaßen. Trainingsdetails öffnen erst bei
expresslicher Aktion. Linien- und Balkendiagramme beschriften Achsen und
Einheiten, zeigen ein ruhiges Raster und Tooltips und ermöglichen
Einzelwertdetails. Leerzustände erklären fehlende Messwerte ohne geratenen
Trend.

### Vital und Garmin

Vital priorisiert „Heute“ und bündelt alle verfügbaren Garmin-Tagesdaten. Eigene
Messungen bleiben sekundär und ohne Trainings- oder Cardio-Verknüpfung. Jede
Garmin-Kachel öffnet eine Vollbilddetailseite statt eines Bottom Sheets. Diese
zeigt aktuellen Wert, zugehörige Werte, Zeitraum, Diagramm und vorhandene
Historie. Nicht vorhandene Intrady-Daten werden nicht interpoliert. Deutsche
Zahlenformate und eindeutige Einheiten sind verbindlich. Serverbestand und
externer Garmin-Abruf bleiben getrennte Aktionen. Bei Teilausfällen bleiben
Bestandswerte sichtbar.

### Gesundheit und Trainingslast

Eigene Gewichtsmessungen und Garmin-Gesundheitswerte bleiben getrennt. Fehlende
Messtage werden nicht interpoliert. Schlafphasen zeigen nur tatsächlich
gespeicherte Werte; fehlende Phasen werden benannt statt zu null gesetzt.

Trainingslast bedeutet hier ausschließlich Volumen aus Gewicht × Wiederholungen
erledigter lokaler Sätze. Offene Sätze und fehlende oder nicht positive Angaben
werden ausgeschlossen. Formel und Zählung sind in den Details sichtbar.

### Dialoge

Lange Inhalte erhalten eine gemeinsame responsive Hülle mit festem Titel,
scrollbarem Inhalt und getrennten Aktionen. Bei schmalen Viewports stapeln
Aktionen, statt Text mitten im Wort umzubrechen. Destruktive Aktionen bleiben
explizit bestätigt und erreichbar.

### Einstellungen

Einstellungen öffnen als Vollbildroute über ein gemeinsames Zahnrad und gliedern
sich in sieben fachliche Gruppen. Schmale Viewports verwenden eine
Bereichsnavigation, breite Viewports eine Master-Detail-Darstellung. Profil,
VRTX-Konto und Synchronisation, Garmin, Funktionen und Grenzen, Erinnerungen
und Darstellung sind getrennt benannt. Akzent-Auswahlflächen messen mindestens 48 × 48 px. Erfolg,
Teilausfall und technischer Abbruch erzeugen unterschiedliche Meldungen.

### Daten- und Plattformgrenzen

Garmin-Verzögerung, KI- und OFF-Unsicherheit, Standortfreigaben, die Trennung
von Online-Basemap und Offline-Route sowie eingeschränkte Hintergrundfunktionen
werden nüchtern und ohne Erfunden-Werte kommuniziert. Routing- und TTS-Tests
lösen erst nach ausdrücklicher Handlung aus. Ein technischer Erfolg wird nicht
als Beweis für hörbaren Ton oder eine physische Geräteabnahme dargestellt.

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

Finaler visueller Nachweis für 2.0.0: Zwei Läufe mit jeweils 484 visuellen
Tests, 832 stabilen Golden-Hashes und leerem Hash-Diff. Alle 332 neuen oder
geänderten Dateien wurden einzeln klassifiziert und in zwei dokumentierten
Runden tatsächlich sichtgeprüft. Die Serien umfassten Foto, Scanner, GPS,
Trainingseditor und Dialoge, Einstellungen, Onboarding, Start, Statistiken,
Statusband, Tagesvorlagen, Ernährung, Training und Vital bei 320, 375, 768,
1024 und 1440 px in Hell und Dunkel.

Alle 500 unveränderten Bestandsdateien sind durch geöffnete Kontaktbögen oder
ältere Sichtnachweise abgedeckt. Es wurde kein offener defensibler Clipping-,
Überlappungs- oder Layoutbefund bestätigt. Golden-Tests ersetzen keine native
Laufzeitprüfung.

Vor dem Release bestanden außerdem 212 Flutter-Tests in 42 getrennten
Testdateien. Die Analyse meldet 0 Errors, 0 Warnings und 206 nicht fatale Infos.
Der native Barcode-Ablauf wurde auf dem Android-Emulator einschließlich Kamera,
Doppel-Detection, Portionsdialog, Abbruch, Rescan und Speichern geprüft.

Physische Android-/Windows-Tests, echte
Android-Benachrichtigung, echte Netzwerkwiederholung, die echte Garmin-Abnahme
und eine formale Fokus- und Tastaturprüfung bleiben ausdrücklich offen. Der
Barcode-Nachweis gilt nicht für jeden nativen Foto-/Galerie-Fehlerpfad.
