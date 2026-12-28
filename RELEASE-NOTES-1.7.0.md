# VRTX Tracker 1.7.0

## Neue Bedienführung

- Start, Training, Essen, Vital und Statistiken bilden die fünf Hauptreiter.
  Einstellungen öffnen über das Zahnrad als eigene Vollbildseite. Auch Cardio
  verwendet denselben zentralen Einstellungen-Zugang.
- Vital bündelt die Garmin-Tagesdaten. Statistiken ist ausschließlich der
  Trainingsauswertung vorbehalten.
- Garmin-Kacheln öffnen jetzt Vollbilddetails mit Tageswert, zugehörigen
  Werten, Zeitraum, Diagramm und vorhandener Historie.

## Kalorien und Widgets

- Dashboard, Ernährung und Android-Widget verwenden denselben
  Garmin-Gesamtverbrauch.
- Das Essensbudget bleibt eigenständig: Kalorienziel minus aufgenommene
  Kalorien. Aktiv- oder Gesamtverbrauch wird nicht zusätzlich addiert.
- Widget-Inhalte werden auch nach Garmin- und Provider-Änderungen aktualisiert.

## Ernährung und Training

- Die Lebensmittelsuche zeigt während der Eingabe nach kurzer Verzögerung
  lokale und Online-Treffer und verwirft veraltete Antworten.
- Foto startet direkt die Kamera. Der Barcode-Scanner zeigt Lade-, Berechtigungs-
  und Fehlerzustände statt eines schwarzen Bildes und kann wiederholt starten.
- Der Trainingsplangenerator arbeitet als Vollbildseite mit Konfiguration,
  Vorschau, verteilten Ruhetagen und direktem Übergang zum Planeditor.

## Darstellung

- Orange und Rot sind in hellem und dunklem Design klar unterschieden.
- Akzent-Auswahlflächen haben eine Touch-Größe von 48 × 48 px.

## Datenstand und Grenzen

- Garmin-Details verwenden vorhandene Tageswerte und Historie. Es werden keine
  stündlichen Intrady-Verläufe erzeugt oder interpoliert.
- Der aktuelle Garmin-Tageswert wird über die vorhandene Synchronisation
  aktualisiert, typischerweise im 5-Minuten-App-Takt. Das ist keine
  kontinuierliche Direktverbindung zur Uhr.
- Das Backend bleibt unverändert bei Version 1.6.0. Ein Backend-Deploy ist für
  dieses App-Release nicht erforderlich.
- Automatisierte Tests ersetzen keine physische Android-/Windows-Abnahme,
  echte Kamera- und Barcode-Nutzung, echte Netzwerkwiederholung oder einen
  echten Garmin-Login. Diese Punkte bleiben ausdrücklich offen.
- Eine Play-Store-Veröffentlichung ist nicht Bestandteil dieses Releases.
