@echo off
cd /d "%~dp0"
rem The update may rewrite this file, so everything after it stays on one line.
powershell -NoProfile -ExecutionPolicy Bypass -File "tools\update.ps1" & call "tools\start.bat" & exit /b
