@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0zip_etapa_limpio.ps1" %*
exit /b %errorlevel%
