# SCAVIUM Wallet — respaldo y sincronizacion Git

Configurar una vez por clon: `git config --local sync.machine argentina` (o `italia`).
Prioridad: parametro explicito, GIT_SYNC_MACHINE, configuracion local. No se lee ~/.git-sync-machine.

Windows CMD: `git-respaldar-y-sincronizar.bat -Machine italia -DryRun`.
Linux: `bash git-respaldar-y-sincronizar.sh --machine italia --dry-run`.
Quitar DryRun/--dry-run para ejecutar. Remoto alternativo: -Remote / --remote.
Desactivar submodulos: -UpdateSubmodules 0 / --no-submodules.
La simulacion hace fetch (actualiza referencias remotas locales), no crea respaldos ni cambia la rama de trabajo.

Antes de viajar, revisar git status, confirmar cambios deliberadamente y publicar la rama correspondiente. El script no hace add, commit ni push de main. Al llegar, ejecutar el script para respaldar el HEAD local mediante rama y tag remoto verificados y avanzar a la rama principal mediante fast-forward. Si se ejecuta desde otra rama, termina en la principal, conservando la rama original. No integra automaticamente ramas de trabajo en main.

Bloquea cambios pendientes, commits locales no publicados, divergencias y operaciones Git pendientes. No utiliza reset --hard ni clean. No ejecutar simultaneamente con otras operaciones Git. Si falla, revisar git status y las referencias backup antes de reintentar. Los respaldos Git no incluyen archivos ignorados ni secretos locales. No publicar claves, seeds ni credenciales.

Recuperacion: `git fetch origin --tags`, `git switch -c recuperacion backup-<equipo>-<identificador>` (reemplazar por el tag real). No sobrescribir main.

Validacion: Bash syntax y repositorio temporal con remoto bare: simulacion, actualizacion atrasada, verificacion rama/tag, bloqueo de cambios y commits no publicados: PASS. PowerShell/Windows no ejecutados en este entorno.
