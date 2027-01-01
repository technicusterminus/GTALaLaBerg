# Spiel selbst ausprobieren, sichtbar und mit Ton:
#   Tools/spiele.ps1                  gleich in Unterdießen, mit Auto daneben (flüchtiges Testkonto)
#   Tools/spiele.ps1 -Normal          ganz normaler Spielstart mit eigenem Spielstand
param([switch]$Normal)
$Godot = if ($env:GODOT) { $env:GODOT } else { "$env:LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64.exe" }
$Projekt = (Resolve-Path "$PSScriptRoot/../Godot").Path
$argumente = @("--path", "`"$Projekt`"")
if (-not $Normal) { $argumente += @("-s", "res://pruefung/testfahrt.gd", "--", "--testkonto", "--spielbeginn=frei", "--ziel=dorf") }
Start-Process -FilePath $Godot -ArgumentList $argumente
