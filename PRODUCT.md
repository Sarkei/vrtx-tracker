# Produktvertrag: VRTX Tracker, Arbeitsstand 2.0

Stand: 28.12.2026. Der erste Abschnitt beschreibt den aktuellen, geprüften
Arbeitsstand. Die späteren Abschnitte halten das Bestandsprodukt und historische
Release-Abnahmen fest. PLAN-2.0 beschreibt das weitergehende Zielbild.

## Aktueller Arbeitsstand: Auswertung und Gesundheit

Status: App 1.6.0+160 und Backend 1.6.0. Release 1.6.0 einschließlich Commit,
Push, Tag, nativer Builds, Downloads-Hub und Backend-Deploy ist freigegeben.

Die bisherige Statistik heißt jetzt „Auswertung“, weil sie Training, Schlaf,
Gesundheit und Erholung gemeinsam auswertet. Die Bereiche 7 Tage, 30 Tage,
90 Tage und 12 Monate trennen „Training“ und „Gesundheit und Erholung“.
Kennzahlen, Muskelgruppen und Diagramme öffnen responsive Detail-Sheets.
Linien- und Balkendiagramme besitzen Datums- und Werteachsen, Einheiten,
Raster, Tooltips und Einzelwertdetails. Die Muskelgruppenauswertung folgt dem
gewählten Zeitraum und gibt keine irreführende allgemeine Wochenempfehlung.

Die Gesundheitsseite ist in „Heute“, „Erfassen und Verwalten“ und „Garmin“
gegliedert. Erfassungsformulare sind standardmäßig eingeklappt. Gesundheits-
und Aktivitätsdetails verwenden deutsche Zahlenformate und eindeutige
Einheiten. „Serververlauf laden“ importiert ausschließlich den vorhandenen
VRTX-Serverbestand über `GET /api/garmin/reihe` und löst keinen externen
Garmin-Abruf aus. „Bei Garmin aktualisieren“ und der optionale einjährige
Abruf bleiben separate, ausdrücklich externe Aktionen. Gespeicherte
Aktivitäten bleiben über ein angemeldetes VRTX-Konto auch bei getrennter
Garmin-Verbindung abrufbar.

Das lokale Drift-Schema 4 vereinigt kanonische und ISO-Datumsschlüssel
daten-erhaltend. Leere Importfelder löschen keine Nicht-null-Bestandswerte;
auch ein älterer Import darf neue Nicht-null-Werte übernehmen, während der
jeweils neueste `aktualisiert`-Zeitstempel erhalten bleibt. Die Datumsprüfung
akzeptiert nur echte Kalendertage und strikte ISO-Zeitstempel. PostgreSQL-
DATE-Werte werden serverseitig als unveränderte Kalendertage gelesen.

## Verifikation von Release 1.6.0

Am 28.12.2026 bestanden 134/134 Flutter-Tests, 76/76 visuelle Tests mit 176
stabilen Goldens und 63/63 Backend-Tests nach frischem `npm ci`. BuildRunner,
Formatprüfung, TypeScript und Backend-Build waren erfolgreich. Die
Flutter-Analyse meldete 0 Fehler, 0 Warnungen und 49 bekannte
Deprecation-Hinweise. Actionlint, `git diff --check` und Gitleaks für
bereinigte Quelle, Git-Historie und Git-Konfiguration waren ohne Befund. Zwei
Sichtprüfungsrunden und die abschließende Kontrolle der geänderten Bilder
wurden tatsächlich durchgeführt. Eine zusätzliche Achsenprüfung mit 10/10
temporären Tests und 50 Aufnahmen sowie geometrische Navigationstests bei 320,
375 und 420 px ergänzten die Kontrolle. Physische native Tests, die echte
Garmin-Abnahme und eine formale Accessibility-Prüfung bleiben offen.

## Historischer Release-Abschnitt: Garmin-Profilvorschlag und MFA-Hinweis

Status: App 1.2.0+120 und Backend 1.2.0. Commit, Push, Tag, native
Release-Builds, Backend-Deploy und die Erweiterung des Downloads-Hubs wurden am
27.12.2026 ausdrücklich freigegeben. Die reale Garmin-Abnahme durch Tim bleibt
offen.

Nach Garmin-Login und optionalem MFA werden vorhandene, zuverlässige Werte als
editierbare Vorschläge angezeigt. Der Name folgt der Priorität `fullName`,
`displayName`, `userName`. Beim Gewicht wird der späteste plausible Einzel-Eintrag
verwendet, nicht ein Perioden-Durchschnitt. Herkunft und Wiegedatum sind sichtbar.

Fehlende Werte bleiben Pflichtfelder. Größe, Lebensalter und Geschlecht werden
nicht aus untypisierten Garmin-Feldern abgeleitet. Trainingsziel, Erfahrung,
Trainingstage und Geschlecht erfordern bei einem neuen Profil eine ausdrückliche
Auswahl. Es gibt keine stillen Standardwerte und keinen automatischen Abschluss.

Beim MFA-Schritt erklärt die App den von Garmin beziehungsweise der
Garmin-Bibliothek gemeldeten Übertragungsweg. Bei E-Mail steht ausdrücklich,
dass der Code an die hinterlegte Adresse gesendet wird und im Postfach zu
finden ist. SMS und Authenticator erhalten eigene Hinweise. Fehlt eine
verwertbare Methodenangabe in der API-Antwort oder verwendet die App ein
älteres Backend, erscheint ein neutraler Hinweis ohne geratenen Kanal.
Dieselbe Logik gilt beim Verknüpfen in den Einstellungen.

Bestandsprofile und Konten werden nicht vermischt. Ein additiver lokaler Snapshot
erhält das Lokalprofil über Kontowechsel und Neustart. Eine erste lokale Nutzung
nach einem Konto beginnt ohne dessen Profil. Die Settings-Version bleibt 2.
Ein Vorschau-Fehler verwirft den erfolgreichen Login nicht; Teilausfälle werden
getrennt angezeigt. Echte Garmin-Zugangsdaten werden nicht angefordert oder
protokolliert.

## Auftrag

VRTX soll ab dem ersten Start verständlich sein, sich mit wenigen Angaben an
den Nutzer anpassen und auch ohne Garmin einen vollen Nutzen bieten. Garmin ist
ein optionaler Anmelde- und Datenweg, keine Voraussetzung für die App. MCI dient
ausschließlich als funktionale Referenz; Code, Marke, Texte und Assets werden
nicht kopiert.

## Nutzerwege

### Mit Garmin

Garmin-E-Mail und Garmin-Passwort auf dem Willkommensbildschirm. Bei
Zwei-Faktor-Authentifizierung erscheint ein eigener Codeschritt, der den
bekannten Übertragungsweg und den Ort des Codes erklärt. Nach erfolgreicher
Anmeldung wird ein VRTX-Konto gefunden oder neu angelegt. Danach folgt das
Onboarding, sofern das Konto noch keins abgeschlossen hat.

### Mit VRTX-Konto

Über „Ohne Garmin fortfahren“ öffnet sich die Konto-Anmeldung mit Login und
Registrierung. Die Server-Adresse wird vor dem ersten Request gespeichert und
verständlich erklärt. Danach folgt das Onboarding.

### Lokal

Über „Ohne Garmin fortfahren“ und „Nur auf diesem Gerät“ startet direkt das
Onboarding. Es sind keine Server-Adresse, keine E-Mail und kein Passwort nötig.
Training, Cardio, Ernährung, Körperdaten und Erinnerungen funktionieren lokal.

## Aktueller sichtbarer Umfang

1. Initialisierung, zentrales Routing und drei getrennte Zugänge.
2. Vierstufiges Onboarding mit Validierung und modusspezifischem Abschluss.
3. Personalisierte Startseite mit lokalen Inhalten und optionalem Garmin-Bereich.
4. Trainingsbibliothek, Vorlageneditor, Plangenerator, persistente Einheiten,
   Resume, Satzbearbeitung, Pausen und Verlauf.
5. Regelbasierte adaptive Empfehlungen und Progressive Overload nach erfasstem
   Trainingsfeedback. Schmerzen und Warnsignale führen nicht zu automatisch
   höherer Belastung.
6. Ernährungstagebuch mit vier Mahlzeiten, Schnellerfassung, Portionen,
   Mikro-Nährstoffen, Bearbeiten, Verschieben, Löschen und Mahlzeitenvorlagen.
7. Auswertung mit getrennten Trainings- und Gesundheitsbereichen, wählbaren
   Zeiträumen, interaktiven Diagrammen, Muskelgruppen und Detail-Sheets.
8. Ruhige Gesundheitsseite mit Tageswerten, einklappbarer Erfassung, lokalen
   Körper-, Wasser-, Trainings- und Cardio-Inhalten sowie getrennten Aktionen
   für VRTX-Serverbestand und externen Garmin-Abruf.
9. Dark-Lab-Darstellung, responsive Navigation mit Kurztiteln unter 420 px und
   aktive Trainingsleiste.
10. Einstellungen für Profil, VRTX-Konto und Sync, Garmin, Erinnerungen,
    Darstellung, Onboarding und Abmeldung.

## Konten und Daten

- Garmin-Zugangsdaten werden nicht als VRTX-Passwort gespeichert oder protokolliert.
- Eine gleiche E-Mail allein verknüpft kein bestehendes Passwortkonto mit Garmin.
- Garmin-only-Konten können ein VRTX-Passwort zur Wiederherstellung setzen.
- Lokale Daten sind nach Identität getrennt. Abmelden oder Garmin trennen löscht
  keine lokalen Daten; eine stille Übertragung in ein anderes Konto findet nicht statt.
- Drift-Migrationen bis zum lokalen Schema 4 und Postgres-Migrationen bis 4 erhalten Bestandsdaten.
- Sync unterstützt Updates, Löschungen und Tombstones. Garmin-Teilausfälle
  überschreiben erfolgreiche Bestandswerte nicht mit leeren Werten.

## Nicht-Ziele und Grenzen

- Keine offizielle Garmin-Health-API und kein Wechsel des Garmin-Anbieters.
- Kein vollständiger mehrgeräteübergreifender Pull und keine vollständige
  bidirektionale Konfliktlösung.
- Adaptive Empfehlungen sind keine medizinische oder therapeutische Diagnose.
- Historische Release-Freigaben sind in CHANGELOG.md und STAND.md dokumentiert.
  Für Release 1.2.0 gilt die Freigabe im ersten Abschnitt.
- Kein echter Garmin-Livetest ohne freiwillige Anmeldung durch Tim.

## Historisches Abnahmeprotokoll Release 1.1.0 am 27.12.2026

Flutter 3.50.4: `flutter analyze --no-fatal-infos` ohne Errors oder Warnings;
34 Info-Befunde `deprecated_member_use` (Material-Import und
`GlobalMaterialLocalizations`). 82 von 82 Flutter-Tests sowie TypeScript-Check,
Backend-Build und 50 von 50 Backend-Tests sind grün.
Die visuelle Suite umfasst 72 von 72 Tests und 88 hash-identische Goldens im
Wiederholungslauf. Der Toolchain-Vergleich prüfte 88 Paare metrisch und in
zehn Kontaktabzügen sichtbar; 16 waren byteidentisch, bei 72 zeigten sich
ausschließlich geringfügige Rasterungsdifferenzen ohne Layout-, Inhalts-
oder Farbänderung.
Release-APK und App Bundle wurden mit dem dedizierten Schlüssel erzeugt und
statisch auf Signatur, Metadaten, Zipalign und 16-KB-Ausrichtung geprüft.
Actionlint ist für sämtliche Workflows ohne Befund.

Die vollständige Definition von fertig aus PLAN-2.0 ist für das gesamte
2.0-Zielbild weiter nicht erfüllt: native Android-/Windows-Laufzeittests, echter
Garmin-Livetest und restliche fachliche Abnahme bleiben offen. Release 1.1.0 ist
daher ein installierbarer Zwischenstand, kein abgeschlossener 2.0-Release und
keine Play-Store-Veröffentlichung.
