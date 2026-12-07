$ErrorActionPreference = 'Stop'
$launcher = Get-Command py.exe -ErrorAction SilentlyContinue
if ($launcher) {
    & $launcher.Source -3 (Join-Path $PSScriptRoot 'zip_etapa_limpio.py') @args
} else {
    & python.exe (Join-Path $PSScriptRoot 'zip_etapa_limpio.py') @args
}
exit $LASTEXITCODE
