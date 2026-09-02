# Builds the StarTooth installer end to end.
#
#   1. Publish a self-contained single-file StarTooth.exe (win-x64, no trimming).
#   2. Sign it with the slohmaier dev cert.
#   3. Compile the Inno Setup installer around it.
#   4. Sign Setup.exe and the uninstaller too.
#
# Usage:
#   .\build_installer.ps1                 # full build, signed
#   .\build_installer.ps1 -SkipSign       # unsigned (quick local test)
#   .\build_installer.ps1 -SkipPublish    # reuse the payload from a previous run
#
# The version comes from <Version> in StarTooth.csproj; nothing is hard-coded here.
#
# Signing:
#   Signing is the DEFAULT here.
#   Kept that way on purpose: a release built without arguments
#   must never come out unsigned by accident. Use -SkipSign for local tests.
#
#   Credentials come from the environment, never from a hard-coded path -- this
#   used to point at a path that exists on exactly one machine, which
#   exists on exactly one machine and made -SkipSign the only working mode
#   everywhere else. Two sources, in order of preference:
#
#   1. STARTOOTH_SIGN_SHA1 -- SHA1 thumbprint of a certificate already in the
#      store (`signtool sign /sha1 <thumbprint>`). PREFERRED: no secret ever
#      reaches a command line, so nothing else on the build host can read it out
#      of the process list, a transcript, or ISCC's own logging.
#
#   2. STARTOOTH_SIGN_PFX + STARTOOTH_SIGN_PASSWORD -- legacy PFX file. The
#      password is passed as `/p <password>` AND embedded in the /Ssigntool=
#      argument handed to ISCC, so it IS exposed on this machine for the
#      duration of the build. Warns loudly; import the PFX into the store
#      (certutil -user -importPFX) and switch to STARTOOTH_SIGN_SHA1.
#
#   Mirrors the installer script of an earlier app in this family so the
#   release procedures stay identical.


[CmdletBinding()]
param(
    [switch]$SkipSign,
    [switch]$SkipPublish
)

$ErrorActionPreference = 'Stop'

# Use Win32 CommandLineToArgvW quoting when invoking native exes. PS 7.3+ in
# "Windows" mode mangles args that contain spaces + embedded double-quotes
# (which the ISCC sign-tool template does), splitting /Ssigntool=... mid-string
# before it ever reaches ISCC. "Standard" preserves the array element verbatim.
$PSNativeCommandArgumentPassing = 'Standard'

$here = $PSScriptRoot
$repo = Split-Path $here -Parent
$csproj = Join-Path $repo 'StarTooth.csproj'
$payloadDir = Join-Path $here 'payload'

function Find-Signtool {
    $onPath = Get-Command signtool.exe -ErrorAction SilentlyContinue
    if ($onPath) { return $onPath.Source }

    # Windows SDK installs it per-architecture under a versioned bin\ directory.
    foreach ($base in @("${env:ProgramFiles(x86)}\Windows Kits\10\bin",
                        "$env:ProgramFiles\Windows Kits\10\bin")) {
        if (-not (Test-Path -LiteralPath $base)) { continue }
        $hit = Get-ChildItem -LiteralPath $base -Filter 'signtool.exe' -Recurse -ErrorAction SilentlyContinue |
               Sort-Object FullName -Descending | Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    throw 'signtool.exe not found. Install the Windows 10/11 SDK or add signtool to PATH.'
}

function Find-ISCC {
    $candidates = @(
        "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe",
        "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
        "$env:ProgramFiles\Inno Setup 6\ISCC.exe"
    )
    foreach ($c in $candidates) { if (Test-Path $c) { return $c } }
    throw "ISCC.exe not found. Install Inno Setup 6."
}

# --- version from the csproj -------------------------------------------------
[xml]$xml = Get-Content $csproj
$version = ($xml.Project.PropertyGroup.Version | Where-Object { $_ } | Select-Object -First 1).Trim()
if (-not $version) { throw "No <Version> in $csproj" }

# Numeric quad for VersionInfoVersion: drop any -rc / -beta suffix, pad to x.y.z.0.
$numeric = ($version -split '-')[0]
while (($numeric -split '\.').Count -lt 4) { $numeric += '.0' }

Write-Host "StarTooth installer" -ForegroundColor Cyan
Write-Host "  display version: $version"
Write-Host "  numeric version: $numeric"

# --- 0. resolve signing credentials up front -------------------------------
# Checked BEFORE the publish so a misconfigured host fails in a second rather
# than after a two-minute self-contained publish.
$useThumbprint = [bool]$env:STARTOOTH_SIGN_SHA1
$signtool = $null
if (-not $SkipSign) {
    if (-not $useThumbprint -and
        (-not $env:STARTOOTH_SIGN_PFX -or -not $env:STARTOOTH_SIGN_PASSWORD)) {
        throw 'Signing is on but neither STARTOOTH_SIGN_SHA1 nor STARTOOTH_SIGN_PFX + STARTOOTH_SIGN_PASSWORD is set. Set one, or pass -SkipSign for an unsigned local build.'
    }
    $signtool = Find-Signtool
    if ($useThumbprint) {
        $credArgs = @('/sha1', $env:STARTOOTH_SIGN_SHA1)
    } else {
        Write-Warning 'Signing via PFX: the password is passed on the signtool command line and embedded in the ISCC argument, so it is readable by other processes on this host for the duration of the build. Prefer STARTOOTH_SIGN_SHA1 (certificate store).'
        $credArgs = @('/f', $env:STARTOOTH_SIGN_PFX, '/p', $env:STARTOOTH_SIGN_PASSWORD)
    }
}

# --- 1. publish --------------------------------------------------------------
if (-not $SkipPublish) {
    Get-Process StarTooth -ErrorAction SilentlyContinue | Stop-Process -Force
    if (Test-Path $payloadDir) { Remove-Item $payloadDir -Recurse -Force }

    Write-Host "Publishing self-contained single-file exe..." -ForegroundColor Cyan
    dotnet publish $csproj -c Release -p:PublishSingleFile=true -o $payloadDir --nologo
    if ($LASTEXITCODE -ne 0) { throw "dotnet publish failed" }
}

$payloadExe = Join-Path $payloadDir 'StarTooth.exe'
if (-not (Test-Path $payloadExe)) { throw "Payload missing: $payloadExe" }

# --- 2. sign the exe ---------------------------------------------------------
if (-not $SkipSign) {
    Write-Host "Signing StarTooth.exe..." -ForegroundColor Cyan
    & $signtool sign @credArgs `
        /tr http://timestamp.digicert.com /td sha256 /fd sha256 $payloadExe
    if ($LASTEXITCODE -ne 0) { throw "signtool failed on $payloadExe (exit $LASTEXITCODE)." }
}

# --- 3. compile the installer ------------------------------------------------
# Setup.exe and the uninstaller are signed BY ISCC, via the SignTool= directive
# the .iss enables under /DSignSetup. Signing them here afterwards is not an
# option: Setup.exe embeds the uninstaller, so the uninstaller has to be signed
# while the installer is being built.
$iscc = Find-ISCC
Write-Host "Compiling installer with $iscc" -ForegroundColor Cyan

$isccArgs = @("/DMyAppVersion=$version", "/DMyAppNumericVersion=$numeric", (Join-Path $here 'StarTooth.iss'))
if (-not $SkipSign) {
    # Use ISCC's `$q` token for ALL quote marks (signtool path included) --
    # PowerShell's native-cmd parser otherwise splits the /Ssigntool= arg in
    # half wherever a `"` is embedded, and ISCC then reads the remainder as a
    # second script filename.
    if ($useThumbprint) {
        $signCred = "/sha1 `$q$($env:STARTOOTH_SIGN_SHA1)`$q"
    } else {
        $signCred = "/f `$q$($env:STARTOOTH_SIGN_PFX)`$q /p `$q$($env:STARTOOTH_SIGN_PASSWORD)`$q"
    }
    $signCmd = "`$q$signtool`$q sign $signCred /tr http://timestamp.digicert.com /td sha256 /fd sha256 `$f"
    # /DSignSetup activates SignTool= in StarTooth.iss. Without that define the
    # .iss omits the directive and ISCC signs NOTHING no matter what sign tools
    # are declared -- /Ssigntool= only DEFINES a tool, an unreferenced
    # definition is inert. That is the bug that shipped a signed StarTooth.exe
    # inside a completely unsigned Setup.exe.
    $isccArgs = @("/Ssigntool=$signCmd", "/DSignSetup") + $isccArgs
}

& $iscc @isccArgs
if ($LASTEXITCODE -ne 0) { throw "ISCC failed" }

$installer = Join-Path $here "output\StarTooth-Setup-$version.exe"
if (-not (Test-Path $installer)) { throw "Installer not produced: $installer" }

Write-Host ""
Write-Host "Done: $installer" -ForegroundColor Green
Get-Item $installer | ForEach-Object { "  {0:N1} MB" -f ($_.Length / 1MB) }
