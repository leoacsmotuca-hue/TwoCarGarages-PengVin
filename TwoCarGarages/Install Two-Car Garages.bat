@echo off
rem Two-Car Garages: installs the mod and upgrades your saves (backups first). Close the game before running.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\install.ps1" %*
echo.
pause
