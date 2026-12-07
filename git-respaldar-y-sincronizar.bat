@echo off
setlocal
pushd "%~dp0" || exit /b 1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0git-respaldar-y-sincronizar.ps1" %*
set "RESULT=%ERRORLEVEL%"
popd
exit /b %RESULT%
