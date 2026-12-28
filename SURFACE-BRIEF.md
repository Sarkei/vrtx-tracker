# Surface Brief: VRTX 2.0 Dark Lab

Mode: Operate, native Flutter, mobil zuerst und responsiv ab 900 px.
Audience: mehrere private Nutzer mit Kraft-, Cardio-, Ernährungs- und
Garmin-Daten. Job: nächste sinnvolle Aktion ohne Datenverlust ausführen.

## Direction contract

THESIS: Der aktuelle Trainingszustand und die nächste Handlung stehen im
Zentrum statt eines austauschbaren Karten-Dashboards.

OWN-WORLD: Graphit #0B0D0C/#141816, Voltgrün #C7F464, warme Weißwerte,
vollständige feine Linien, 10-pixel-Radien, kompakte Datenzeilen und eine
persistente aktive Trainingsleiste.

STORY: Bereitschaft und Datenqualität verstehen, Training starten oder
fortsetzen, Sätze direkt bearbeiten und die nächste Empfehlung nachvollziehen.

FIRST VIEWPORT: Tagesfokus und Datenqualität, dominante aktive/nächste
Trainingseinheit mit primärer Aktion, danach kompakte Health- und
Ernährungsdaten. Mobil Bottom Navigation, breit extended Navigation Rail.

FORM: seed: none (unavailable). Strukturierte Wahl „Dark Lab“; die
vorgeschriebenen Impeccable-Skripte fehlen in der Umgebung.

FINISH: "unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance"

## Surface contract Auswertung und Gesundheit

Auswertung bündelt Training, Schlaf, Gesundheit und Erholung ohne vermischte
Aussagen. Kennzahlen und Diagramme öffnen Details erst bei ausdrücklicher
Aktion. Achsen, Einheiten, Raster, Tooltips und Leerzustände sind Bestandteil
der Komponente, nicht optionaler Dekoration. Gesundheit priorisiert den
aktuellen Tag; Erfassen und Garmin bleiben ruhige, getrennte Bereiche.
Serverbestand und externer Garmin-Abruf werden niemals als dieselbe Aktion
dargestellt. Deutsche Zahlenformate und kurze Navigationstitel unter 420 px
sind verbindlich.

VISUAL REVIEW: Zwei dokumentierte Runden mit tatsächlich geöffneten Bildern
für 375, 768, 1024 und 1440 px in Hell/Dunkel sowie 320-px-Detail-Sheets,
Diagramme, Formulare und Navigation abgeschlossen.

FINAL VERIFIED: 134/134 Flutter-Tests, 76/76 visuelle Tests mit 176 stabilen
Goldens und 63/63 Backend-Tests bestanden. Formatprüfung, BuildRunner,
Actionlint, Diff-Check und Gitleaks sind grün; die Analyse meldet 0 Fehler,
0 Warnungen und 49 bekannte Deprecation-Hinweise. Die zusätzliche
Achsenprüfung und geometrische Navigationstests bei 320, 375 und 420 px sind
ebenfalls grün. Physische native Tests,
echte Garmin-Abnahme und formale Accessibility-Prüfung bleiben offen.

Constraints: lokale Nutzung vollständig, keine Garmin-Zugangsdaten in Logs,
Mindestens 48×48 Touch-Ziele, Body-Kontrast ≥4,5:1, keine dekorativen
Gradienten/Glass-Effekte, keine Emoji-Icons, keine verschachtelten Karten.
