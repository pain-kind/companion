#Requires -Version 5.1
<#
.SYNOPSIS
  Generate the ios/ and android/ platform folders for this Flutter project.

.DESCRIPTION
  This repo only tracks the pure Dart side (lib/, test/, pubspec.yaml).
  Platform folders are produced by "flutter create" so we never hand-write
  Xcode project files. This script scaffolds into a temp directory, copies
  the platform folders back, and patches iOS usage descriptions.

  NOTE: keep this file ASCII-only. Windows PowerShell 5.1 reads .ps1 files
  without a BOM as ANSI and mangles non-ASCII characters.

.EXAMPLE
  pwsh -File scripts\bootstrap.ps1
  pwsh -File scripts\bootstrap.ps1 -Org com.yourname -ProjectName companion
#>
param(
    [string]$Org = 'com.private',
    [string]$ProjectName = 'companion'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

Write-Host '==> Checking Flutter' -ForegroundColor Cyan
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    Write-Host 'flutter was not found on PATH.' -ForegroundColor Red
    Write-Host 'Run scripts\install-toolchain.ps1 first, or add flutter\bin to PATH.'
    exit 1
}
& flutter --version

Write-Host '==> Scaffolding a standard project in a temp folder' -ForegroundColor Cyan
$scaffold = Join-Path $env:TEMP "companion_scaffold_$(Get-Random)"
if (Test-Path $scaffold) { Remove-Item -Recurse -Force $scaffold }
& flutter create --platforms=ios,android --org $Org --project-name $ProjectName $scaffold

Write-Host "==> Copying platform folders into $root" -ForegroundColor Cyan
foreach ($dir in @('ios', 'android')) {
    $target = Join-Path $root $dir
    if (Test-Path $target) {
        Write-Host "    $dir already exists, skipping (delete it to regenerate)" -ForegroundColor Yellow
        continue
    }
    Copy-Item -Recurse -Force (Join-Path $scaffold $dir) $target
    Write-Host "    + $dir"
}
Copy-Item -Force (Join-Path $scaffold '.metadata') (Join-Path $root '.metadata') -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force $scaffold

Write-Host '==> Adding iOS usage descriptions' -ForegroundColor Cyan
$plist = Join-Path $root 'ios\Runner\Info.plist'
if (Test-Path $plist) {
    $content = Get-Content -LiteralPath $plist -Raw
    if ($content -notmatch 'NSMicrophoneUsageDescription') {
        $additions = @'
	<key>NSMicrophoneUsageDescription</key>
	<string>Microphone access is required so the companion can hear you speak.</string>
	<key>NSSpeechRecognitionUsageDescription</key>
	<string>Speech recognition turns what you say into text.</string>
	<key>NSLocalNetworkUsageDescription</key>
	<string>Local network access is used to connect to your AI robot.</string>
'@
        $content = $content -replace '(?s)</dict>\s*</plist>\s*$', "$additions`n</dict>`n</plist>`n"
        Set-Content -LiteralPath $plist -Value $content -Encoding UTF8
        Write-Host '    wrote microphone / speech / local network descriptions'
    } else {
        Write-Host '    usage descriptions already present'
    }
} else {
    Write-Host '    Info.plist not found - check that ios/ was generated' -ForegroundColor Yellow
}

Write-Host '==> Setting the Podfile deployment target' -ForegroundColor Cyan
$podfile = Join-Path $root 'ios\Podfile'
if (Test-Path $podfile) {
    $pod = Get-Content -LiteralPath $podfile -Raw
    if ($pod -match '#\s*platform :ios') {
        $pod = $pod -replace '#\s*platform :ios[^\r\n]*', "platform :ios, '15.0'"
        Set-Content -LiteralPath $podfile -Value $pod -Encoding UTF8
        Write-Host "    set platform :ios, '15.0'"
    }
}

Write-Host '==> flutter pub get' -ForegroundColor Cyan
Push-Location $root
try {
    & flutter pub get
    Write-Host ''
    Write-Host 'Done. Next steps:' -ForegroundColor Green
    Write-Host '  flutter analyze'
    Write-Host '  flutter test'
    Write-Host '  To get the app onto an iPhone, see docs\02-build-windows-to-iphone.md'
} finally {
    Pop-Location
}
