# PRUEFUNG.md — Verbindliche Funktions-Prüfliste vor jedem Push / Release

Diese Liste wird vor **jedem** Push und **jedem** Release vollständig abgearbeitet.
Ein Release wird nur geschnitten, wenn alle automatisiert prüfbaren Punkte grün sind.
Punkte, die nur ein echtes Gerät beweisen kann, stehen am Ende als Geräte-Test-Liste
und werden in den Release-Notes ausdrücklich als „nicht gerätegetestet" benannt.

## Prüf-Gates (gelten immer, für alle Bereiche)

| Gate | Methode | Pflicht-Ergebnis |
|---|---|---|
| Statische Analyse App | `flutter analyze` | 0 Fehler, 0 Warnungen |
| App-Tests gesamt | `flutter test` (komplette Suite, lokal) | alle bestanden |
| Server-Tests | `npm test` im `server/` | alle bestanden |
| Server-Typcheck | `npx tsc --noEmit` | fehlerfrei |
| Server-Live-Smoke | `server/test/live-smoke.test.ts` (echter Server, echte HTTP-Routen) | alle Routen mit erwartetem Status |
| CI (GitHub) | Pflicht-Checks `app`, `backend`, `postgres-checks` auf dem PR | alle grün |
| Durchklick-Smoketest | Android-Emulator in der CI (`integration_test/smoke_durchklick_test.dart`) | alle Szenarien grün, Screenshots als Artefakt |
| Release-Artefakte | Tag-Workflows (Android-APK, Windows) | APK + AAB hängen am GitHub-Release |
| Auslieferung | Downloads-Hub Stichprobe (Android-Ansicht) | neue Version wird angezeigt |

## Funktionsliste

### Konto & Zugang
| Funktion | Prüfmethode |
|---|---|
| Registrieren / Anmelden / Abmelden (JWT + rotierende Refresh-Tokens, Token-Version) | Server-Tests + Live-Smoke (Register 201, Login 200, /auth/me 200) |
| Abmelden → App landet ohne Neustart auf dem Anmeldescreen; von dort erneute Anmeldung möglich | Durchklick; Regressionstest mit werfendem Secure-Storage-Mock in test/state/settings_test.dart |
| Passwort ändern (mit Alt-Passwort) | Live-Smoke (200), Server-Tests |
| Konto löschen (mit Passwort, zweistufige UI-Bestätigung) | Live-Smoke (200, Login danach 401), Widget-Tests |
| Passwort-Reset | nur per NAS-Admin (kein Mail-Kanal) — dokumentierte Einschränkung |
| Lokaler Modus ohne Konto, getrennte DB pro Identität | Widget-/State-Tests |

### Sync & Backup
| Funktion | Prüfmethode |
|---|---|
| Push-Sync aller Entitäten (Batch pro Entitätsgruppe) | Server-Tests, State-Tests |
| Konfliktregeln (neueres `updated_at` gewinnt, Tombstone-Abgleich) | Server-Tests |
| Pull / „Daten wiederherstellen" (Einstellungen) | Live-Smoke (Sync-Pull 200), Widget-Tests |
| Konto-Export (JSON) | Live-Smoke (200), Widget-Tests |
| JSON-Backup v2 (inkl. Trainingspläne, Übungsbibliothek, Einstellungen), Import v1 + v2, Teilen-Dialog (share_plus, Zwischenablage als Fallback) | Roundtrip-Tests (Export → Import → gleiche Daten), Widget-Tests |
| GPX-Export von Aktivitäten/Routen | Unit-Tests |
| Undo-SnackBars (Tagebuch, Cardio-Pläne, Verletzung beenden) | Widget-Tests |

### Training
| Funktion | Prüfmethode |
|---|---|
| Übungsbibliothek, Trainingsvorlagen | Widget-Tests |
| Plangenerator (regelbasiert, Ruhetage), strukturierter Editor | Widget-/Unit-Tests |
| Trainings-Player (Satztypen, Supersätze, Zirkel, EMOM, AMRAP), aktive Trainingsleiste | Widget-Tests |
| Sprachausgabe TTS (Warteschlange, Stopp, Wiederholung) | Unit-Tests (Logik); Klang nur Geräte-Test |
| Adaptive Empfehlungen (Progressive Overload, Deload) | Unit-Tests |
| PR-Historie, Scheibenrechner | Widget-/Unit-Tests |
| Verletzungen verwalten | Widget-Tests |

### Cardio & GPS
| Funktion | Prüfmethode |
|---|---|
| GPS-Tracking (sportartspezifische Qualitätsfilter, Live-Karte, Distanz/Dauer/Pace, Pause/Weiter) | Unit-Tests (Filter/Distanz-Logik), Smoketest-Station |
| Aufzeichnungs-Entwurf (Draft-Persistenz, Wiederherstellen-Dialog nach Abbruch) | Widget-Tests (`tracking_draft_test`) |
| Routen + Valhalla-Routing (Shapes, Manöver, Navigation) | Unit-Tests, Server-Tests |
| Cardio-Pläne (Readiness-basiert) | Widget-Tests |

### Ernährung
| Funktion | Prüfmethode |
|---|---|
| Tagebuch, Echtzeit-Suche, eigene Lebensmittel anlegen/bearbeiten | Widget-Tests, Server-Tests (inkl. Postgres-Checks in CI) |
| Barcode-Scan (Kamera-Start, Berechtigungs-Flow: anfragen / dauerhaft verweigert → Einstellungen-Button) | Widget-Tests (Berechtigungs-Zustände); echter Scan nur Geräte-Test |
| Foto-Analyse (Mistral Vision; Fehler-Logging + 1 Retry bei 429/5xx serverseitig; „Analyse erneut versuchen" ohne neue Aufnahme) | Server-Tests (`vision.test.ts`: Retry-Pfade, 401 ohne Retry), Live-Smoke (Foto 200 mit KI-Stub), Widget-Test Foto-502-Retry |
| „Mahlzeit beschreiben" (Text-KI; Portions-Schätzung mit `mengeGeschaetzt`-Kennzeichnung statt „?"; Ergebnis-Karten mit Inline-Gramm-Korrektur) | Server-Tests (`text-ai.test.ts`), Widget-Tests, Smoketest Szenario 3 |
| Rezepte (skalierbar), Einkaufsliste aus Rezepten | Widget-Tests |
| Mahlzeiten-/Tagesvorlagen | Widget-Tests |
| Wasser-Tracker, Fasten-Timer (16:8 / 18:6 / 20:4) | Widget-Tests |
| Makro- + Mikronährstoff-Auswertung | Unit-/Widget-Tests |
| kcal-Karte (Start + Ernährung): ausschließlich den aktuellen Gesamtverbrauch als kcal-Zahl anzeigen; keine Budget-Zahlen (Zielbudget, Basis, „übrig“) auf diesen Karten | Widget-Tests; Anzeige-Stichprobe auf Start und Ernährung |

- [ ] Ernährung: Makros (Eiweiß/Kohlenhydrate/Fett) sind nur einmal sichtbar.

### Gesundheit
| Funktion | Prüfmethode |
|---|---|
| Garmin-Sync (inkrementell, sichtbarer Status statt stiller Fehler) | Server-Tests, Live-Smoke (Status 200, Sync 409 unverbunden) |
| Garmin-Sync: Gestern wird trotz frischer (<24 h) Server-Zeile immer final nachgeholt; die Sync-Meldung zeigt den Server-Bestand (Tage auf dem Server) und benennt übersprungene Tage als ‚bereits aktuell'. | Server-Tests (`garmin-sync-fenster.test.ts`), Unit-Tests (`garmin_test.dart`) |
| Garmin-Historie-Backfill (automatisch einmalig beim Start, bis 365 Tage per Knopf) | State-Tests; Live-Daten nur Geräte-Test mit echtem Konto |
| Garmin-Detailansichten (Diagramme, Historie) | Widget-Tests |
| Health Connect Hybrid: HC führt Basisdaten (Schritte, Distanz, Kalorien, Etagen, SpO₂, Atem, HRV, VO₂max, Schlafphasen), Garmin-Exklusivwerte (Stress, Body Battery, Readiness u. a.) bleiben Garmin; Merge-Matrix + Provenienz `quellen` in syncStatusJson | Core-Tests (`gesundheit_merge_test`, `health_connect_test`), State-Tests (Matrix, Lesefehler, Backfill), Widget-Tests (Karte: letzter Sync/Fehler; Screen: Quellen-Label); echte Berechtigungen/Daten nur Geräte-Test |
| kcal-Konsistenz: dieselbe Gesamt-kcal-Zahl auf Start, Ernährung und Vital; Aktiv + Passiv = Gesamt (Split-Summen-Check); das angezeigte Quellen-Label entspricht der Block-Quelle (Health Connect oder Garmin) | State-/Widget-Tests; Summen- und Quellen-Stichprobe auf dem Gerät |
| Health Connect Aktivitäten-Import (clientId `hc-`, Dedup ±10 Min. lokal + gegen Garmin-Liste) + Körperfett lokal (Schema 9, nicht im Server-Sync) | State-Test Workout-Import/Dedup; Migrationstest Schema 9; Geräte-Test |
| Berechtigungsliste: Die in der App angefragten HC-Typen (healthConnectAlleTypen) gegen die READ_*-Deklarationen im Overlay-Manifest abgleichen | automatischer Test test/data/health_connect_manifest_test.dart muss grün sein; Geräte-Stichprobe: Dialog zeigt alle Typen (Distanz, Kalorien, SpO2, HRV, VO2max, Körperfett, Workouts …) |
| Gewichtsverlauf, Schlafphasen, Readiness, Trainingslast, Muskelkarte, Statistiken | Widget-/Unit-Tests |
| Vital: Der Fehler ‚heutiger Serverstand konnte nicht geladen werden' verschwindet nach erfolgreichem Laden von selbst (Vital-Screen erneut öffnen genügt) — kein Dauerbanner nach einem einmaligen Netzfehler. | State-/Widget-Tests (`heute_serverstand_test.dart`) |
| Lade-Robustheit: Ein transienter Fehler beim Neuladen (z. B. Flugmodus kurz an/aus) erzeugt kein rotes Fehlerband; erst ein anhaltender Fehler zeigt einen dezenten Hinweis; nach erfolgreichem Laden verschwindet der Hinweis | State-/Widget-Tests; Gerätetest mit kurzzeitigem Netzverlust |

- [ ] Ernährung: Im Kalorien-Ring gilt Aktiv + Passiv = Gesamt.
- [ ] Datenstand am Kalorien-Ring liegt nie in der Zukunft.
- [ ] Garmin-Sync-Meldung zeigt den gesamten Server-Bestand mit
  ältestem Datum (nach dem ersten Sync mit 2.5.1: bis zu 365 Tage);
  Verlauf ist in Vital/Statistik über diese Tage blätterbar.

### App-Rahmen
| Funktion | Prüfmethode |
|---|---|
| Startseite (Tagesbudget, Kacheln, Fehlerzustand) | Widget-Tests, Smoketest-Station |
| Start-Readiness: Die Start-Karte zeigt die Garmin-Readiness automatisch (Wert + Komponenten); ein manuelles Erfassen ist nicht mehr nötig | Widget-Tests; Geräte-Stichprobe mit Garmin-Readiness |
| Android-Home-Screen-Widgets | Build in CI; Anzeige nur Geräte-Test |
| Einstellungen (alle Gruppen, Konto-/Wiederherstellen-Bereich) | Widget-Tests, Smoketest-Station |
| i18n Deutsch/Englisch (ARB, aktuell 954 Keys; Rest-Hartkodierungen dokumentiert) | analyze + Tests in beiden Locales (Smoketest erzwingt Deutsch) |
| Onboarding | Smoketest-Station |

### Strava (dormant, bis Tim API-Zugangsdaten hinterlegt)
| Funktion | Prüfmethode |
|---|---|
| Status „nicht konfiguriert" (503 auf auth-url ohne Env) | Live-Smoke (Strava-Status 200, auth-url 503) |
| Verbinden/Trennen/Upload (OAuth, verschlüsselte Tokens) | Server-Tests mit Mock-Strava, Widget-Tests der Karte |

### Server (alle Routen)
Live-Smoke durchläuft real: Register, Login, /auth/me, Ernährung (Foto mit KI-Stub,
Text mit Schätz-Flag, eigenes Lebensmittel), Sync-Pull, Konto-Export, Passwortwechsel,
Konto-Löschung, Garmin-Status/Sync/Reihe, Strava-Status/auth-url.
Dazu: `npm test` komplett, `tsc`, Postgres-Checks in der CI (Migrationen/Schema).

## Ergebnis dieses Laufs (v2.3.2, 2027-01-01)

| Gate | Ergebnis |
|---|---|
| `flutter analyze` | 0 Fehler, 0 Warnungen (120 Infos: bekannte SDK-Deprecation u. a.) |
| `flutter test` gesamt (lokal) | **426/426 bestanden** |
| Server `npm test` | **150/150 bestanden** |
| Server `tsc --noEmit` | fehlerfrei |
| Server-Live-Smoke | 17 Routen real durchlaufen, alle mit erwartetem Status |
| Ziel-Tests der 5 Fix-Pakete (P1–P5) | alle grün (Vision-Retry, Text-KI-Schätzung, Barcode-Berechtigungs-Flow, Garmin-Backfill/Fehler-Provider, Health-Connect-Karte/SDK-Status) |
| CI Pflicht-Checks + Emulator-Smoketest (inkl. neuem Szenario 3) | Gate vor Merge — Ergebnis steht im PR |
| Tag-Workflows / Hub-Stichprobe | Gate nach Release — Ergebnis steht in den Release-Notes |

## Blinde Flecken — nur echter Geräte-Test beweist (für Tim, nach jedem Release)

1. Echter Barcode-Scan mit der Kamera des Pixel 10 Pro (inkl. Berechtigungs-Dialog).
2. Echte Health-Connect-Berechtigung erteilen + Sync (FragmentActivity-Fix).
3. Garmin-Sync und Backfill-Anzeige auf dem Gerät mit Tims echtem Konto.
4. Mistral-Live-Call mit einem echten Handy-Foto (Foto-Analyse).
5. GPS-Aufzeichnung draußen (Signalqualität, Pausen-Verhalten).
6. Home-Screen-Widgets auf dem echten Launcher.
7. App-Gefühl/Performance auf dem echten Gerät.
