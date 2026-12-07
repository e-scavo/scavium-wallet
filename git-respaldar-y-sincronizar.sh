#!/usr/bin/env bash
set -euo pipefail
REMOTE=origin
machine_arg=
while (($#)); do
  case "$1" in
    --machine) [[ $# -ge 2 ]] || exit 2; machine_arg="$2"; shift 2;;
    --remote) [[ $# -ge 2 ]] || exit 2; REMOTE="$2"; shift 2;;
    --dry-run) DRY_RUN=1; shift;;
    --no-submodules) UPDATE_SUBMODULES=0; shift;;
    *) printf 'Parametro desconocido: %s\n' "$1" >&2; exit 2;;
  esac
done
UPDATE_SUBMODULES="${UPDATE_SUBMODULES:-1}"
DRY_RUN="${DRY_RUN:-0}"

log(){ printf '[git-sync] %s\n' "$*"; }
fail(){ log "ERROR: $*" >&2; exit 1; }
command -v git >/dev/null || fail 'Git no esta instalado.'
[[ "$REMOTE" =~ ^[a-zA-Z0-9._-]+$ ]] || fail 'Nombre de remoto invalido.'
[[ "$UPDATE_SUBMODULES" =~ ^[01]$ && "$DRY_RUN" =~ ^[01]$ ]] || fail 'Variables UPDATE_SUBMODULES/DRY_RUN deben ser 0 o 1.'
root="$(git rev-parse --show-toplevel 2>/dev/null)" || fail 'Ejecutar dentro de un repositorio Git.'
cd "$root"
[[ -z "$(git rev-parse --show-prefix)" ]] || fail 'No se pudo acceder a la raiz.'
git remote get-url "$REMOTE" >/dev/null || fail 'Remoto inexistente.'
[[ ! -e "$(git rev-parse --git-path index.lock)" ]] || fail 'Existe .git/index.lock; revisar otra operacion Git.'
machine="${machine_arg:-${GIT_SYNC_MACHINE:-}}"
if [[ -z "$machine" ]]; then machine="$(git config --local --get sync.machine || true)"; fi
[[ "$machine" =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]{0,39}$ ]] || fail 'Definir --machine o git config --local sync.machine argentina/italia.'
branch="$(git symbolic-ref --quiet --short HEAD 2>/dev/null)" || fail 'HEAD detached: cambiar a una rama antes de continuar.'
[[ "$branch" != backup/* ]] || fail 'No ejecutar desde una rama de respaldo.'
[[ -z "$(git ls-files -u)" ]] || fail 'Existen conflictos de merge sin resolver.'
headbranch="$(git ls-remote --symref "$REMOTE" HEAD | sed -n 's@^ref: refs/heads/\([^[:space:]]*\)[[:space:]]*HEAD$@\1@p' | head -n 1)" || fail 'No se pudo consultar HEAD remoto.'
if [[ -z "$headbranch" ]]; then
  if git ls-remote --exit-code --heads "$REMOTE" main >/dev/null; then headbranch=main
  elif git ls-remote --exit-code --heads "$REMOTE" master >/dev/null; then headbranch=master
  else fail 'No se encontro main/master remoto.'; fi
fi
[[ "$headbranch" =~ ^[a-zA-Z0-9._/-]+$ ]] || fail 'Rama principal invalida.'
log "Equipo=$machine | origen=$branch | principal=$headbranch | remoto=$REMOTE"
log "Repositorio=$root"
git fetch "$REMOTE" --prune
for state in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply sequencer; do
  [[ ! -e "$(git rev-parse --git-path "$state")" ]] || fail "Operacion Git pendiente: $state"
done
status="$(git status --porcelain --untracked-files=all --ignore-submodules=none)"
[[ -z "$status" ]] || fail "Hay cambios pendientes. Confirmar y publicar antes de sincronizar. git status:
$status"
upstream="$(git rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null)" || fail 'La rama actual no tiene upstream; configurar seguimiento remoto.'
[[ "$upstream" == "$REMOTE/"* ]] || fail "Upstream $upstream no pertenece a $REMOTE."
read -r ahead behind < <(git rev-list --left-right --count "HEAD...@{upstream}")
[[ "$ahead" == 0 ]] || fail "Hay $ahead commit(s) locales sin publicar en $upstream."

git show-ref --verify --quiet "refs/remotes/$REMOTE/$headbranch" || fail 'No existe rama principal remota.'
if git show-ref --verify --quiet "refs/heads/$headbranch"; then
  read -r main_ahead main_behind < <(git rev-list --left-right --count "refs/heads/$headbranch...refs/remotes/$REMOTE/$headbranch")
  [[ "$main_ahead" == 0 ]] || fail "Rama principal local contiene $main_ahead commit(s) no publicados."
fi
log 'Preflight OK: arbol limpio, rama publicada, principal sin commits locales pendientes.'
if [[ "$DRY_RUN" == 1 ]]; then log 'Vista previa: sin respaldos ni cambios en ramas locales.'; exit 0; fi
stamp="$(date -u +%Y%m%dT%H%M%SZ)"
short="$(git rev-parse --short=10 HEAD)"
base="${stamp}-${short}-${BASHPID}"
backup="backup/${machine}/${base}"
tag="backup-${machine}-${base}"
# Crear el respaldo sobre una rama temporal sin tocar la rama original.
git branch "$backup" HEAD
backup_oid="$(git rev-parse HEAD)"
git push "$REMOTE" "refs/heads/$backup:refs/heads/$backup"
git tag -a "$tag" -m "Backup ${machine}; origen ${branch}; UTC ${stamp}; commit ${backup_oid}"
git push "$REMOTE" "refs/tags/$tag:refs/tags/$tag"
remote_oid="$(git ls-remote "$REMOTE" "refs/heads/$backup" | awk '{print $1}')"
[[ "$remote_oid" == "$backup_oid" ]] || fail 'No se pudo verificar el respaldo remoto. Se conserva la rama backup local.'
[[ "$(git ls-remote "$REMOTE" "refs/tags/$tag^{}" | awk '{print $1}')" == "$backup_oid" ]] || fail 'Tag remoto no verificado.'
log "Respaldo verificado: $backup ($backup_oid) y tag $tag"
# La rama principal local puede contener commits propios: quedan recuperables
# por la referencia de respaldo solo si era la rama original.
if [[ "$branch" != "$headbranch" ]] && git show-ref --verify --quiet "refs/heads/$headbranch"; then
  main_oid="$(git rev-parse "refs/heads/$headbranch")"
  remote_main_oid="$(git rev-parse "refs/remotes/$REMOTE/$headbranch")"
  if [[ "$main_oid" != "$remote_main_oid" ]]; then
    safety="backup/${machine}/main-before-sync-${base}"
    git branch "$safety" "$headbranch"
    git push "$REMOTE" "refs/heads/$safety:refs/heads/$safety"
    [[ "$(git ls-remote "$REMOTE" "refs/heads/$safety" | awk '{print $1}')" == "$main_oid" ]] || fail 'No se verifico respaldo adicional de main.'
    log "Main previo conservado en $safety"
  fi
fi
if git show-ref --verify --quiet "refs/heads/$headbranch"; then
  git switch --no-overwrite-ignore "$headbranch"
else
  git switch --no-overwrite-ignore -c "$headbranch" --track "$REMOTE/$headbranch"
fi
git merge --ff-only --no-overwrite-ignore "$REMOTE/$headbranch"
if [[ "$UPDATE_SUBMODULES" == 1 ]]; then
  git submodule update --init --recursive || fail 'Fallo la actualizacion de submodulos (backup ya verificado).'
fi
log "FINALIZADO: $headbranch = $REMOTE/$headbranch ($(git rev-parse --short HEAD))"
log "Respaldo: $backup | tag: $tag | equipo: $machine"
log 'Los archivos ignorados/no rastreados que permanezcan no se eliminan.'
