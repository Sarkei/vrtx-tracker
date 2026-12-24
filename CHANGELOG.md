# Changelog

Alle nennenswerten Änderungen an diesem Projekt werden hier dokumentiert.
Format nach Keep a Changelog, Versionierung nach SemVer.

## [1.0.1] - 2026-12-24

### Behoben
- Falsches App-Icon auf Android: die von flutter_launcher_icons 0.13.1 erzeugten
  Launcher-Bitmaps (hdpi bis xxxhdpi sowie adaptiver Vordergrund) waren defekte
  Graustufen-Platzhalter. Alle Icon-Ressourcen liegen jetzt fertig im Overlay,
  die Icon-Generierung in der CI entfaellt; Monochrome-Icons sind ergaenzt.
- Barcode-Scanner auf Geraeten mit 16-KB-Seitengroesse (z. B. Pixel 10):
  MLKit wird auf barcode-scanning/vision-common 17.3.0 und CameraX auf 1.4.2
  erzwungen; die bisher gebuendelten Bibliotheken (barhopper_v3 aus MLKit
  17.2.0, image_processing_util_jni aus CameraX 1.3.3) hatten nur 4-KB-
  Ausrichtung. Die CI prueft die Ausrichtung aller arm64-Bibliotheken der
  APK statisch.
- Startabsturz beim Oeffnen der App: Der standardmaessig aktivierte
  WorkManager-Initializer (androidx.startup) scheiterte beim Anlegen seiner
  Room-Datenbank, weil R8 die reflexiv gesuchte Klasse WorkDatabase_Impl
  umbenennt. Der Initializer wird per Manifest-Merge entfernt; die App nutzt
  WorkManager nicht.

### Hinzugefuegt
- Android-Smoketest in der CI: prueft die 16-KB-Ausrichtung aller nativen
  arm64-Bibliotheken der APK und startet die App auf einem Emulator
  (Start, 30 Sekunden am Leben, kein FATAL EXCEPTION).

## [1.0.0] - 2026-12-23

### Hinzugefügt
- Erste vollständige Version: Flutter-App für Android und Windows mit
  Startbildschirm, Trainingsplänen und Satz-Player, GPS-Cardio mit
  Live-Karte, Ernährungstagebuch mit Barcode, Foto-Analyse und Suche,
  Gesundheitsbereich mit allen Garmin-Kennzahlen.
- Backend mit Postgres: Auth (bcrypt, HS256-JWT), Garmin-Login mit 2FA und
  verschlüsselten Tokens, 15-Minuten-Hintergrundtakt, OpenFoodFacts-Proxy,
  Vision-Analyse für Gerichtfotos, Sync-API.
- Drei Android-Home-Screen-Widgets (Tagesform, Training, Kalorien) mit
  AA-geprüfter Farbpalette für hell und dunkel.
- Benachrichtigungen auf Android (geplante Erinnerungen, Boot-Empfang) und
  Windows (local_notifier).
- Docker-Deployment (API und Postgres), CI mit Analyse, Tests und
  TypeScript-Prüfung, Release-Workflows für APK und Windows-Pakete.

### Behoben (nach den fehlgeschlagenen Erstläufen der Release-Workflows)
- Android: Core Library Desugaring im je Lauf frisch erzeugten Gradle-Gerüst
  aktiviert; flutter_local_notifications verlangt es, Groovy- und Kotlin-DSL
  werden beide abgedeckt.
- Windows: Inno-Setup-Syntax des Start-Eintrags korrigiert (Doppelpunkt
  statt Gleichheitszeichen bei Description) und die Setup-EXE aus dem
  tatsächlichen Ausgabepfad packaging/windows/dist hochgeladen.
- Listungssymbol für den Downloads-Hub ergänzt (public/icon-192.png).
