@echo off
rem One-click setup: installs everything Ultron needs, adds a desktop shortcut, then starts it.
rem Safe to run again (for example after downloading a newer version).
cd /d "%~dp0"
title Ultron setup
if not exist "%~dp0scripts\windows\install-ultron.ps1" (
  echo The rest of Ultron's files are missing. If you opened this from inside the ZIP,
  echo right-click the ZIP, choose "Extract All", then open "Install Ultron.cmd" from the new folder.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\windows\install-ultron.ps1"
if errorlevel 1 (
  echo.
  echo Setup did not finish. Read the red message above, fix it, then run Install Ultron again.
)
echo.
pause
