#Requires -Version 5.1
<#
.SYNOPSIS
  Push the current HEAD commit to GitHub through the REST API instead of git.

.DESCRIPTION
  The git smart-HTTP endpoint (github.com:443) is frequently reset from this
  network, while api.github.com stays reachable. This script builds the commit
  server-side with the Git Data API:

    parent ref -> blobs for changed files -> tree -> commit -> update ref

  Usage: powershell -File scripts\api-push.ps1 -BaseCommit <sha-on-remote>

  Keep this file ASCII-only.
#>
param(
    [Parameter(Mandatory = $true)][string]$BaseCommit,
    # Local commit to diff against. Defaults to BaseCommit. Use this when the
    # remote parent commit was itself created through this API (it will not
    # exist in the local object database).
    [string]$ContentBase = '',
    [switch]$SkipHeadCheck,
    [string]$Owner = 'pain-kind',
    [string]$Repo = 'companion',
    [string]$Branch = 'main'
)

$ErrorActionPreference = 'Stop'
$env:Path = "C:\Program Files\Git\cmd;$env:Path"
$env:GIT_TERMINAL_PROMPT = '0'
$env:GCM_INTERACTIVE = 'never'
Set-Location 'E:\app'

$out = "protocol=https`nhost=github.com`n`n" | & git credential fill 2>&1
$token = (($out | Select-String '^password=').Line) -replace '^password=', ''
if (-not $token) { throw 'No stored GitHub credential.' }

$headers = @{
    Authorization          = "token $token"
    Accept                 = 'application/vnd.github+json'
    'User-Agent'           = 'dsh-agent'
    'X-GitHub-Api-Version' = '2022-11-28'
}
$base = "https://api.github.com/repos/$Owner/$Repo"

function Invoke-Api {
    param([string]$Method, [string]$Uri, $Body)
    $params = @{ Uri = $Uri; Headers = $headers; Method = $Method; TimeoutSec = 60 }
    if ($null -ne $Body) {
        $params.Body = ([System.Text.Encoding]::UTF8.GetBytes(($Body | ConvertTo-Json -Depth 12 -Compress)))
        $params.ContentType = 'application/json; charset=utf-8'
    }
    for ($i = 1; $i -le 6; $i++) {
        try { return Invoke-RestMethod @params }
        catch {
            Write-Host "  API $Method $Uri failed ($i/6): $($_.Exception.Message)"
            Start-Sleep -Seconds 3
        }
    }
    throw "API call failed: $Method $Uri"
}

if ($ContentBase -eq '') { $ContentBase = $BaseCommit }
$changed = @(& git diff --name-only $ContentBase HEAD)
if ($changed.Count -eq 0) { Write-Host 'Nothing to push.'; exit 0 }
Write-Host "Changed files: $($changed -join ', ')"

$parentRef = Invoke-Api 'GET' "$base/git/ref/heads/$Branch"
$parentSha = $parentRef.object.sha
Write-Host "Remote head: $parentSha"
if (-not $SkipHeadCheck -and -not $parentSha.StartsWith($BaseCommit)) {
    throw "Remote head ($parentSha) != expected base ($BaseCommit). Someone else pushed; pull first."
}

$parentCommit = Invoke-Api 'GET' "$base/git/commits/$parentSha"
$treeItems = @()
foreach ($path in $changed) {
    if (-not (Test-Path -LiteralPath $path)) { Write-Host "  skip deleted file $path"; continue }
    $bytes = [System.IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $path))
    $b64 = [System.Convert]::ToBase64String($bytes)
    $blob = Invoke-Api 'POST' "$base/git/blobs" @{ content = $b64; encoding = 'base64' }
    Write-Host "  blob $path -> $($blob.sha.Substring(0,7))"
    $treeItems += @{ path = $path.Replace('\', '/'); mode = '100644'; type = 'blob'; sha = $blob.sha }
}

$tree = Invoke-Api 'POST' "$base/git/trees" @{ base_tree = $parentCommit.tree.sha; tree = $treeItems }
$message = (& git log -1 --pretty=%B) -join "`n"
$newCommit = Invoke-Api 'POST' "$base/git/commits" @{
    message = $message
    tree    = $tree.sha
    parents = @($parentSha)
}
Write-Host "New commit: $($newCommit.sha)"
Invoke-Api 'PATCH' "$base/git/refs/heads/$Branch" @{ sha = $newCommit.sha; force = $false } | Out-Null
Write-Host "Ref $Branch updated." -ForegroundColor Green
Write-Host $newCommit.sha
