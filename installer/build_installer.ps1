# Builds the StarTooth installer end to end.
#
#   1. Publish a self-contained single-file StarTooth.exe (win-x64, no trimming).
#   2. Sign it with the Certum SimplySign cloud cert via ssign.exe.
#   3. Compile the Inno Setup installer around it.
#   4. Sign the installer too.
#
# Usage:
#   .\build_installer.ps1                 # full build, signed
#   .\build_installer.ps1 -SkipSign        # unsigned (quick local test)
#   .\build_installer.ps1 -SkipPublish    # reuse the payload from a previous run
#
# Signing uses ssign.exe + a TOTP seed from the local Certum code-signing folder.
# Avoid hard-coding any personal path here: the folder is looked up per run via
# -SignRoot, the STARTOOTH_SIGN_ROOT environment variable, or a search under the
# current user's profile for a "certum-codesigning" folder. The folder must NOT
# be checked into the repo - it holds the TOTP seed (a secret).
#
# The version comes from <Version> in StarTooth.csproj; nothing is hard-coded here.

[CmdletBinding()]
param(
    [switch]$SkipSign,
    [switch]$SkipPublish,
    [string]$SignRoot,
    [string]$CertumEmail
)

$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$repo = Split-Path $here -Parent
$csproj = Join-Path $repo 'StarTooth.csproj'
$payloadDir = Join-Path $here 'payload'

if (-not $SignRoot) { $SignRoot = $env:STARTOOTH_SIGN_ROOT }
if (-not $SignRoot) {
    # Fall back to a search under the current user's profile, so no personal
    # path has to live in this file.
    $found = Get-ChildItem -Path $HOME -Recurse -Filter 'certum-codesigning' -Directory -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($found) { $SignRoot = $found.FullName }
}
if (-not $CertumEmail) { $CertumEmail = $env:CERTUM_EMAIL }

$ssign    = Join-Path $SignRoot 'ssign.exe'
$seedFile = Join-Path $SignRoot 'otpauthuri.txt'

function Invoke-CertumSign {
    # Sign a single PE with the Certum SimplySign cloud cert via ssign.exe.
    param([Parameter(Mandatory)][string]$Path)

    if (-not $script:SignRoot) { throw "Signing folder not found. Set -SignRoot or STARTOOTH_SIGN_ROOT." }
    if (-not (Test-Path -LiteralPath $script:ssign)) { throw "ssign.exe not found ($($script:ssign))." }
    if (-not (Test-Path -LiteralPath $script:seedFile)) { throw "otpauthuri.txt not found ($($script:seedFile))." }

    $seed = (Get-Content -LiteralPath $script:seedFile -Raw).Trim()
    if (-not $seed) { throw "otpauthuri.txt is empty." }
    if (-not $script:CertumEmail) { throw "No signing email given. Set -CertumEmail or CERTUM_EMAIL." }

    $env:CERTUM_EMAIL = $script:CertumEmail
    $env:CERTUM_OTP   = $seed
    & $script:ssign $Path   # sign a single file
    if ($LASTEXITCODE -ne 0) { throw "ssign failed (exit $LASTEXITCODE)." }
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
    Invoke-CertumSign -Path $payloadExe
}

# --- 3. compile the installer ------------------------------------------------
$iscc = Find-ISCC
Write-Host "Compiling installer with $iscc" -ForegroundColor Cyan
& $iscc "/DMyAppVersion=$version" "/DMyAppNumericVersion=$numeric" (Join-Path $here 'StarTooth.iss')
if ($LASTEXITCODE -ne 0) { throw "ISCC failed" }

$installer = Join-Path $here "output\StarTooth-Setup-$version.exe"
if (-not (Test-Path $installer)) { throw "Installer not produced: $installer" }

# --- 4. sign the installer ---------------------------------------------------
if (-not $SkipSign) {
    Write-Host "Signing the installer..." -ForegroundColor Cyan
    Invoke-CertumSign -Path $installer
}

Write-Host ""
Write-Host "Done: $installer" -ForegroundColor Green
Get-Item $installer | ForEach-Object { "  {0:N1} MB" -f ($_.Length / 1MB) }
