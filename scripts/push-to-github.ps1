#Requires -Version 5.1
<#
.SYNOPSIS
  Push this repo to GitHub so the macOS CI can build the iOS ipa.

.DESCRIPTION
  Usage:
    powershell -ExecutionPolicy Bypass -File scripts\push-to-github.ps1 -RepoUrl https://github.com/<you>/companion.git

  Prerequisite: create an EMPTY repository on github.com first (no README, no .gitignore).
  The repo URL is the https one; you will be prompted for username + token
  (GitHub no longer accepts account passwords - use a Personal Access Token).

  Keep this file ASCII-only (Windows PowerShell 5.1 reads .ps1 as ANSI).
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$RepoUrl,
    [string]$Branch = 'main'
)

$ErrorActionPreference = 'Stop'

# Git was installed by install-toolchain.ps1 but the current shell may predate it.
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    $env:Path = "C:\Program Files\Git\cmd;$env:Path"
}
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw 'git not found. Run scripts\install-toolchain.ps1 first.'
}

$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

if (-not (Test-Path (Join-Path $root '.git'))) {
    throw "No git repo at $root. Run: git init ; git add -A ; git commit -m init"
}

$existing = & git remote
if ($existing -contains 'origin') {
    & git remote set-url origin $RepoUrl
} else {
    & git remote add origin $RepoUrl
}

& git branch -M $Branch
Write-Host "Pushing to $RepoUrl ($Branch) ..." -ForegroundColor Cyan
& git push -u origin $Branch

Write-Host ''
Write-Host 'Pushed. Next:' -ForegroundColor Green
Write-Host '  1. Open the repo page -> Actions tab'
Write-Host '  2. Wait for "build-ios-ipa" (8-15 min)'
Write-Host '  3. Download the companion-unsigned-ipa artifact'
Write-Host '  4. Sign it with Sideloadly over your USB cable'
