# Plan: VRTX Tracker 2.0, Trainings- und Gesundheitsplattform

Datum: 27.12.2026. Auftraggeber: Tim Nagraszus.
Status: Verbindlicher Arbeitsplan; Release 1.1.0 freigegeben, 2.0-Abnahme teilweise offen.
Kein Commit, Push, Tag, Deploy oder Release ohne separate ausdrückliche Freigabe.

## 1. Ausgangsbefund und verbindliche Baseline

Der vorhandene 1.1.0-Arbeitsstand enthält extensive nicht committete Änderungen.
Vor diesem Umbau wurde der gesamte Workspace einschließlich Git-Metadaten und
nicht versionierter Dateien als tar.gz gesichert; SHA-256:
b8d6209990d2408b0bac26e56f8fda27af482d9570823398416e5749bada917a.
Generierte Build-, Dependency- und dist-Verzeichnisse waren von der Sicherung
ausgenommen und sind reproduzierbar.

Am 27.12.2026 wurde die Baseline in temporären Containern tatsächlich ausgeführt:
Flutter-Analyse ohne Befund, 52/52 Flutter-Tests, TypeScript-Check,
37/37 Backend-Tests und Backend-Build erfolgreich. Die älteren Angaben zu
72 visuellen Tests und 88 Goldens wurden in diesem Lauf nicht reproduziert und
gelten bis zu einer erneuten Ausführung nicht als verifiziert.

Produktion bleibt unverändert. Native Gerätetests und echte Garmin-Livetests
sind weiterhin nicht durch Unit-, Widget- oder Golden-Tests ersetzbar.

## 2. Produktentscheidungen

1. VRTX wird als eigenständige Anwendung für mehrere private Nutzer ausgebaut.
   MCI dient ausschließlich als funktionale Referenz. Code, Marke, Texte und
   Gestaltungs-Assets werden nicht kopiert.
2. Garmin verwendet denselben bestehenden Garmin-Connect-Zugang wie die
   TypeScript-Web-App. Offizielle Garmin-APIs für mehrere Nutzer werden ohne
   passenden Developer-Vertrag nicht zugesagt.
3. Lokal zuerst: Training und Ernährung bleiben ohne Server und Garmin nutzbar.
   Netzwerkfehler dürfen eingegebene Daten nicht verlieren.
4. Dark Lab ist die gewählte neue visuelle Welt: Graphit, Voltgrün, kompakte
   Daten, klare Arbeitsflächen und eine dauerhaft sichtbare aktive Einheit.
5. Adaptive Pläne geben nachvollziehbare Empfehlungen, keine medizinischen
   Diagnosen. Schmerzen und Warnsignale führen zu Pause beziehungsweise zur
   Empfehlung qualifizierter Abklärung, nicht zu immer härterem Training.

## 3. Zielbild und Nutzerwege

### Training

- Übungsbibliothek mit Muskelgruppe, Equipment, Ausführungshinweisen und
  austauschbaren Alternativen.
- Freie Workouts sowie wiederverwendbare Trainingsvorlagen.
- Vorlageneditor: Übungen hinzufügen, bearbeiten, sortieren und löschen;
  Ziel-Sätze, Wiederholungsbereiche, Gewicht, RPE und Pausen.
- Plangenerator nach Ziel, Erfahrung, Tagen pro Woche, verfügbarer Zeit und
  Equipment. Ausgabe ist prüfbar und wird erst nach Bestätigung gespeichert.
- Aktive Einheiten werden sofort persistent angelegt und nach App-Neustart
  fortgesetzt. Sätze sind während und nach dem Training editierbar.
- RPE, Pausentimer, Notizen, Satzhistorie und Progressive Overload sind
  Bestandteil des eigentlichen Workflows, nicht nur Datenbankfelder.
- Nach jeder Einheit erfassen Nutzer Schlaf, Muskelkater, Schmerzen und
  Satzleistung. Die Engine erklärt Volumen-, Last- und Deload-Empfehlungen.

### Ernährung

- Vier Mahlzeiten mit Hinzufügen, Bearbeiten, Verschieben und Löschen.
- Lebensmittel mit Gramm, Millilitern und Stückportion sowie Ballaststoffen,
  Zucker und Salz zusätzlich zu Kalorien und Makros.
- Schnellsuche und natürliche Mengeneingabe wie „150 g Haferflocken“.
  Bestehende Barcode- und Foto-Wege bleiben erhalten und werden entprellt.
- Mahlzeiten und ganze Tagesvorlagen speichern und erneut anwenden.
- Eigene Lebensmittel und Tagesziele bleiben editierbar.
- Garmin-Aktivkalorien werden separat ausgewiesen und nicht pauschal zum
  Kalorienziel addiert. Das verhindert die bisherige mögliche Doppelzählung.

### Gesundheit und Garmin

- Gesundheitstrends für Schlaf, HRV, Ruhepuls, Stress, Body Battery, Schritte,
  Gewicht und Trainingsload, soweit die Datenquelle sie tatsächlich liefert.
- Inkrementeller Sync statt sequenziellem Neuaufruf eines ganzen Jahres.
- Pro Datenbereich sichtbarer Status: erfolgreich, unavailable oder Fehler.
  Teildaten werden ausdrücklich als unvollständig gekennzeichnet.
- Verbindungsfehler bleiben im State sichtbar; Cache und Offline-Nutzung
  bleiben erhalten. Zugangsdaten werden niemals erfragt oder protokolliert.

## 4. Architektur und Migration

### Flutter / Drift

Schemaversion 1 wird auf 2 migriert. Bestehende Tabellen und Daten bleiben
erhalten. Neu beziehungsweise erweitert werden:

- Exercises und TemplateExercises für Bibliothek und Vorlagen;
- WorkoutTemplates für freie und generative Routinen;
- MealTemplates und MealTemplateItems;
- SyncTombstones für Löschungen;
- zusätzliche Felder für Mikro-Nährstoffe, Portionen, aktive Sessions,
  Zeitstempel und Synchronisationszustand.

Migrationen werden mit einer gefüllten Version-1-Datenbank getestet. Der
Drift-Generated-Code wird reproduzierbar neu erzeugt und nicht von Hand
gepflegt.

Neue reine Dart-Module kapseln Trainingsgenerierung, adaptive Empfehlungen,
Progressive Overload und Ernährungstext-Parsing. Dadurch sind die fachlichen
Regeln ohne Widgets und ohne Netzwerk prüfbar.

### Backend / Postgres

Schemaversion 2 wird additiv auf 3 migriert. Ergänzt werden Vorlagen,
Übungsbibliothek, Mahlzeitenvorlagen, erweiterte Nährwerte, Aktualisierungs-
zeitpunkte und Tombstones. Bestehende Konten und Trainingsdaten bleiben
erhalten. Schreibrouten validieren weiterhin mit zod und Nutzerzugehörigkeit.

Sync erhält Updates und Löschungen statt ausschließlich Add-only-Push.
Konflikte werden über Client-ID, updated_at und Tombstones deterministisch
behandelt. Ein späterer mehrgeräteübergreifender Pull bleibt ausdrücklich von
einem lokalen Backup-Upload getrennt.

### Garmin-Adapter

Der vorhandene Adapter bleibt austauschbar. Sync sammelt Endpoint-Status und
begrenzt Historie sowie Parallelität. Die Hintergrundfrequenz wird anhand
Tatsachenlast und Sichtbarkeit reduziert. Keine offizielle Trainings- oder
Health-API wird ohne Vertrag als vorhanden dargestellt.

## 5. Direction Contract: Dark Lab

THESIS: VRTX macht den aktuellen Trainingszustand und die nächste konkrete
Handlung sofort erfassbar; es verweigert sich einem austauschbaren Dashboard
aus gleichförmigen Fitness-Karten.

OWN-WORLD: Graphitflächen #0B0D0C und #141816, Voltgrün #C7F464, warme
Weißwerte, vollständige feine Rasterlinien, 10-pixel-Radien, kompakte
Datenzeilen und eine markante aktive Trainingsleiste. Hellmodus nutzt warmes
Nebelgrau statt reinem Weiß.

STORY: Nutzer erkennt Bereitschaft und Tagesfokus, startet oder setzt eine
Einheit fort, erfasst Sätze ohne Formularwechsel und sieht danach die
Begründung der nächsten Belastungsempfehlung.

FIRST VIEWPORT: Oben Tagesfokus und Datenqualität, darunter die aktive oder
nächste Trainingseinheit als dominante Arbeitsfläche mit primärer Aktion;
 erst danach kompakte Gesundheits- und Ernährungsdaten.

FORM: seed: none (unavailable). Die Direction wurde über das strukturierte
Frage-Tool gewählt, weil die im Skill geforderten Impeccable-Skripte in der
Umgebung nicht mitgeliefert werden. Nutzerwahl: „Dark Lab“.

FINISH: "unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance"

## 6. Umbau in prüfbaren Ausbaustufen

A. Sicherung, Baseline, Plan und Designvertrag.
B. Drift-/Postgres-Migrationen und reine Fachlogik mit Tests.
C. Trainingsbibliothek, Vorlagen, Generator und persistenter Session-Workflow.
D. Ernährungseditor, Portionen, Mikro-Nährstoffe und Mahlzeitenvorlagen.
E. Garmin-Status, inkrementeller Sync und Update-/delete-fähige Synchronisation.
F. Dark-Lab-Oberfläche, responsive Navigation und aktive Trainingsleiste.
G. Vollständige Tests, echte Screenshot-Sichtprüfung in zwei Runden,
   Dokumentation und Diff-Audit.

Jede Stufe wird erst als umgesetzt berichtet, wenn ihr Code und ihre Tests
vorliegen. Teilergebnisse werden nicht als vollständiger 2.0-Release bezeichnet.

## 7. Test- und Abnahmeplan

- Migration 1→2 mit Bestandsdaten und Postgres 2→3 additiv.
- Generator: zulässige Wochenstruktur, Zeitbudget, Equipment und keine leeren
  Pflichtübungen; adaptive Grenzfälle und nachvollziehbare Begründungen.
- Session: Start, Neustart/Resume, Satz bearbeiten, löschen, RPE, Abschluss
  ohne gültige Sätze verhindern, kein asynchroner State-Zugriff nach dispose.
- Ernährung: Parse-, Portions-, Mikro-Nährstoff-, Bearbeitungs- und
  Vorlagenfälle; Scanner löst pro Erkennung nur einmal aus.
- Sync: Update, Delete, Tombstone, Fehler und erneuter Versuch.
- Garmin: Teilausfall mit sichtbarem Status, keine stillen Teildaten.
- Danach flutter analyze, vollständiger flutter test, npm run check,
  npm test und npm run build ohne einen einzigen Fehlschlag.
- Visuell: aktuelle Screenshots bei 375, 768, 1024 und 1440 px, hell/dunkel,
  reale und lange Inhalte sowie Leer-, Lade-, Fehler- und Aktivzustände.
  Mindestens zwei dokumentierte Reviewrunden; Goldens ersetzen keine native
  Laufzeitprüfung.

## 8. Risiken, Grenzen und Rollback

- Der inoffizielle Garmin-Zugang kann sich ändern. Die App bleibt lokal
  nutzbar; kein Livetest ohne Tims freiwillige Anmeldung.
- Adaptive Empfehlungen sind regelbasiert und erklärenbar. Sie ersetzen keine
  medizinische oder therapeutische Beurteilung.
- Natürliche Ernährungseingabe ist ein deterministischer Parser über die
  vorhandene Lebensmittelbibliothek, keine unbelegte KI-Mengenschätzung.
- Vor einem späteren Deploy sind Postgres-Backup, Bestandsinstallations-Test
  und Rollback-Image-Tag Pflicht. Additive Spalten werden nicht destruktiv
  zurückgebaut.
- Ohne Deploy ist der Rollback der gesicherte Workspace einschließlich Git-
  Metadaten; anschließend Diff und Tests erneut prüfen.

## 9. Definition von fertig

Fertig bedeutet zunächst ein vollständig geprüfter Release Candidate im
Workspace, nicht ein Deployment. Alle genannten Kernwege müssen tatsächlich
bedienbar und getestet sein. Nicht umgesetzte MCI-Funktionen, offizielle
Garmin-APIs, Spracherkennung, native Laufzeittests und Livetests werden
ausdrücklich als offen benannt. Versionen, CHANGELOG, README, PRODUCT,
DESIGN und STAND werden erst nach dem grünen Gesamtlauf synchronisiert.
## 10. Verifizierter Release-Stand am 27.12.2026

Die umgesetzten Inkremente umfassen die Drift- und Postgres-Migrationen,
Trainingsbibliothek, Vorlagen, Generator, persistenten Session-Workflow,
adaptive Empfehlungen, Ernährungseditor und Mahlzeitenvorlagen, Garmin-Status
und Endpunktberichte sowie das Dark-Lab-Farbsystem.

Verifiziert wurden Flutter 3.50.4 mit `flutter analyze --no-fatal-infos` ohne
Errors oder Warnings, aber mit 34 Info-Befunden `deprecated_member_use`
(Material-Import und `GlobalMaterialLocalizations`), 82/82 Flutter-Tests,
TypeScript-Check, 50/50 Backend-Tests und Backend-Build. Die visuelle Suite
umfasst 72 von 72 Tests und 88 hash-identische Goldens im Wiederholungslauf. Der Toolchain-Vergleich prüfte 88 Paare metrisch und in
zehn Kontaktabzügen sichtbar; 16 waren byteidentisch, bei 72 zeigten sich
ausschließlich geringfügige Rasterungsdifferenzen ohne Layout-, Inhalts-
oder Farbänderung.
Release-APK und App Bundle wurden mit dem dedizierten Schlüssel erzeugt und
statisch geprüft. Actionlint ist ohne Befund.

Die Definition von fertig in Abschnitt 9 ist für das gesamte 2.0-Zielbild weiter
nicht erfüllt. Native Android-/Windows-Laufzeittests, echter Garmin-Livetest und
die restliche fachliche Abnahme bleiben offen. Release 1.1.0 ist ein
installierbarer Zwischenstand, kein vollständiger 2.0-Release. Produktion und
Downloads-Hub wurden nicht verändert.
