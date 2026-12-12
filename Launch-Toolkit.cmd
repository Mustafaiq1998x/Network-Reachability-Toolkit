@echo off
powershell.exe -NoProfile -STA -File "%~dp0Launch-Toolkit.ps1" -Mode GUI
if errorlevel 1 pause
