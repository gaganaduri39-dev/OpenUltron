@echo off
rem One-click setup: installs everything Ultron needs, adds a desktop shortcut, then starts it.
rem Safe to run again (for example after downloading a newer version).
cd /d "%~dp0"
title Ultron setup
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\windows\install-ultron.ps1"
if errorlevel 1 (
  echo.
  echo Setup did not finish. Read the red message above, fix it, then run Install Ultron again.
)
echo.
pause
