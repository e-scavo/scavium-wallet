#Requires -Version 5.1
[CmdletBinding()]
param(
  [ValidatePattern('^[A-Za-z0-9._-]+$')][string]$Remote = 'origin',
  [ValidateSet(0,1)][int]$UpdateSubmodules = $(if ($env:UPDATE_SUBMODULES -eq "0") { 0 } else { 1 }),
  [switch]$DryRun,
  [string]$Machine
)
$ErrorActionPreference = 'Stop'
# PowerShell 5.1 puede convertir stderr de git.exe en errores terminantes
# si ErrorActionPreference=Stop, incluso con exit code 0 (p.ej. "remote:").
function Invoke-GitChecked {
  param([Parameter(ValueFromRemainingArguments=$true)][string[]]$GitArguments)
  $previousPreference = $ErrorActionPreference
  try {
    $ErrorActionPreference = 'Continue'
    $output = @(& $script:GitExecutable @GitArguments 2>&1)
    $code = $LASTEXITCODE
  } finally {
    $ErrorActionPreference = $previousPreference
  }
  if ($code -ne 0) {
    throw "git $($GitArguments -join ' ') fallo (codigo $code): $($output -join [Environment]::NewLine)"
  }
  return @($output | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] })
}
function Test-GitCommand {
  param([string[]]$Arguments)
  $previousPreference = $ErrorActionPreference
  try {
    $ErrorActionPreference = 'Continue'
    & $script:GitExecutable @Arguments *> $null
    $code = $LASTEXITCODE
  } finally {
    $ErrorActionPreference = $previousPreference
  }
  return ($code -eq 0)
}
function Log([string]$Message) { Write-Host "[git-sync] $Message" }
try {
  $gitCommand = Get-Command git.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
  if (-not $gitCommand) { throw 'No se encontro git.exe en PATH.' }
  $script:GitExecutable = $gitCommand.Source
  $root = (Invoke-GitChecked rev-parse --show-toplevel | Select-Object -First 1).Trim()
  Set-Location -LiteralPath $root
  [void](Invoke-GitChecked remote get-url $Remote)
  $gitDir = (Invoke-GitChecked rev-parse --git-dir | Select-Object -First 1).Trim()
  if (Test-Path (Join-Path $gitDir 'index.lock')) { throw 'Existe index.lock: revisar otra operacion Git.' }
  if (-not $Machine) { $Machine = $env:GIT_SYNC_MACHINE }
  if (-not $Machine -and (Test-GitCommand @('config','--local','--get','sync.machine'))) {
    $Machine = (Invoke-GitChecked config --local --get sync.machine | Select-Object -First 1).Trim()
  }
  if ($machine -cnotmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,39}$') { throw 'Identificador invalido.' }
  $branch = (Invoke-GitChecked symbolic-ref --quiet --short HEAD | Select-Object -First 1).Trim()
  if ($branch -like 'backup/*') { throw 'No ejecutar desde una rama de respaldo.' }
  if (@(Invoke-GitChecked ls-files -u).Count -gt 0) { throw 'Existen conflictos de merge sin resolver.' }
  $remoteRefs = @(Invoke-GitChecked ls-remote --symref $Remote HEAD)
  $headLine = $remoteRefs | Where-Object { $_ -match '^ref: refs/heads/(\S+)\s+HEAD$' } | Select-Object -First 1
  if ($headLine) { $main = [regex]::Match($headLine, '^ref: refs/heads/(\S+)\s+HEAD$').Groups[1].Value }
  elseif (Test-GitCommand @('ls-remote','--exit-code','--heads',$Remote,'main')) { $main = 'main' }
  elseif (Test-GitCommand @('ls-remote','--exit-code','--heads',$Remote,'master')) { $main = 'master' }
  else { throw 'No se encontro main/master remoto.' }
  if ($main -notmatch '^[A-Za-z0-9._/-]+$') { throw 'Rama principal invalida.' }
  Log "Equipo=$machine | origen=$branch | principal=$main | remoto=$Remote"
  Log "Repositorio=$root"
  [void](Invoke-GitChecked fetch $Remote --prune)
  foreach ($state in @('MERGE_HEAD','CHERRY_PICK_HEAD','REVERT_HEAD','rebase-merge','rebase-apply','sequencer')) {
    $statePath = Invoke-GitChecked rev-parse --git-path $state | Select-Object -First 1
    if (Test-Path -LiteralPath $statePath) { throw "Operacion Git pendiente: $state" }
  }
  $status = @(Invoke-GitChecked status --porcelain --untracked-files=all --ignore-submodules=none)
  if ($status.Count -gt 0) { throw "Hay cambios locales pendientes (incluidos no rastreados). Ejecutar git status, confirmar y publicar antes de sincronizar: $($status -join '; ')" }
  $upstream = @(Invoke-GitChecked rev-parse --abbrev-ref --symbolic-full-name '@{upstream}') | Select-Object -First 1
  $upstream = "$upstream".Trim()
  if (-not $upstream.StartsWith("$Remote/")) { throw "La rama actual debe seguir una rama de $Remote; upstream actual: $upstream" }
  $counts = ((Invoke-GitChecked rev-list --left-right --count "HEAD...@{upstream}" | Select-Object -First 1) -split '\s+') | Where-Object { $_ }
  if ([int]$counts[0] -gt 0) { throw "Hay $($counts[0]) commit(s) locales sin publicar en $upstream. Publicarlos antes de sincronizar." }
  if (-not (Test-GitCommand @('show-ref','--verify','--quiet',"refs/remotes/$Remote/$main"))) { throw 'Referencia principal remota inexistente.' }
  if (Test-GitCommand @('show-ref','--verify','--quiet',"refs/heads/$main")) {
    $mainCounts = ((Invoke-GitChecked rev-list --left-right --count "refs/heads/$main...refs/remotes/$Remote/$main" | Select-Object -First 1) -split '\s+') | Where-Object { $_ }
    if ([int]$mainCounts[0] -gt 0) { throw "main/master local contiene $($mainCounts[0]) commit(s) no publicados. Sincronizacion bloqueada." }
  }
  Log 'Preflight OK: arbol limpio, rama publicada, rama principal sin commits locales pendientes.'
  if ($DryRun -or $env:DRY_RUN -eq '1') { Log 'Vista previa: no se crearon respaldos ni se modificaron ramas locales.'; exit 0 }
  $stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ')
  $short = (Invoke-GitChecked rev-parse --short=10 HEAD | Select-Object -First 1).Trim()
  $base = "$stamp-$short-$PID"
  $backup = "backup/$machine/$base"
  $tag = "backup-$machine-$base"
  [void](Invoke-GitChecked branch $backup HEAD)
  $oid = (Invoke-GitChecked rev-parse HEAD | Select-Object -First 1).Trim()
  [void](Invoke-GitChecked push $Remote "refs/heads/${backup}:refs/heads/${backup}")
  [void](Invoke-GitChecked tag -a $tag -m "Backup $machine; origen $branch; UTC $stamp; commit $oid")
  [void](Invoke-GitChecked push $Remote "refs/tags/${tag}:refs/tags/${tag}")
  $published = ((Invoke-GitChecked ls-remote $Remote "refs/heads/$backup" | Select-Object -First 1) -split '\s+')[0]
  if ($published -ne $oid) { throw 'No se pudo verificar el respaldo remoto.' }
  $tagPublished = ((Invoke-GitChecked ls-remote $Remote "refs/tags/$tag^{}" | Select-Object -First 1) -split '\s+')[0]
  if ($tagPublished -ne $oid) { throw 'Tag remoto no verificado.' }
  Log "Respaldo verificado: $backup ($oid) y tag $tag"
  if ($branch -ne $main -and (Test-GitCommand @('show-ref','--verify','--quiet',"refs/heads/$main"))) {
    $oldMain = (Invoke-GitChecked rev-parse "refs/heads/$main" | Select-Object -First 1).Trim()
    $newMain = (Invoke-GitChecked rev-parse "refs/remotes/$Remote/$main" | Select-Object -First 1).Trim()
    if ($oldMain -ne $newMain) {
      $safety = "backup/$machine/main-before-sync-$base"
      [void](Invoke-GitChecked branch $safety $main)
      [void](Invoke-GitChecked push $Remote "refs/heads/${safety}:refs/heads/${safety}")
      $verified = ((Invoke-GitChecked ls-remote $Remote "refs/heads/$safety" | Select-Object -First 1) -split '\s+')[0]
      if ($verified -ne $oldMain) { throw 'No se verifico el respaldo adicional de main.' }
      Log "Main previo conservado en $safety"
    }
  }
  if (Test-GitCommand @('show-ref','--verify','--quiet',"refs/heads/$main")) { [void](Invoke-GitChecked switch --no-overwrite-ignore $main) }
  else { [void](Invoke-GitChecked switch --no-overwrite-ignore -c $main --track "$Remote/$main") }
  [void](Invoke-GitChecked merge --ff-only --no-overwrite-ignore "$Remote/$main")
  if ($UpdateSubmodules -eq 1) { [void](Invoke-GitChecked submodule update --init --recursive) }
  $final = (Invoke-GitChecked rev-parse --short HEAD | Select-Object -First 1).Trim()
  Log "FINALIZADO: $main = $Remote/$main ($final)"
  Log "Respaldo: $backup | tag: $tag | equipo: $machine"
  Log 'Los archivos ignorados/no rastreados que permanezcan no se eliminan.'
  exit 0
} catch {
  Write-Host "[git-sync] ERROR: $($_.Exception.Message)" -ForegroundColor Red
  Write-Host '[git-sync] Se detuvo la sincronizacion. Revisar la rama actual y el respaldo antes de reintentar.'
  exit 1
}
