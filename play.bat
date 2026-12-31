@echo off
cd /d "%~dp0"
set "GODOT=tools\godot\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" powershell -NoProfile -ExecutionPolicy Bypass -File "tools\get_godot.ps1"
if not exist "%GODOT%" (
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0."
