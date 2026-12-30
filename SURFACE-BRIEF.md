# Surface Brief: VRTX 2.0.0 Dark Lab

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
öffnen über ein Zahnrad als Vollbildroute mit sechs Gruppen, schmaler
Bereichsnavigation und breiter Master-Detail-Darstellung.

FORM: seed: none (unavailable). Strukturierte Wahl „Dark Lab“; die
vorgeschriebenen Impeccable-Skripte fehlen in der Umgebung. PRODUCT.md und
DESIGN.md sind die verbindliche Projektquelle.

FINISH: "unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance"

## Surface contract 2.0.0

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

Tagesvorlagen speichern vollständige Ernährungstage und erzeugen beim Anwenden
neue Einträge. Eigener Gewichtsverlauf, Schlafphasen und Trainingslast zeigen
nur tatsächlich vorhandene Daten. Die Trainingslast bleibt ausdrücklich Volumen
aus Gewicht × Wiederholungen erledigter lokaler Sätze. GPS-Tracking besitzt
kontrollierte Bereit-, Aktiv-, Pause-, Fehler- und Speicherzustände. Eine
gemeinsame Dialoghülle trennt Titel, scrollbaren Inhalt und Aktionen.

Orange und Rot sind in beiden Designs eindeutig getrennt. Dunkles Rot #FF7A90
erreicht auf #0B0D0C etwa 7,83:1 Kontrast. Akzentflächen messen 48 × 48 px.

VISUAL REVIEW: Zwei dokumentierte Sichtprüfungsrunden wurden für alle 332 neuen
oder geänderten Goldens tatsächlich durchgeführt. Die Serien umfassten 18 plus
17 Kontaktbögen ohne Überschneidung oder Lücke. Geprüft wurden Foto, Scanner,
GPS, Trainingseditor und Dialoge, Einstellungen, Onboarding, Start, Statistiken,
Statusband, Tagesvorlagen, Ernährung, Training und Vital bei 320, 375, 768,
1024 und 1440 px in Hell und Dunkel. Alle 500 unveränderten Bestandsdateien
sind durch geöffnete Kontaktbögen oder ältere Sichtnachweise abgedeckt.

FINAL VERIFIED: Zwei Läufe mit jeweils 484 visuellen Tests, 832 stabilen
Golden-Hashes und leerem Hash-Diff. Flutter bestand 212 Tests in 42 getrennten
Testdateien, die Analyse meldet 0 Errors, 0 Warnings und 206 nicht fatale Infos.
Der native Barcode-Ablauf wurde auf dem Android-Emulator einschließlich Kamera,
Doppel-Detection, Portionsdialog, Abbruch, Rescan und Speichern geprüft.

Constraints: lokale Nutzung vollständig, keine Garmin-Zugangsdaten in Logs,
mindestens 48×48 Touch-Ziele, Body-Kontrast ≥4,5:1, keine dekorativen
Gradienten oder Glass-Effekte, keine Emoji-Icons, keine verschachtelten Karten.
Physische native Tests, echte Android-Benachrichtigung, echte
Netzwerkwiederholung, Garmin-Liveabnahme und formale Fokus-/Tastaturprüfung
bleiben offen. Der Barcode-Nachweis gilt für den Emulator und das geprüfte
Fixture, nicht für physische Hardware oder jeden Foto-/Galerie-Fehlerpfad.
