# Stand Restarbeiten (2027-01-01)

Basis: main f874f4d (v2.3.0), Branch `chore/restarbeiten`, PR #20.

## Pakete
- [x] 1. Tag-Workflows v2.3.0 verifiziert: Windows grün (53142780402). Android-APK rot (53142780279) + Smoke rot (53142455813) + CI rot (53142455812/53142780527). Drei Ursachen gefunden und gefixt: (a) vrtxVersion 2.2.0 statt 2.3.0 (version_test), (b) health-Plugin braucht compileSdk 37 statt 36 (AAR-Metadaten), (c) Health-Bibliothek braucht minSdk 26 statt 24 (Manifest-Merger). Fixes als Workflow-Schritte in android.yml + android-smoke.yml. Verifikation per workflow_dispatch auf dem Branch: Android-APK 53147384068 SUCCESS, Android-Smoketest 53147384505 SUCCESS, PR-CI 53146100279 SUCCESS. Hinweis: minSdk steigt 24→26 (Android 8.0+), durch Health Connect erzwungen.
- [x] 2. i18n: ARB-Keys 75 → 954 (+879) in drei Wellen, 0 Key-Kollisionen, de/en vollständig. Migriert: Einstellungen, Gesundheit, Garmin-Detail (bis auf Extension), Ernährung komplett, Training (Sessions, Editoren, Hubs), Cardio, Onboarding, Anmeldung, Statistik-Panels. Nicht migriert (dokumentiert): GarminMessartInfo-Extension in garmin_detail.dart (~100 Literale, kein BuildContext, Aufrufer in Fremddateien), kleine Restdateien/Dialoge (je ≤12 Umlaut-Literale, z. B. route_editor, plan_generator_dialog, muskelkarte, statistik_screen, start_screen-Rest), Core-Logik-Texte ohne UI-Kontext (TTS in training_engine, Parser-Vokabular, Übungsdaten).
- [x] 3. F9: common.dart 783 → 11 + common/dialoge.dart 209, layout.dart 169, anzeige.dart 412 (Re-Export, API unverändert). pull_sync.dart 1586 → 210 + pull_sync_ernaehrung.dart 454, pull_sync_training.dart 374, pull_sync_koerper.dart 567 (part/part-of, private Helfer bleiben bibliotheksintern). Nicht geschnitten: db.dart (Drift-Codegen-Risiko), backup_sync.dart (eine Sammelfunktion, Schnitt = größerer Umbau), settings.dart (eng verzahnt) — bewusste Entscheidung, dokumentiert.
- [x] 4. F10: cardioVerlaufProvider + sessionsVerlaufProvider mit 365-Tage-Fenster; PR-Historie auf eigenen ungefensterten Provider umgestellt (Bestleistungen bleiben vollständig). Statistik-Fenster max. 365 Tage, Verlaufs-Listen zeigen max. 20 Einträge — keine sichtbare Änderung.
- [x] 5. Analyzer-Infos 242 → 117: 90 dart-fix-Fixes (Interpolation 75, unnötige Klammern 10, const u. a.), ignore_for_file avoid_print im Barcode-Test, 1 BuildContext-Fix, dangling-doc-Fixes. Verbleibend: 116 deprecated_member_use (material.dart-Import; das vom SDK vorgeschlagene Paket material_ui ist keine Projekt-Abhängigkeit — Tausch experimentell geprüft: 7206 Fehler, zurückgerollt) + 1 aus den F9-Splits (neue Importzeile).

## Verifikation
- Lokal: flutter analyze 0 Fehler/0 Warnungen/117 Infos; flutter test 422/422 (nach jeder Welle erneut).
- CI: PR #20, Läufe siehe Paket 1.
- Server unverändert → kein NAS-Deploy nötig.
- Kein Release: Die Workflow-Fixes wirken erst beim nächsten Tag; für die fehlenden v2.3.0-Artefakte (APK/AAB) ist ein Patch-Release v2.3.1 nötig — Entscheidung bei Tim (siehe Abschlussbericht).
