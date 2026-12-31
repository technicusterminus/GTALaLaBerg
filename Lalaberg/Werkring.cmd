@echo off
setlocal
set "SPIEL=%~dp0."
set "MOTOR=%GODOT%"
if exist "%MOTOR%" goto bereit
for %%F in (godot.exe godot4.exe) do if not "%%~$PATH:F"=="" set "MOTOR=%%~$PATH:F"
if exist "%MOTOR%" goto bereit
for %%F in ("%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64.exe") do if exist "%%~fF" set "MOTOR=%%~fF"
if exist "%MOTOR%" goto bereit
echo Godot 4.7.2 wurde nicht gefunden. Bitte project.godot im Godot-Editor importieren und F5 druecken.
pause
exit /b 1
:bereit
start "" /D "%SPIEL%" "%MOTOR%" --path "%SPIEL%" -- --werkring --kein-mausfang
