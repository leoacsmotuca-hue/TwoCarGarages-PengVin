@echo off
rem Two-Car Garages: removes the mod from every mods folder it was installed into. Saves are not changed.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\uninstall.ps1" %*
echo.
pause
