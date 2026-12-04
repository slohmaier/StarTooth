# Builds the StarTooth installer end to end.
#
#   1. Publish a self-contained single-file StarTooth.exe (win-x64, no trimming).
#   2. Sign it with the Certum SimplySign cloud cert via ssign.exe.
#   3. Compile the Inno Setup installer around it.
#   4. Sign Setup.exe and the uninstaller too (signed BY ISCC during compile).
#
# Usage:
#   .\build_installer.ps1                 # full build, signed
#   .\build_installer.ps1 -SkipSign       # unsigned (quick local test)
#   .\build_installer.ps1 -SkipPublish    # reuse the payload from a previous run
#
# The version comes from <Version> in StarTooth.csproj; nothing is hard-coded here.
#
# Signing:
#   Signing is the DEFAULT here: a release built without arguments must never
#   come out unsigned by accident. Use -SkipSign for local tests.
#
#   The certificate is the Certum SimplySign cloud certificate; signing runs
#   through ssign.exe, which authenticates with CERTUM_EMAIL + a TOTP seed and
#   embeds the full chain plus an RFC3161 timestamp itself -- so no signtool
#   flags are involved anywhere.
#
#   Credentials never come from hard-coded paths or command lines: the signing
#   folder is looked up per run via -SignRoot, the STARTOOTH_SIGN_ROOT
#   environment variable, or a search under the current user's profile for a
#   "certum-codesigning" folder. The folder must NOT be checked into the repo
#   -- it holds the TOTP seed (otpauthuri.txt), a long-lived secret. The
#   account e-mail comes from -CertumEmail or CERTUM_EMAIL.
#
#   Setup.exe and the embedded uninstaller are signed BY ISCC while the
#   installer is being compiled, via the SignTool= directive the .iss enables
#   under /DSignSetup -- the only way the uninstaller gets signed at all
#   (Setup.exe embeds it, so signing afterwards cannot reach it).

[CmdletBinding()]
param(
    [switch]$SkipSign,
    [switch]$SkipPublish,
    [string]$SignRoot,
    [string]$CertumEmail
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

# --- 0. resolve signing up front ---------------------------------------------
# Checked BEFORE the publish so a misconfigured host fails in a second rather
# than after a two-minute self-contained publish. -SkipSign skips this
# entirely, so local test builds stay fast and need no signing setup.
$ssign = $null
$seedFile = $null
if (-not $SkipSign) {
    if (-not $SignRoot) { $SignRoot = $env:STARTOOTH_SIGN_ROOT }
    if (-not $SignRoot) {
        # Fall back to a search under the current user's profile, so no
        # personal path has to live in this file.
        $found = Get-ChildItem -Path $HOME -Recurse -Filter 'certum-codesigning' -Directory -ErrorAction SilentlyContinue |
            Select-Object -First 1
        if ($found) { $SignRoot = $found.FullName }
    }
    if (-not $SignRoot) {
        throw 'Signing is on but no Certum signing folder was found. Set -SignRoot or STARTOOTH_SIGN_ROOT, or pass -SkipSign for an unsigned local build.'
    }

    $ssign    = Join-Path $SignRoot 'ssign.exe'
    $seedFile = Join-Path $SignRoot 'otpauthuri.txt'
    if (-not (Test-Path -LiteralPath $ssign))    { throw "ssign.exe not found ($ssign)." }
    if (-not (Test-Path -LiteralPath $seedFile)) { throw "otpauthuri.txt not found ($seedFile)." }

    if (-not $CertumEmail) { $CertumEmail = $env:CERTUM_EMAIL }
    if (-not $CertumEmail) { throw 'No signing e-mail given. Set -CertumEmail or CERTUM_EMAIL.' }

    # ssign reads both itself. CERTUM_OTP is the TOTP seed (base32 or the full
    # otpauth:// URI), from which ssign derives the current 6-digit code on
    # every run -- so nothing time-sensitive is cached here.
    $env:CERTUM_EMAIL = $CertumEmail
    $env:CERTUM_OTP   = (Get-Content -LiteralPath $seedFile -Raw).Trim()
}

function Invoke-CertumSign {
    # Sign a single PE with the Certum SimplySign cloud cert via ssign.exe.
    param([Parameter(Mandatory)][string]$Path)

    if (-not $script:ssign) { throw 'Signing not configured (ssign.exe not resolved).' }
    if (-not (Test-Path -LiteralPath $script:ssign)) { throw "ssign.exe not found ($($script:ssign))." }

    & $script:ssign $Path   # sign a single file (no flags: ssign signs in place
                            # and adds chain + RFC3161 timestamp itself)
    if ($LASTEXITCODE -eq 0) { return }

    # Certum accepts roughly one login per 30-45 seconds. Two payloads plus the
    # installer can trip that, so wait once and retry before failing the build.
    Write-Host "  ssign failed (exit $LASTEXITCODE); retrying after the login window..." -ForegroundColor Yellow
    Start-Sleep -Seconds 45
    & $script:ssign $Path
    if ($LASTEXITCODE -ne 0) { throw "ssign failed on $Path (exit $LASTEXITCODE)." }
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

# --- 1. publish --------------------------------------------------------------
$payloadX64 = Join-Path $payloadDir 'x64'
$payloadArm64 = Join-Path $payloadDir 'arm64'

if (-not $SkipPublish) {
    Get-Process StarTooth -ErrorAction SilentlyContinue | Stop-Process -Force
    if (Test-Path $payloadDir) { Remove-Item $payloadDir -Recurse -Force }

    # Two payloads, one installer: PE has no fat binary, so Setup.exe picks the
    # matching one at install time (see IsArm64 in StarTooth.iss).
    foreach ($target in @(
        @{ Rid = 'win-x64';   Dir = $payloadX64 },
        @{ Rid = 'win-arm64'; Dir = $payloadArm64 }
    )) {
        Write-Host "Publishing $($target.Rid)..." -ForegroundColor Cyan
        dotnet publish $csproj -c Release -p:PublishSingleFile=true -r $target.Rid -o $target.Dir --nologo
        if ($LASTEXITCODE -ne 0) { throw "dotnet publish ($($target.Rid)) failed" }
    }
}

$payloads = @($payloadX64, $payloadArm64) | ForEach-Object { Join-Path $_ 'StarTooth.exe' }
foreach ($p in $payloads) { if (-not (Test-Path $p)) { throw "Payload missing: $p" } }

# --- 2. sign the exes ---------------------------------------------------------
if (-not $SkipSign) {
    foreach ($p in $payloads) {
        Write-Host "Signing $p..." -ForegroundColor Cyan
        Invoke-CertumSign -Path $p
    }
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
    # Use ISCC's `$q` token for ALL quote marks (ssign path included) --
    # PowerShell's native-cmd parser otherwise splits the /Ssigntool= arg in
    # half wherever a `"` is embedded, and ISCC then reads the remainder as a
    # second script filename. The command is a bare path + `$f` because ssign
    # takes no signtool-style flags: it authenticates via CERTUM_EMAIL +
    # CERTUM_OTP, signs in place and timestamps itself.
    $signCmd = "`$q$ssign`$q `$f"
    # /DSignSetup activates SignTool= in StarTooth.iss. Without that define the
    # .iss omits the directive and ISCC signs NOTHING no matter what sign tools
    # are declared -- /Ssigntool= only DEFINES a tool, an unreferenced
    # definition is inert. That is what once shipped a signed StarTooth.exe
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