#Requires -Version 5.1
<#
.SYNOPSIS
  Local verification: generate platform folders, resolve packages, analyze, test.

.DESCRIPTION
  Runs the same steps the CI workflow runs, but on Windows.
  "flutter build ios" is NOT possible here (needs macOS + Xcode); everything
  up to that point works fine.

  Keep this file ASCII-only (Windows PowerShell 5.1 reads .ps1 as ANSI).
#>
param(
    [switch]$SkipBootstrap
)

$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot

# Mainland China mirrors (the Google endpoints are throttled to ~20KB/s here).
$env:FLUTTER_STORAGE_BASE_URL = 'https://mirrors.cloud.tencent.com/flutter'
$env:PUB_HOSTED_URL = 'https://mirrors.cloud.tencent.com/dart-pub'
$env:Path = "C:\flutter\bin;$env:Path"
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force

Set-Location $root

if (-not $SkipBootstrap -and -not (Test-Path (Join-Path $root 'ios'))) {
    Write-Host '==> bootstrap: generating ios/ and android/' -ForegroundColor Cyan
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'scripts\bootstrap.ps1')
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'bootstrap failed, continuing anyway' -ForegroundColor Yellow
    }
}

Write-Host ''
Write-Host '==> flutter pub get' -ForegroundColor Cyan
& flutter pub get
$pubExit = $LASTEXITCODE
Write-Host "pub get exit=$pubExit"

Write-Host ''
Write-Host '==> flutter analyze' -ForegroundColor Cyan
& flutter analyze 2>&1 | Tee-Object -FilePath (Join-Path $root 'analyze.log')
$analyzeExit = $LASTEXITCODE
Write-Host "analyze exit=$analyzeExit"

Write-Host ''
Write-Host '==> flutter test' -ForegroundColor Cyan
& flutter test 2>&1 | Tee-Object -FilePath (Join-Path $root 'test.log')
$testExit = $LASTEXITCODE
Write-Host "test exit=$testExit"

Write-Host ''
Write-Host '===== SUMMARY =====' -ForegroundColor Green
Write-Host "pub get : $pubExit"
Write-Host "analyze : $analyzeExit"
Write-Host "test    : $testExit"
