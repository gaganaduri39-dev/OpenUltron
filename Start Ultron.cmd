@echo off
rem Opens Ultron in its own window. Starts the background app first if it is not running
rem (tray icon near the clock + floating orb; right-click either for options).
cd /d "%~dp0"
if not exist ".venv\Scripts\pythonw.exe" (
  if not exist "%~dp0Install Ultron.cmd" (
    echo Ultron is not set up here. If you opened this from inside the ZIP,
    echo right-click the ZIP, choose "Extract All", then open "Install Ultron.cmd".
    pause
    exit /b 1
  )
  echo Ultron is not installed yet. Starting the one-time setup...
  call "%~dp0Install Ultron.cmd"
  exit /b
)
start "" ".venv\Scripts\pythonw.exe" -m ultron.ultron_desktop --open
