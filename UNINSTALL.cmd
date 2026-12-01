@echo off
setlocal
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0Manage.ps1" -Action Uninstall
if errorlevel 1 pause
