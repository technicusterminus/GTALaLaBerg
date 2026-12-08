## Fotomodus ohne sichtbares Fenster und ohne Ton: Tools/foto_versteckt.ps1 -Nur kath_parker
## Rauchtest ebenso versteckt:                    Tools/foto_versteckt.ps1 -Rauchtest
## Startet Godot versteckt (Start-Process -WindowStyle Hidden) und blendet jedes doch sichtbare
## Fenster des Prozesses sofort aus. Bilder landen neben -Bild mit dem Fotonamen als Endung.
param([string]$Nur, [string]$Bild = "$env:TEMP/foto.png", [string]$Godot = $env:GODOT, [switch]$Rauchtest)
if (-not $Godot) { $Godot = "C:/Users/syntaggs/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe" }
$Projekt = (Resolve-Path "$PSScriptRoot/../Godot").Path
Add-Type @"
using System; using System.Runtime.InteropServices; using System.Text;
public class W {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
}
"@
$log = "$env:TEMP/lalaberg_godot.log"
$argumente = if ($Rauchtest) { @("--headless","--audio-driver","Dummy","--path",$Projekt,"--","--rauchtest") }
             else { @("--audio-driver","Dummy","--path",$Projekt,"--","--foto","--nur=$Nur","--bild=$Bild") }
$p = Start-Process -FilePath $Godot -ArgumentList $argumente -WindowStyle Hidden -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
$sichtbar = 0
$start = Get-Date
while (-not $p.HasExited) {
  # Haengt Godot (z. B. nach einem Skriptfehler), nach 5 Minuten beenden.
  if (((Get-Date) - $start).TotalSeconds -gt 300) { Stop-Process -Id $p.Id -Force; "abgebrochen nach 300 s"; break }
  [W]::EnumWindows({ param($h,$l) $id=0; [void][W]::GetWindowThreadProcessId($h,[ref]$id); if ($id -eq $p.Id -and [W]::IsWindowVisible($h)) { [void][W]::ShowWindow($h,0); $script:sichtbar++ }; $true }, [IntPtr]::Zero) | Out-Null
  Start-Sleep -Milliseconds 30
}
"sichtbar-versteckt=$sichtbar exit=$($p.ExitCode)"
Select-String -Path $log -Pattern "LALABERG_RAUCHTEST ende|ok=false|SCRIPT ERROR|LALABERG_BILD" | ForEach-Object { $_.Line.Substring(0, [Math]::Min(220, $_.Line.Length)) }
Select-String -Path "$log.err" -Pattern "SCRIPT ERROR|Parse Error" | Select-Object -First 6 | ForEach-Object { $_.Line }
