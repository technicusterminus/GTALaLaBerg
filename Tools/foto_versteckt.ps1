## Fotomodus, Rauchtest und Import ohne sichtbares Fenster und ohne Ton:
##   Tools/foto_versteckt.ps1 -Import      (nach neuen Texturen, neuen Skripten, neuen .import-Dateien)
##   Tools/foto_versteckt.ps1 -Nur kath_parker
##   Tools/foto_versteckt.ps1 -Rauchtest
## Godot laeuft auf einem eigenen, nicht angezeigten Windows-Desktop (Tools/teste_godot_verdeckt.py).
## Fenster auf dem Hauptbildschirm entstehen dadurch nicht, auch nicht kurz.
## Ausgabe und Fehler landen im Godot-Log (--log-file); Bilder neben -Bild mit dem Fotonamen.
param([string]$Nur, [string]$Bild = "$env:TEMP/foto.png", [switch]$Rauchtest, [switch]$Import, [int]$Sekunden = 300)

# Die Konsolen-Variante startet nur die GUI-Variante; der Helfer nimmt direkt die GUI-Variante.
$Godot = if ($env:GODOT) { $env:GODOT } else { "C:/Users/syntaggs/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64.exe" }
$Projekt = (Resolve-Path "$PSScriptRoot/../Godot").Path
$helfer = (Resolve-Path "$PSScriptRoot/teste_godot_verdeckt.py").Path
$log = "$env:TEMP/lalaberg_godot.log"
Remove-Item -ErrorAction SilentlyContinue $log, "$log.err"

$spiel = @("--log-file", $log, "--path", $Projekt, "--")
if ($Import) { $spiel = @("--log-file", $log, "--headless", "--import", "--path", $Projekt) }
elseif ($Rauchtest) {
    # Wie in Godot/README.md gehört --headless vor die Trennung der Spielargumente.
    # Dahinter würde Godot auch für den Funktionstest die ganze Stadt rendern.
    $spiel = @("--log-file", $log, "--path", $Projekt, "--headless", "--", "--rauchtest")
} else { $spiel += @("--foto", "--nur=$Nur", "--bild=$Bild") }
$argumente = @($helfer, $Godot) + $spiel

$p = Start-Process -FilePath "python" -ArgumentList $argumente -WindowStyle Hidden -PassThru `
	-RedirectStandardOutput "$env:TEMP/lalaberg_helfer.txt" -RedirectStandardError "$log.err"
$null = $p.Handle   # ohne das bleibt ExitCode leer
if (-not $p.WaitForExit($Sekunden * 1000)) {
	# Zeitgrenze: den Helfer und sein Godot-Kind beenden, nichts anderes.
	& taskkill.exe /PID $p.Id /T /F | Out-Null
	"ABGEBROCHEN nach $Sekunden s"
}
$p.WaitForExit()
"exit=$($p.ExitCode)"
if (Test-Path "$env:TEMP/lalaberg_helfer.txt") { Get-Content "$env:TEMP/lalaberg_helfer.txt" | Select-Object -Last 3 }
if (Test-Path $log) {
	Select-String -Path $log -Pattern "LALABERG_RAUCHTEST ende|ok=false|^ERROR|SCRIPT ERROR|Parse Error|LALABERG_BILD" |
		ForEach-Object { $_.Line.Substring(0, [Math]::Min(220, $_.Line.Length)) }
}
