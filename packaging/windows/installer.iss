; Inno-Setup-Skript für den VRTX Tracker. Die Version wird über
; /DAppVersion=x.y.z von der Kommandozeile übergeben.
; Build-Quelle ist die Release-Ausgabe von flutter build windows.

#ifndef AppVersion
#define AppVersion "1.0.0"
#endif

; Basis fuer die Build-Ausgabe: Inno loest relative Pfade vom Skript-Ordner
; aus, das ist packaging/windows; der Workspace-Root liegt zwei Stufen hoeher.
#ifndef BaseDir
#define BaseDir "..\.."
#endif

[Setup]
AppId={{7A3C91E4-5B2D-4C8A-9F16-3E84A1B2C3D4}}
AppName=VRTX Tracker
AppVersion={#AppVersion}
AppPublisher=Tim Nagraszus
DefaultDirName={autopf}\VRTX Tracker
DefaultGroupName=VRTX Tracker
UninstallDisplayIcon={app}\vrtx_tracker.exe
SetupIconFile={#BaseDir}\platform-overlays\windows\runner\resources\app_icon.ico
OutputDir=dist
OutputBaseFilename=VRTX-Tracker-Setup-{#AppVersion}
Compression=lzma2
SolidCompression=yes
ArchitecturesAllowed=x64
PrivilegesRequired=lowest

[Files]
Source: "{#BaseDir}\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs

[Icons]
Name: "{group}\VRTX Tracker"; Filename: "{app}\vrtx_tracker.exe"
Name: "{autodesktop}\VRTX Tracker"; Filename: "{app}\vrtx_tracker.exe"

[Run]
Filename: "{app}\vrtx_tracker.exe"; Description: "VRTX Tracker starten"; Flags: nowait postinstall skipifsilent
