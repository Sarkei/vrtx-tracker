# Produktvertrag: VRTX Tracker, Arbeitsstand 2.0

Stand: 27.12.2026. Verbindlich für den freigegebenen Release-Stand 1.1.0.
PLAN-2.0 beschreibt das Zielbild; dieser Vertrag hält den derzeitigen Umfang
und die noch offene Abnahme fest.

## Auftrag

VRTX soll ab dem ersten Start verständlich sein, sich mit wenigen Angaben an
den Nutzer anpassen und auch ohne Garmin einen vollen Nutzen bieten. Garmin ist
ein optionaler Anmelde- und Datenweg, keine Voraussetzung für die App. MCI dient
ausschließlich als funktionale Referenz; Code, Marke, Texte und Assets werden
nicht kopiert.

## Nutzerwege

### Mit Garmin

Garmin-E-Mail und Garmin-Passwort auf dem Willkommensbildschirm. Bei
Zwei-Faktor-Authentifizierung erscheint ein eigener Codeschritt. Nach erfolgreicher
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
7. Gesundheitsseite mit lokalen Körper-, Wasser-, Trainings- und Cardio-Inhalten
   sowie Garmin-Status, Endpunktberichten und Aktivitätsdetails bei Verbindung.
8. Dark-Lab-Darstellung, responsive Navigation und aktive Trainingsleiste.
9. Einstellungen für Profil, VRTX-Konto und Sync, Garmin, Erinnerungen,
   Darstellung, Onboarding und Abmeldung.

## Konten und Daten

- Garmin-Zugangsdaten werden nicht als VRTX-Passwort gespeichert oder protokolliert.
- Eine gleiche E-Mail allein verknüpft kein bestehendes Passwortkonto mit Garmin.
- Garmin-only-Konten können ein VRTX-Passwort zur Wiederherstellung setzen.
- Lokale Daten sind nach Identität getrennt. Abmelden oder Garmin trennen löscht
  keine lokalen Daten; eine stille Übertragung in ein anderes Konto findet nicht statt.
- Drift-Migration 1 zu 2 und Postgres-Migrationen bis 3 erhalten Bestandsdaten.
- Sync unterstützt Updates, Löschungen und Tombstones. Garmin-Teilausfälle
  überschreiben erfolgreiche Bestandswerte nicht mit leeren Werten.

## Nicht-Ziele und Grenzen

- Keine offizielle Garmin-Health-API und kein Wechsel des Garmin-Anbieters.
- Kein vollständiger mehrgeräteübergreifender Pull und keine vollständige
  bidirektionale Konfliktlösung.
- Adaptive Empfehlungen sind keine medizinische oder therapeutische Diagnose.
- Commit, Push, Tag und GitHub Release `v1.1.0` sind ausdrücklich freigegeben.
  Produktions-Deploy und Downloads-Hub-Eingriffe sind nicht freigegeben.
- Kein echter Garmin-Livetest ohne freiwillige Anmeldung durch Tim.

## Abnahmeprotokoll am 27.12.2026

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
