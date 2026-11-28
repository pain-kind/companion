#Requires -Version 5.1
<#
.SYNOPSIS
  Screenshot the Sideloadly window (only that window, not the desktop).

.DESCRIPTION
  Enumerates top-level windows owned by the sideloadly process, picks the
  largest visible one, and saves it as PNG. Used to verify that the iPhone shows
  up in Sideloadly before handing the final step to the user.

  Keep this file ASCII-only.
#>
param(
    [string]$Out = 'E:\app\dist\sideloadly.png',
    [switch]$Launch,
    [int]$WaitSeconds = 15
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$src = @"
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
public class WinShot {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetWindowTextLength(IntPtr h);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static List<long> Handles(uint pid) {
    var res = new List<long>();
    EnumWindows((h, l) => {
      uint p; GetWindowThreadProcessId(h, out p);
      if (p == pid && IsWindowVisible(h)) { res.Add(h.ToInt64()); }
      return true;
    }, IntPtr.Zero);
    return res;
  }
  public static string Title(IntPtr h) {
    int len = GetWindowTextLength(h);
    var sb = new StringBuilder(len + 1);
    GetWindowText(h, sb, sb.Capacity);
    return sb.ToString();
  }
  public static int[] Rect(IntPtr h) {
    RECT r; GetWindowRect(h, out r);
    return new int[] { r.Left, r.Top, r.Right - r.Left, r.Bottom - r.Top };
  }
}
"@
if (-not ('WinShot' -as [type])) { Add-Type -TypeDefinition $src }

$exe = Join-Path $env:LOCALAPPDATA 'Programs\Sideloadly\sideloadly.exe'
if ($Launch) {
    Get-Process sideloadly -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Seconds 2
    Start-Process -FilePath $exe -WorkingDirectory (Split-Path $exe) | Out-Null
    Start-Sleep -Seconds $WaitSeconds
}

$proc = Get-Process sideloadly -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $proc) { Write-Host 'sideloadly is not running'; exit 1 }

$best = $null
foreach ($h in [WinShot]::Handles([uint32]$proc.Id)) {
    $ptr = [IntPtr]$h
    $r = [WinShot]::Rect($ptr)
    $title = [WinShot]::Title($ptr)
    Write-Host ("  window {0}x{1} '{2}'" -f $r[2], $r[3], $title)
    if ($null -eq $best -or ($r[2] * $r[3]) -gt ($best[2] * $best[3])) {
        $best = @($r[0], $r[1], $r[2], $r[3])
        $bestPtr = $ptr
    }
}
if ($null -eq $best) { Write-Host 'no visible window'; exit 1 }

[WinShot]::SetForegroundWindow($bestPtr) | Out-Null
Start-Sleep -Seconds 2

New-Item -ItemType Directory -Force -Path (Split-Path $Out) | Out-Null
$bmp = New-Object System.Drawing.Bitmap $best[2], $best[3]
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($best[0], $best[1], 0, 0, $bmp.Size)
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()
Write-Host "saved: $Out ($($best[2])x$($best[3]))"
