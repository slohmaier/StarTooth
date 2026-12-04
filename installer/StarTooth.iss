; StarTooth Inno Setup Script
;
; Standard wizard: Welcome / License / Directory / StartMenu / Tasks / Ready / Finish.
;
; Adapted from an earlier installer of this app family, minus everything that one
; carries for its uiAccess / assistive-technology nature: no AT registration, no
; uiAccess launch dance, no Program-Files-mandated location. StarTooth is an ordinary
; tray tool.
;
; Autostart is deliberately NOT offered here. The application owns its autostart entry
; (HKCU\...\Run) as the single source of truth, set from its own Settings dialog. A second
; writer in the installer would run under the elevated hive and could disagree with the app.
;
; Version is passed in via ISCC.exe /DMyAppVersion=X.Y.Z (build_installer.ps1 reads it from
; the .csproj). VersionInfoVersion needs a plain numeric quad, passed separately.

#ifndef MyAppVersion
  #define MyAppVersion "0.0.0"
#endif
#ifndef MyAppNumericVersion
  #define MyAppNumericVersion "0.0.0.0"
#endif

#define MyAppName       "StarTooth"
#define MyAppPublisher  "Stefan Lohmaier"
#define MyAppURL        "https://github.com/slohmaier/StarTooth"
#define MyAppExeName    "StarTooth.exe"
#define MyAppId         "{{9C3D7E21-4B8A-4E2F-A1D6-2F7B9E5C4A30}"

[Setup]
AppId={#MyAppId}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
VersionInfoVersion={#MyAppNumericVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}
AppUpdatesURL={#MyAppURL}/releases
AppCopyright=Copyright (C) 2026 Stefan Lohmaier

DefaultDirName={localappdata}\Programs\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=no
DisableDirPage=no
DisableReadyPage=no
DisableWelcomePage=no
DisableFinishedPage=no
AllowNoIcons=yes

; Per-user install: no UAC prompt for a tray tool, and the Start Menu entry,
; desktop shortcut and autostart entry all belong to the installing user.
; ArchitecturesAllowed covers both payloads the build ships (x64 and ARM64).
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible or arm64
ArchitecturesInstallIn64BitMode=x64compatible or arm64

; A running instance is closed by the installer in [Code] PrepareToInstall, so the user
; never sees a "please close the application" prompt.
CloseApplications=no
RestartApplications=no

Compression=lzma2/ultra64
SolidCompression=yes
OutputDir=output
OutputBaseFilename={#MyAppName}-Setup-{#MyAppVersion}
SetupIconFile=..\Resources\{#MyAppName}.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
UninstallDisplayName={#MyAppName} {#MyAppVersion}
WizardStyle=modern

; Code signing for Setup.exe + the uninstaller. Activated by ISCC's /DSignSetup,
; which build_installer.ps1 passes together with the matching /Ssigntool=<command>
; definition.
;
; Without this directive ISCC signs NOTHING no matter what sign tools are declared
; on the command line: /Ssigntool= only DEFINES a tool named "signtool", and a
; definition with no SignTool= reference is inert. That is how a signed
; StarTooth.exe once ended up inside a completely unsigned Setup.exe.
#ifdef SignSetup
SignTool=signtool
; Certum allows roughly one login per 30-45 s. The uninstaller signing is a
; second login right after Setup.exe, so retry instead of failing the compile.
SignToolRetryCount=10
SignToolRetryDelay=45000
SignedUninstaller=yes
#endif

LicenseFile=..\LICENSE

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "de"; MessagesFile: "compiler:Languages\German.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
; Two self-contained single-file builds produced by build_installer.ps1 (each already signed).
; PE cannot carry both architectures in one file, so Setup picks the matching payload.
Source: "payload\x64\{#MyAppExeName}";   DestDir: "{app}"; Flags: ignoreversion; Check: not IsArm64
Source: "payload\arm64\{#MyAppExeName}"; DestDir: "{app}"; Flags: ignoreversion; Check: IsArm64
Source: "..\LICENSE";              DestDir: "{app}"; DestName: "LICENSE.txt";   Flags: ignoreversion
Source: "..\README.md";            DestDir: "{app}"; DestName: "README.txt";    Flags: ignoreversion
Source: "..\CHANGELOG.md";         DestDir: "{app}"; DestName: "CHANGELOG.txt"; Flags: ignoreversion

[Icons]
Name: "{group}\{#MyAppName}";                       Filename: "{app}\{#MyAppExeName}"
Name: "{group}\{cm:UninstallProgram,{#MyAppName}}"; Filename: "{uninstallexe}"
Name: "{userdesktop}\{#MyAppName}";                 Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
; runasoriginaluser drops the installer's elevated token back to the logged-in user before
; launching, so the tray app does not run elevated.
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#MyAppName}}"; \
    Flags: nowait postinstall skipifsilent runasoriginaluser

[UninstallRun]
Filename: "{cmd}"; Parameters: "/C taskkill /F /IM {#MyAppExeName} 2>nul"; \
    Flags: runhidden; RunOnceId: "KillStarTooth"

[Code]
// Picks the payload in [Files]. Inno 6.3+ reports the machine architecture, not the
// architecture of the 32-bit Setup.exe that is asking.
function IsArm64: Boolean;
begin
  Result := ProcessorArchitecture = paArm64;
end;

// Close any running StarTooth so its files aren't locked during install. It is a plain tray
// app with no IPC channel, so a force-kill is the only lever; nothing is lost but the tray icon.
procedure CloseRunningInstance;
var
  killRc: Integer;
begin
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM {#MyAppExeName}', '',
       SW_HIDE, ewWaitUntilTerminated, killRc);
  Sleep(400);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  CloseRunningInstance;
  Result := '';
end;

// On uninstall, drop the app-managed autostart entry if it points here, so Windows does not
// try to launch a deleted binary at the next sign-in. The install is per-user, so HKCU is the
// installing user's own hive.
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then
    RegDeleteValue(HKEY_CURRENT_USER,
      'Software\Microsoft\Windows\CurrentVersion\Run', '{#MyAppName}');
end;
