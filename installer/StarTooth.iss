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
; The same value with a single brace on each side: inside [Code] the doubled brace
; of a directive is not unescaped, so the uninstall key has to be spelled literally.
#define MyAppIdRaw      "{9C3D7E21-4B8A-4E2F-A1D6-2F7B9E5C4A30}"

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

DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=no
DisableDirPage=no
DisableReadyPage=no
DisableWelcomePage=no
DisableFinishedPage=no
AllowNoIcons=yes

; Per-machine install, one UAC prompt. Deliberate: the first releases and the
; package-manager manifest install for all users, so a per-user install would sit
; next to the old copy instead of upgrading it. A stray per-user install from
; version 1.1.0 is detected and removed before installing, see [Code].
PrivilegesRequired=admin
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

[CustomMessages]
en.RemoveUserCopy=A second copy of StarTooth is installed for the current user only (from version 1.1.0). Remove it now so only one installation remains?
de.RemoveUserCopy=StarTooth ist zusätzlich nur für den aktuellen Benutzer installiert (aus Version 1.1.0). Soll diese Kopie jetzt entfernt werden, damit nur eine Installation übrig bleibt?
en.RemoveUserCopyCancelled=The other copy was left in place, so this installation was cancelled. Uninstall it from Settings > Apps and run this installer again.
de.RemoveUserCopyCancelled=Die andere Kopie bleibt bestehen, daher wurde diese Installation abgebrochen. Bitte die Kopie unter Einstellungen > Apps deinstallieren und das Setup erneut starten.
en.RemoveUserCopyFailed=The other copy could not be removed. Uninstall it from Settings > Apps and run this installer again.
de.RemoveUserCopyFailed=Die andere Kopie konnte nicht entfernt werden. Bitte die Kopie unter Einstellungen > Apps deinstallieren und das Setup erneut starten.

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
Name: "{commondesktop}\{#MyAppName}";               Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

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

// Close a running StarTooth before the files are replaced. It is a tray app with no main
// window, so asking politely rarely helps; detect it, try once, then force it and wait until
// the process is really gone instead of sleeping a fixed time.
function IsAppRunning: Boolean;
var
  rc: Integer;
  reportPath: String;
  lines: TArrayOfString;
  i: Integer;
begin
  reportPath := ExpandConstant('{tmp}\startooth-processes.txt');

  // Exec does not redirect output, so cmd.exe has to do it.
  Exec(ExpandConstant('{cmd}'),
       '/C tasklist /FI "IMAGENAME eq {#MyAppExeName}" /NH /FO CSV > "' + reportPath + '"',
       '', SW_HIDE, ewWaitUntilTerminated, rc);

  Result := False;
  if LoadStringsFromFile(reportPath, lines) then
    for i := 0 to GetArrayLength(lines) - 1 do
      if Pos('{#MyAppExeName}', lines[i]) > 0 then
      begin
        Result := True;
        Break;
      end;

  DeleteFile(reportPath);
  Log(Format('StarTooth: running=%d', [Ord(Result)]));
end;

procedure WaitUntilStopped;
var
  i: Integer;
begin
  for i := 1 to 40 do
  begin
    if not IsAppRunning then
      Exit;
    Sleep(250);
  end;
end;

procedure CloseRunningInstance;
var
  rc: Integer;
begin
  if not IsAppRunning then
    Exit;

  Exec(ExpandConstant('{sys}\taskkill.exe'), '/IM {#MyAppExeName}', '',
       SW_HIDE, ewWaitUntilTerminated, rc);
  Log(Format('StarTooth: taskkill rc=%d', [rc]));
  WaitUntilStopped;
  if not IsAppRunning then
    Exit;

  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM {#MyAppExeName}', '',
       SW_HIDE, ewWaitUntilTerminated, rc);
  Log(Format('StarTooth: taskkill /F rc=%d', [rc]));
  WaitUntilStopped;
end;

// Version 1.1.0 installed per user. That copy sits in its own directory and would survive
// this per-machine install, leaving two Start Menu entries and two uninstall entries for the
// same product. Offer to remove it first; never silently leave it behind.
function RemoveLegacyUserInstall: String;
var
  key: String;
  command: String;
  rc: Integer;
begin
  Result := '';
  key := 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{#MyAppIdRaw}_is1';
  if not RegKeyExists(HKEY_CURRENT_USER, key) then
  begin
    Log('StarTooth: no per-user installation found');
    Exit;
  end;

  Log('StarTooth: per-user installation found');

  // A silent install (package manager, unattended) cannot answer, so it removes the copy
  // without asking. An interactive install asks first.
  if not WizardSilent then
  begin
    if MsgBox(ExpandConstant('{cm:RemoveUserCopy}'), mbConfirmation, MB_YESNO) <> IDYES then
    begin
      Result := ExpandConstant('{cm:RemoveUserCopyCancelled}');
      Exit;
    end;
  end;

  Log('StarTooth: removing the per-user copy');

  if RegQueryStringValue(HKEY_CURRENT_USER, key, 'UninstallString', command) then
  begin
    Log('StarTooth: running ' + command);
    Exec(RemoveQuotes(command), '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART', '',
         SW_SHOW, ewWaitUntilTerminated, rc);
    Log(Format('StarTooth: uninstaller rc=%d', [rc]));
  end
  else
    Log('StarTooth: no UninstallString');

  if RegKeyExists(HKEY_CURRENT_USER, key) then
    Result := ExpandConstant('{cm:RemoveUserCopyFailed}');
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Log('StarTooth: preparing to install');
  Result := RemoveLegacyUserInstall();
  if Result <> '' then
  begin
    Log('StarTooth: aborting, legacy copy left in place');
    Exit;
  end;

  CloseRunningInstance;
end;

// On uninstall, drop the autostart entry so Windows does not try to launch a deleted binary
// at the next sign-in. The entry is per user even for a machine-wide install, because the app
// owns it and only ever writes HKCU.
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then
    RegDeleteValue(HKEY_CURRENT_USER,
      'Software\Microsoft\Windows\CurrentVersion\Run', '{#MyAppName}');
end;
