#Requires -Version 5.1
<#
.SYNOPSIS
  Wait for the latest GitHub Actions run, then fetch the ipa (or the failure logs).

.DESCRIPTION
  Polls the Actions API until the newest run finishes, then:
    - success: downloads the companion-unsigned-ipa artifact into dist\
    - failure: downloads the build-log artifact and greps the real errors

  Uses the GitHub credential already stored in Windows Credential Manager, so no
  token needs to be passed in.

  Keep this file ASCII-only.
#>
param(
    [string]$Owner = 'pain-kind',
    [string]$Repo = 'companion',
    [int]$TimeoutMinutes = 25,
    [string]$OutDir = 'E:\app\dist'
)

$ErrorActionPreference = 'Stop'
$env:Path = "C:\Program Files\Git\cmd;$env:Path"
$env:GIT_TERMINAL_PROMPT = '0'
$env:GCM_INTERACTIVE = 'never'

$out = "protocol=https`nhost=github.com`n`n" | & git credential fill 2>&1
$token = (($out | Select-String '^password=').Line) -replace '^password=', ''
if (-not $token) { throw 'No stored GitHub credential found.' }

$headers = @{
    Authorization          = "token $token"
    Accept                 = 'application/vnd.github+json'
    'User-Agent'           = 'dsh-agent'
    'X-GitHub-Api-Version' = '2022-11-28'
}
$base = "https://api.github.com/repos/$Owner/$Repo"

function Get-LatestRun {
    $runs = Invoke-RestMethod -Uri "$base/actions/runs?per_page=1" -Headers $headers -TimeoutSec 30
    return $runs.workflow_runs[0]
}

Write-Host 'Waiting for the newest run to finish ...' -ForegroundColor Cyan
$deadline = (Get-Date).AddMinutes($TimeoutMinutes)
$run = Get-LatestRun
Write-Host ("run #{0} sha={1} status={2}" -f $run.run_number, $run.head_sha.Substring(0, 7), $run.status)

while ((Get-Date) -lt $deadline) {
    Start-Sleep -Seconds 30
    $run = Get-LatestRun
    Write-Host ("  {0} {1} status={2} conclusion={3}" -f (Get-Date -Format 'HH:mm:ss'), "#$($run.run_number)", $run.status, $run.conclusion)
    if ($run.status -eq 'completed') { break }
}

if ($run.status -ne 'completed') {
    Write-Host 'Timed out waiting for the run.' -ForegroundColor Yellow
    exit 2
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$artifacts = Invoke-RestMethod -Uri "$base/actions/runs/$($run.id)/artifacts" -Headers $headers -TimeoutSec 30
Write-Host ''
$color = 'Red'
if ($run.conclusion -eq 'success') { $color = 'Green' }
Write-Host "conclusion=$($run.conclusion)" -ForegroundColor $color
Write-Host 'artifacts:'
foreach ($a in $artifacts.artifacts) {
    Write-Host ("  - {0} ({1} bytes, expired={2})" -f $a.name, $a.size_in_bytes, $a.expired)
}

foreach ($a in $artifacts.artifacts) {
    if ($a.expired) { continue }
    $zip = Join-Path $OutDir "$($a.name).zip"
    Write-Host "Downloading $($a.name) ..."
    Invoke-WebRequest -Uri "$base/actions/artifacts/$($a.id)/zip" -Headers $headers -OutFile $zip -TimeoutSec 300
    $dest = Join-Path $OutDir $a.name
    if (Test-Path $dest) { Remove-Item -Recurse -Force $dest }
    Expand-Archive -LiteralPath $zip -DestinationPath $dest -Force
    Write-Host "  -> $dest"
}

$ipa = Get-ChildItem -Recurse -Path $OutDir -Filter '*.ipa' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($ipa) {
    Write-Host ''
    Write-Host "IPA READY: $($ipa.FullName)  ($([math]::Round($ipa.Length/1MB,2)) MB)" -ForegroundColor Green
} else {
    Write-Host ''
    Write-Host 'No ipa produced. Inspecting the build log ...' -ForegroundColor Yellow
    $log = Get-ChildItem -Recurse -Path $OutDir -Filter 'build.log' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($log) {
        $lines = Get-Content -LiteralPath $log.FullName
        Write-Host "build.log lines: $($lines.Count)"
        $lines | Select-String -Pattern 'error:|Error Domain|fatal error|Failed to|requires a' | Select-Object -First 40 | ForEach-Object { Write-Host ('  ' + $_.Line.Trim()) }
        Write-Host '----- last 40 lines -----'
        $lines | Select-Object -Last 40 | ForEach-Object { Write-Host ('  ' + $_) }
    } else {
        Write-Host 'build.log artifact not found.'
    }
    exit 1
}
