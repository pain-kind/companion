#Requires -Version 5.1
<#
.SYNOPSIS
  Install the Flutter toolchain on Windows (Git + Flutter SDK).

.DESCRIPTION
  Does exactly three things:
  1. Installs Git (the flutter command shells out to git for version checks).
  2. Downloads the Flutter stable SDK and extracts it to C:\flutter.
  3. Adds C:\flutter\bin to the user PATH.

  No Android SDK, no Visual Studio. This machine only builds/analyses Dart.

  NOTE: keep this file ASCII-only. Windows PowerShell 5.1 reads .ps1 files
  without a BOM as ANSI, which corrupts non-ASCII characters and breaks parsing.
#>
param(
    [string]$InstallRoot = 'C:\flutter',
    # Mainland China: storage.googleapis.com is throttled to ~20KB/s.
    # The Tencent mirror serves the same artifacts at full speed.
    [string]$StorageBase = 'https://mirrors.cloud.tencent.com/flutter',
    [string]$PubUrl = 'https://mirrors.cloud.tencent.com/dart-pub'
)

$ErrorActionPreference = 'Stop'

function Log([string]$Message) {
    Write-Host "[$(Get-Date -Format 'HH:mm:ss')] $Message" -ForegroundColor Cyan
}

function Refresh-Path {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = "$machine;$user;$env:Path"
}

# ---------- 1. Git ----------
Refresh-Path
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Log 'Installing Git ...'
    winget install --id Git.Git -e --source winget `
        --accept-source-agreements --accept-package-agreements --silent
    Refresh-Path
    $gitCmd = 'C:\Program Files\Git\cmd'
    if (Test-Path $gitCmd) { $env:Path = "$gitCmd;$env:Path" }
} else {
    Log "Git already present: $((Get-Command git).Source)"
}

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw 'Git is still missing. Install Git for Windows manually, then rerun this script.'
}
Log "Git version: $(& git --version)"

# ---------- 2. Flutter SDK ----------
$flutterBat = Join-Path $InstallRoot 'bin\flutter.bat'
if (Test-Path $flutterBat) {
    Log "Flutter already present at $InstallRoot"
} else {
    Log "Resolving the latest stable Flutter release from $StorageBase ..."
    $indexUrl = "$StorageBase/flutter_infra_release/releases/releases_windows.json"
    $index = Invoke-RestMethod -Uri $indexUrl -TimeoutSec 60
    $stableHash = $index.current_release.stable
    $release = $index.releases | Where-Object { $_.hash -eq $stableHash } | Select-Object -First 1
    if (-not $release) { throw 'Could not resolve the stable release entry.' }

    $url = "$StorageBase/flutter_infra_release/releases/$($release.archive)"
    $zip = Join-Path $env:TEMP 'flutter_stable.zip'
    if (Test-Path $zip) { Remove-Item -LiteralPath $zip -Force }
    Log "Downloading $($release.version) ..."
    curl.exe -L --fail --retry 2 -o $zip $url
    if (-not (Test-Path $zip)) { throw "Download failed: $url" }

    $sizeMb = [math]::Round((Get-Item $zip).Length / 1MB)
    Log "Downloaded ${sizeMb}MB. Extracting to $InstallRoot ..."

    $parent = Split-Path -Parent $InstallRoot
    if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Path $parent | Out-Null }
    # The archive contains a top-level "flutter" folder, so extract into the parent.
    if (Get-Command tar.exe -ErrorAction SilentlyContinue) {
        & tar.exe -xf $zip -C $parent
    } else {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [System.IO.Compression.ZipFile]::ExtractToDirectory($zip, $parent)
    }
    Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
}

if (-not (Test-Path $flutterBat)) {
    throw "flutter.bat not found under $InstallRoot - extraction may have failed."
}

# ---------- 3. PATH + mirrors ----------
$flutterBin = Join-Path $InstallRoot 'bin'
$env:Path = "$flutterBin;$env:Path"
$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if ($userPath -notlike "*$flutterBin*") {
    [Environment]::SetEnvironmentVariable('Path', "$userPath;$flutterBin", 'User')
    Log "Added $flutterBin to the user PATH (new terminals pick it up)"
}

# Without these, the first flutter run and every "pub get" crawl in mainland China.
$env:FLUTTER_STORAGE_BASE_URL = $StorageBase
$env:PUB_HOSTED_URL = $PubUrl
foreach ($pair in @(
        @{ Name = 'FLUTTER_STORAGE_BASE_URL'; Value = $StorageBase },
        @{ Name = 'PUB_HOSTED_URL'; Value = $PubUrl })) {
    [Environment]::SetEnvironmentVariable($pair.Name, $pair.Value, 'User')
}
Log "Mirror env set: FLUTTER_STORAGE_BASE_URL=$StorageBase  PUB_HOSTED_URL=$PubUrl"

Log 'First flutter run (downloads the Dart SDK, takes a few minutes) ...'
& flutter --version
& flutter config --no-analytics | Out-Null

Log "Done. flutter => $((Get-Command flutter).Source)"
