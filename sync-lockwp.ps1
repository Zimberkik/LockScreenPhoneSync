# LockScreen - phone wallpaper sync
# Recomputes physical monitor layout, regenerates lockwp_phone.jpg (stretched)
# and updates LogonService.exe.config so Wallpaper.exe draws it in the right place.

$ErrorActionPreference = 'Stop'

$root  = 'C:\ProgramData\VoidVolker\LockScreen'
$cfg   = 'C:\Program Files\VoidVolker\LockScreen\LogonService\LogonService.exe.config'
$ff    = 'C:\ffmpeg\bin\ffmpeg.exe'
$out   = Join-Path $root 'lockwp_phone.jpg'
$log   = Join-Path $root 'sync-lockwp.log'
$lock  = Join-Path $root 'sync-lockwp.lock'

function W($m) {
    Add-Content -Path $log -Value ('[{0}] {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m) -Encoding UTF8
}

# --- single instance ---
if (Test-Path $lock) {
    $age = (Get-Date) - (Get-Item $lock).LastWriteTime
    if ($age.TotalMinutes -lt 5) { return }
}
Set-Content -Path $lock -Value (Get-Date) -Encoding ASCII

try {
    if (-not ('Disp' -as [type])) {
        Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class Disp {
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
  public struct DEVMODE {
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string dmDeviceName;
    public short dmSpecVersion, dmDriverVersion, dmSize, dmDriverExtra;
    public int dmFields;
    public int dmPositionX, dmPositionY;
    public int dmDisplayOrientation, dmDisplayFixedOutput;
    public short dmColor, dmDuplex, dmYResolution, dmTTOption, dmCollate;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string dmFormName;
    public short dmLogPixels;
    public int dmBitsPerPel, dmPelsWidth, dmPelsHeight, dmDisplayFlags, dmDisplayFrequency;
    public int dmICMMethod, dmICMIntent, dmMediaType, dmDitherType, dmReserved1, dmReserved2, dmPanningWidth, dmPanningHeight;
  }
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
  public struct DISPLAY_DEVICE {
    public int cb;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string DeviceName;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceString;
    public int StateFlags;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceID;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceKey;
  }
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool EnumDisplaySettings(string dev, int mode, ref DEVMODE dm);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool EnumDisplayDevices(string dev, uint num, ref DISPLAY_DEVICE dd, uint flags);
  public static string[] Get() {
    var res = new System.Collections.Generic.List<string>();
    uint i = 0; DISPLAY_DEVICE dd = new DISPLAY_DEVICE(); dd.cb = Marshal.SizeOf(dd);
    while (EnumDisplayDevices(null, i, ref dd, 0)) {
      if ((dd.StateFlags & 0x1) != 0) {
        DEVMODE dm = new DEVMODE(); dm.dmSize = (short)Marshal.SizeOf(dm);
        if (EnumDisplaySettings(dd.DeviceName, -1, ref dm))
          res.Add(string.Format("{0}|{1}|{2}|{3}|{4}|{5}", dd.DeviceName, dd.DeviceString, dm.dmPositionX, dm.dmPositionY, dm.dmPelsWidth, dm.dmPelsHeight));
      }
      dd.cb = Marshal.SizeOf(dd); i++;
    }
    return res.ToArray();
  }
}
"@
    }

    $displays = @()
    foreach ($line in [Disp]::Get()) {
        $p = $line.Split('|')
        if ($p.Count -eq 6) {
            $displays += [pscustomobject]@{
                Dev = $p[0]; Name = $p[1]
                X = [int]$p[2]; Y = [int]$p[3]
                W = [int]$p[4]; H = [int]$p[5]
            }
        }
    }
    W ('displays: ' + (($displays | ForEach-Object { "$($_.Dev) $($_.Name) $($_.X),$($_.Y) $($_.W)x$($_.H)" }) -join ' ; '))

    $phone = $displays | Where-Object { $_.Name -match 'spacedesk' } | Select-Object -First 1
    $em    = $displays | Where-Object { $_.Name -match 'eM713A' } | Select-Object -First 1
    if (-not $em) {
        $em = $displays | Where-Object { $_.Name -notmatch 'spacedesk' -and $_.Dev -ne '\\.\DISPLAY1' } | Select-Object -First 1
    }

    # --- wallpaper source ---
    $settings = Join-Path $root 'settings.json'
    $src = $null
    if (Test-Path $settings) {
        try { $src = (Get-Content $settings -Raw -Encoding UTF8 | ConvertFrom-Json).wallpaper } catch { }
    }
    if (-not $src -or -not (Test-Path -LiteralPath $src)) {
        $src = Join-Path $root 'lockwp.jpg'
        W ('source fallback: ' + $src)
    }

    # --- regenerate phone image (stretch, no crop, no bars) ---
    if ($phone) {
        $need = $false
        if (-not (Test-Path $out)) { $need = $true }
        else {
            Add-Type -AssemblyName System.Drawing
            $img = [System.Drawing.Image]::FromFile($out)
            if ($img.Width -ne $phone.W -or $img.Height -ne $phone.H) { $need = $true }
            $img.Dispose()
            if ((Get-Item -LiteralPath $src).LastWriteTime -gt (Get-Item $out).LastWriteTime) { $need = $true }
        }
        if ($need -and (Test-Path $ff)) {
            & $ff -y -loglevel error -i $src -vf "scale=$($phone.W):$($phone.H):flags=lanczos,setsar=1" -q:v 2 -update 1 $out
            W ("phone image rebuilt: $($phone.W)x$($phone.H) from $src")
        } elseif ($need) {
            W 'ffmpeg not found, image not rebuilt'
        } else {
            W "phone image ok: $($phone.W)x$($phone.H)"
        }
    } else {
        W 'spacedesk monitor not connected, phone image/coords untouched'
    }

    # --- update service config ---
    if ((Test-Path $cfg) -and $phone) {
        $text  = Get-Content $cfg -Raw -Encoding UTF8
        $orig  = $text
        $phoneArgs = "$($phone.X) $($phone.Y) $($phone.W) $($phone.H) $out"
        $text = [regex]::Replace($text, '(<add key="App\.Arguments Phone"\s+value=")[^"]*(")', { param($m) $m.Groups[1].Value + $phoneArgs + $m.Groups[2].Value })
        if ($em) {
            $emArgs = "$($em.X) $($em.Y) $($em.W) $($em.H) $(Join-Path $root 'lockwp.jpg')"
            $text = [regex]::Replace($text, '(<add key="App\.Arguments Monitor8"\s+value=")[^"]*(")', { param($m) $m.Groups[1].Value + $emArgs + $m.Groups[2].Value })
        }
        if ($text -ne $orig) {
            Copy-Item $cfg "$cfg.bak2" -Force
            [System.IO.File]::WriteAllText($cfg, $text, (New-Object System.Text.UTF8Encoding($true)))
            W 'config updated, restarting LogonService'
            Restart-Service LogonService -Force -ErrorAction Stop
            Start-Sleep -Seconds 2
            W ('service status: ' + (Get-Service LogonService).Status)
        } else {
            W 'config already up to date'
        }
    }

    # --- watchdog: locked, phone connected, but its Wallpaper.exe is gone (restart limit burned) ---
    if ($phone) {
        $svc = Get-Service LogonService -ErrorAction SilentlyContinue
        $locked = $null -ne (Get-Process LogonUI -ErrorAction SilentlyContinue)
        if ($svc -and $svc.Status -eq 'Running' -and $locked) {
            $svcProc = Get-Process -Name 'LogonService' -ErrorAction SilentlyContinue | Select-Object -First 1
            $uptime = if ($svcProc) { ((Get-Date) - $svcProc.StartTime).TotalSeconds } else { 999 }
            if ($uptime -gt 90) {
                $hasPhone = $false
                foreach ($p in (Get-CimInstance Win32_Process -Filter "Name='Wallpaper.exe'" -ErrorAction SilentlyContinue)) {
                    if ($p.CommandLine -like '*lockwp_phone*') { $hasPhone = $true }
                }
                if (-not $hasPhone) {
                    W 'phone wallpaper process missing while locked, restarting service'
                    Restart-Service LogonService -Force -ErrorAction Stop
                    Start-Sleep -Seconds 2
                    W ('service status: ' + (Get-Service LogonService).Status)
                }
            }
        }
    }

    W 'done'
}
catch {
    W ('ERROR: ' + $_.Exception.Message)
}
finally {
    Remove-Item $lock -ErrorAction SilentlyContinue
}
