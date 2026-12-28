# Surface Brief: VRTX 1.7.0 Dark Lab

Mode: Operate, native Flutter, mobil zuerst und responsiv ab 900 px.
Audience: mehrere private Nutzer mit Kraft-, Cardio-, Ernährungs- und
Garmin-Daten. Job: nächste sinnvolle Aktion ohne Datenverlust ausführen.

## Direction contract

THESIS: Der aktuelle Trainingszustand, die nächsten Handlungen und die
Verfügbarkeit der Garmin-Tagesdaten stehen im Zentrum statt eines austauschbaren
Karten-Dashboards.

OWN-WORLD: Graphit #0B0D0C/#141816, Voltgrün #C7F464, warme Weißwerte,
vollständige feine Linien, 10-pixel-Radien, kompakte Datenzeilen und eine
persistente aktive Trainingsleiste.

STORY: Tageszustand verstehen, Training starten oder fortsetzen, Essen direkt
erfassen und Garmin-Werte mit ihrer vorhandenen Historie nachvollziehen.

FIRST VIEWPORT: Tagesfokus und Datenqualität, dominante aktive oder nächste
Trainingseinheit mit primärer Aktion, danach kompakte Garmin- und Ernährungsdaten.
Fünf Hauptreiter: Start, Training, Essen, Vital und Statistiken. Einstellungen
öffnen über ein Zahnrad als Vollbildroute.

FORM: seed: none (unavailable). Strukturierte Wahl „Dark Lab“; die
vorgeschriebenen Impeccable-Skripte fehlen in der Umgebung. PRODUCT.md und
DESIGN.md sind die verbindliche Projektquelle.

FINISH: "unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance"

## Surface contract Vital, Statistiken und Erfassung

Vital priorisiert den heutigen Tag und bündelt Garmin-Tagesdaten. Jede Kachel
öffnet eine Vollbilddetailseite mit aktuellem Wert, zugehörigen Werten,
Zeitraum, Diagramm und vorhandener Historie. Statistiken enthält ausschließlich
Training. Es werden keine Intrady-Verläufe erfunden. Serverbestand und externer
Garmin-Abruf bleiben getrennte Aktionen.

Dashboard, Ernährung und Android-Widget verwenden den Garmin-Gesamtverbrauch.
Das Essensbudget bleibt Ziel minus Aufnahme. Die Lebensmittelsuche reagiert während
der Eingabe mit Debounce und Revisionsschutz. Foto startet direkt die Kamera.
Der Scanner besitzt kontrollierte Lifecycle-, Fehler- und Wiederholungszustände.
Der Plangenerator trennt Konfiguration, Vorschau und Speichern auf einer
Vollbildseite und verteilt Ruhetage.

Orange und Rot sind in beiden Designs eindeutig getrennt. Dunkles Rot #FF7A90
erreicht auf #0B0D0C etwa 7,83:1 Kontrast. Akzentflächen messen 48 × 48 px.

VISUAL REVIEW: Zwei dokumentierte Sichtprüfungsrunden sowie die abschließende Kontrolle wurden
durchgeführt. Der finale Cardio-Kontaktabzug mit zehn Ansichten bei 320, 375,
768, 1024 und 1440 px in Hell und Dunkel wurde tatsächlich geöffnet. Sechs
Onboarding-Übersichten mit allen 66 Kopfänderungen wurden ebenfalls tatsächlich
geöffnet. Keine neuen Überlappungen, Clipping-Fehler oder Layoutbrüche.

FINAL VERIFIED: 150/150 visuelle Tests ohne Update-Modus, 224 stabile Golden-Hashes und
156/156 normale Flutter-Tests. 48 × 48 px Touch-Flächen und die Akzent-Kontraste
sind automatisiert abgesichert. Vier weitere Korrekturzyklen wurden vor dem
finalen Gesamtlauf abgeschlossen. Physische native Laufzeit-, Fokus-,
Tastatur- und Screenreader-Prüfung bleiben offen.

Constraints: lokale Nutzung vollständig, keine Garmin-Zugangsdaten in Logs,
mindestens 48×48 Touch-Ziele, Body-Kontrast ≥4,5:1, keine dekorativen
Gradienten oder Glass-Effekte, keine Emoji-Icons, keine verschachtelten Karten.
Physische native Tests, echte Kamera- und Barcode-Nutzung, echte
Netzwerkwiederholung, Garmin-Liveabnahme und formale Fokus-/Tastaturprüfung
bleiben offen.
