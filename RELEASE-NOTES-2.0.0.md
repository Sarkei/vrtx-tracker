# VRTX Tracker 2.0.0

App 2.0.0+200 und Backend 2.0.0, 30.12.2026.

## Neu

- Tagesvorlagen speichern den vollständigen Ernährungstag einschließlich Mahlzeiten, Portionen und Nährwerten. Anwenden erzeugt neue Tagebucheinträge, ohne die Quelle oder bereits angewendete Tage zu verändern. Löschungen und Synchronisation sind enthalten.
- Eigener Gewichtsverlauf für 30 Tage, 90 Tage und zwölf Monate. Ausschließlich tatsächlich gespeicherte Körperdaten werden dargestellt, fehlende Messtage werden nicht interpoliert.
- Trainingslast als Volumenverlauf aus Gewicht × Wiederholungen erledigter lokaler Sätze. Offene Sätze sowie fehlende oder unplausible Angaben sind ausgeschlossen; Formel und Zählung sind in den Details sichtbar.
- Verdichtete Schlafübersicht mit Dauer, Score, Qualität, Tief-, Leicht-, REM- und Wachphasen sowie vorhandenen Nachtwerten. Fehlende Werte bleiben als fehlend kenntlich und werden nicht zu null.
- GPS-Tracking mit kontrollierten Zuständen für Bereitschaft, aktive Aufzeichnung, Pause, Fehler und Speichern.

## Verbessert

- Einstellungen mit sechs fachlichen Gruppen, schmalen Bereichsseiten und breiter Master-Detail-Darstellung.
- Gemeinsame responsive Dialoghülle für lange Inhalte, scrollbare Bereiche und erreichbare Aktionen. Trainingseditor, Trainingsdialoge und Tagesvorlagen verwenden diese Hülle.
- Foto-Analyse mit bytebasierter Erkennung von JPEG, PNG und WebP, gültiger Data-URI, begrenzter Dateigröße und verständlichen Timeout-Meldungen. App und Server verwenden getrennte, aufeinander abgestimmte Zeitlimits.
- Standard-Vision-Modell auf mistral-small-latest umgestellt und über VISION_MODEL sowie VISION_TIMEOUT_MS konfigurierbar.
- Garmin-Aktivitätenfenster mit robuster Validierung auf 1 bis 365 Tage, Standard 30 Tage und maximal 200 Einträgen.
- Kartenkontur einheitlich auf 10 px, überarbeitete Statusbänder, Onboarding-Darstellung und responsive Detailansichten.
- Trainings-, Mahlzeiten- und Tagesvorlagen sowie Sync-v2-Löschaufträge werden transaktional geschrieben. Ein Fehler beim Ersetzen der Einträge rollt den gesamten Request zurück, statt eine leere oder partielle Vorlage zu hinterlassen.

## Datenmigration

- Lokales Drift-Schema 4 auf 5: additive Tabellen für Tagesvorlagen und deren Einträge.
- PostgreSQL-Schema 4 auf 5: additive Tabellen tages_vorlagen und tages_vorlagen_items sowie ein Index. Bestandsdaten werden nicht gelöscht.
- Produktionsdump wiederhergestellt und Migration isoliert geprüft: 23 Bestandszählungen und insgesamt 777 Zeilen blieben erhalten, 25 Tabellen nach der Migration, Wiederholungslauf idempotent.

## Verifikation

- Flutter: 42/42 Testdateien in getrennten Prozessen, 212 Tests bestanden, 0 übersprungen. Analyse mit 0 Errors, 0 Warnings und 206 nicht fatalen Infos.
- Visuell: zwei Läufe mit jeweils 484 Tests und 832 stabilen Golden-Hashes. Alle 332 neuen oder geänderten Goldens wurden einzeln klassifiziert und in zwei dokumentierten Runden tatsächlich sichtgeprüft. Alle 500 unveränderten Dateien sind durch Kontaktbögen oder ältere Sichtnachweise abgedeckt.
- Backend: frisches npm ci, TypeScript-Check, Build, 74/74 Tests und npm audit mit 0 Schwachstellen.
- PostgreSQL: Migrationscheck mit Schema 5 und erhaltenen Bestandszählungen sowie separate Produktionskopie. Reale COMMIT- und ROLLBACK-Proben bestätigten die atomaren Sync-v2-Schreibzugriffe.
- Nativer Barcode-Test auf dem Android-Emulator: EAN 4006381333931, Kamera-Start, Doppel-Detection und Stopp, Produktsuche, Portionsdialog, Abbruch, Neustart, Rescan und Speichern erfolgreich.
- Actionlint, git diff --check sowie Gitleaks für Git-Historie und Release-Verzeichnis ohne Befund.

## Grenzen

- Physische Android- und Windows-Tests einschließlich Installation und Updatepfad, echte Android-Benachrichtigung, echter Garmin-Login/MFA/Livetest und reale Netzwerkwiederholung bleiben offen.
- Der Barcode-Nachweis gilt für den Android-Emulator und das geprüfte Fixture, nicht für physische Hardware oder jeden Foto-/Galerie-Fehlerpfad.
- Eine Play-Store-Veröffentlichung ist nicht Bestandteil dieses Releases.
