# Acta coordinada — Faucet 6585 / Wallet 26.5.10 — 21/12/2026

## Bases y alcance
Operador: Wallet 26.5.9 PASS 21 entradas; Faucet 6584 PASS 29 entradas, sellos anteriores incluidos. Wallet ZIP completo recibido SHA256 dc9e668ea1fd059890431596d8f26ee48345771cbf7807ec830f646b9cdbbec7; Faucet reconstrucción acumulada previa 6584 a partir de ZIP completo 6582 y deltas 6583/6584, último delta SHA256 68f031a9b68f000e312122cf0fa37c1a3460a86c6e74601a4832a2c9bb60fa41. Verificadores de base ejecutados; no acceso a un ZIP completo 6584 nuevo, no inferir cambios locales no aportados.

Phase10 cerrada. Publicación v0.2.4 TESTNET ya documentada en 6584, no se vuelve a publicar. W-18.V implementado 26.5.9: pendiente CI en siguiente tag autorizado por operador. Este corte no toca workflow, build, firma, pubspec, código Wallet, servicios Faucet, base de datos, APIs, ni contrato congelado 6572 r2. F-08/F-09/J-09 y confianza pública mantienen sus límites TESTNET; no declarar PASS adicional. No se repiten integrales.

## Punto 5: avance real
- F-14: herramienta offline custodyproof, reto Ed25519 de ensayo con dominio separado, dos claves distintas, pin independiente, nonce aleatorio y expiración. Resultado criptográfico condicionado, no firma de revocación ni prueba de organización física. Faltan operadores, hardware/identidad, roles y recuperación real.
- F-16: modo Mainnet adicional de qbftproof, identidad y checkpoint aprobados externamente, dos snapshots, quorum criptográfico, rechazo de TESTNET y preservación de modo histórico. No acredita por sí solo autoridad histórica, origen de RPC ni independencia. Falta identidad operativa, evidencia de autoridad y snapshots reales.
- J-02: workspace privado de expedientes offline con identidad calculada de bytes, aliases separados, hashes, importación de revisión humana de criterio completo, no promoción automática de subpruebas; no concede PASS de gate. F-15 sigue bloqueado por segunda VPS Faucet y ensayo HA real.
- Pruebas focales de Go y Python, negativas y regresiones históricas, con fixtures sintéticos exclusivamente. Ver log de entrega; no evidencia de Mainnet real. Los instrumentos en scripts/impl26 no son código productivo del servicio.
- X.5 histórico 82% / 18%, Phase10 100% del alcance acordado. Mainnet 0/4 gates certificados; sin ponderación nueva aprobada. No confundir avance de herramientas con certificación.

# Mainnet — preparación técnica y uso — corte 6585

Complementa (no sustituye) docs/scavium_mainnet_readiness_6584.md. Sólo trabajar offline en entorno DEV privado, sin fondos ni claves privadas en el expediente. Ninguna herramienta activa Mainnet, cambia permisos ni publica.

## 1. Uso práctico de Wallet 26.5.9 (Windows PowerShell)

Si ya integraste el código en main y publicaste main, para la próxima release NUEVA autorizada, por ejemplo v0.2.5:

    git switch main
    git status
    git push origin main
    git tag -a v0.2.5 -m "SCAVIUM Wallet v0.2.5 TESTNET"
    git push origin v0.2.5

Antes del tag verificar que main contiene todos los cambios previstos, que no hay cambios locales y que el tag no existe local ni remotamente. Si el tag existe o main está divergente, parar. No ejecutar ahora sólo para probar. No mover v0.2.4 ni volver a editar manualmente version/msix_version. Ejemplo run #15: 0.2.5+3 y 0.2.5.3 (N=2+run_number-14); un run posterior puede usar otro N. El checkout temporal CI sincroniza ambas versiones para todos los builds/reports, no hace commit de pubspec. Manual workflow_dispatch conserva el canal candidato sin publicar. Una vez exitoso el push-run se verifica la prerelease TESTNET y cinco paquetes. Si falla, conservar tag y evidencia, no forzar. 26.5.10 no modifica esta automatización.

## 2. Expediente privado (Linux, opcional ahora)

En el checkout scavium-netgen, una vez, con un directorio nuevo (no existe):

    umask 077
    D="$HOME/scavium-mainnet-evidence"
    python3 -B scripts/impl26/mainnet_workspace_6585.py --workspace "$D" init
    python3 -B scripts/impl26/mainnet_workspace_6585.py --workspace "$D" status

El estado inicial BLOCKED (exit 2) es correcto; no es fallo de implementación. No subir expediente a Git. AWAITING_HUMAN_REVIEW (exit 3) tampoco es aprobación. INVALID exit 1. Sólo init/bind/pair/record devuelven 0 si se guardan, no si se certifica una red.

Cuando existan chain ID Mainnet aprobado y bytes reales de genesis, binario Faucet y manifiesto Wallet, usar bind con --chain-id, --genesis, --faucet y --wallet-manifest (rutas absolutas a archivos, no directorios; máximo 1 GiB cada uno). Se calculan SHA256 reales, no se admiten rebinding ni chain ID TESTNET. El usuario debe constatar que los tres artefactos son los autorizados; hash no prueba procedencia. Crear nuevo expediente para otra identidad. Ejemplo sintáctico de aliases (no evidencia):

    python3 -B scripts/impl26/mainnet_workspace_6585.py --workspace "$D" pair --group custodians --first custodio-a hardware-a admin-a --second custodio-b hardware-b admin-b

Para faucet_nodes se pasan dos campos por par: node, failure_domain; rpc_nodes: node, administration. En producción sólo registrar participantes reales, nunca ejemplos de este documento. No editar dossier manualmente; conservar original si hace falta iniciar otro. Un fallo de escritura puede dejar archivos huérfanos y bloquear la importación: preservar el expediente y revisar offline, no eliminar evidencia para obtener PASS.

Record sólo acepta metadata JSON de revisión humana existente con campos exactos schema=SCAVIUM_MAINNET_HUMAN_REVIEW_6585, criterion (ID del subcriterio del dossier), network=MAINNET, identity (objeto idéntico al dossier), result=PASS, human_reviewed=true, source_report_sha256 (SHA256 del informe original), reviewer_alias, review_scope=FULL_CRITERION_NOT_SUBPROOF. Ruta absoluta privada 0600. Requiere --criterion, --human-review y --confirm-reviewed. El original permanece fuera del expediente; se conserva copia privada del sobre de revisión y wrapper con digest. No reutilizar informes para otros criterios; no se autentica la declaración humana ni se abre el informe original. La salida de una subprueba no es este sobre. Sólo responsable autorizado puede emitir revisión completa bajo criterios 6584.

## 3. F-14 — ensayo criptográfico de dos custodios

Anchor privado JSON 0600: schema=SCAVIUM_MAINNET_CUSTODY_ANCHOR_6585, identity como dossier (chain_id numérico, genesis_sha256, faucet_sha256, wallet_manifest_sha256 en hex minúsculas), custodians una lista de exactamente dos objetos con alias, hardware, administration y public_key (Ed25519 pública, 32 bytes hex minúsculas). El responsable aprueba por canal independiente el SHA256 de los bytes del anchor; jamás derivar el pin de un archivo recibido no confiable y darlo por aprobado. No ingresar claves de revocación, claves wallet, claves privadas o contraseñas.

Con A ruta absoluta al anchor, PIN previamente aprobado, D directorio privado, ejecutar únicamente cuando exista ese anchor real de ensayo:

    go run ./scripts/impl26/custodyproof --prepare --anchor-file "$A" --anchor-sha256 "$PIN" > "$D/challenge.json"
    go run ./scripts/impl26/custodyproof --digest --anchor-file "$A" --anchor-sha256 "$PIN" --challenge-file "$D/challenge.json"

Cada custodio firma externamente con su clave dedicada Ed25519 el digest de 32 bytes **decodificado de hex**, no texto hex, no transacción, no otro esquema. Cada firma se entrega en JSON privado con schema=SCAVIUM_MAINNET_CUSTODY_SIGNATURE_6585, challenge_sha256 mostrado y signature (64 bytes hex minúsculas). No editar bytes del challenge; expira en máximo 24 horas. Guardar a.json/b.json en orden del anchor.

    go run ./scripts/impl26/custodyproof --verify --anchor-file "$A" --anchor-sha256 "$PIN" --challenge-file "$D/challenge.json" --signature-a "$D/a.json" --signature-b "$D/b.json"

DUAL_POSSESSION_VERIFIED sólo acredita dos claves declaradas, no custodia física ni roles, recuperación ni revocación; no autorización operativa y no registro automático. Revisión externa anti-replay, independencia, hardware, roles y ejercicio de recuperación siguen pendientes. No exigir Ed25519 para claves reales del protocolo: es ensayo separado; adecuar al hardware si no soporta este esquema.

## 4. F-16 — certificado QBFT condicional

Anchor JSON privado: schema=SCAVIUM_MAINNET_QBFT_ANCHOR_6585, identity idéntico al dossier, genesis_block_hash y checkpoint_hash (0x + 64 hex minúsculas), checkpoint_height positivo, validators lista de direcciones autorizadas para esa altura. Pin SHA256 independiente del anchor, no de snapshots no confiables. Cada snapshot privado 0600: schema=SCAVIUM_MAINNET_QBFT_SNAPSHOT_6585, identity, genesis_block_hash, rpc_label, administration, canonical_recheck_hash, rpc con chain_id numérico, validators y header JSON Ethereum original. Alias y administrador deben diferir, checkpoint y membership coincidir con anchor. Obtener estos datos por recolección aprobada en la red objetivo; el script no hace RPC.

    go run ./scripts/impl26/qbftproof --mainnet --anchor-file "$A" --anchor-sha256 "$PIN" --rpc-a "$D/rpc-a.json" --rpc-b "$D/rpc-b.json"

El resultado COMMIT_CERTIFICATE_VERIFIED sólo prueba firmas de quorum contra checkpoint/membership fijados independientemente; no demuestra que esa membresía sea históricamente válida, que los snapshots procedan de RPC distintos ni que la cadena declarada tenga ese genesis. Revisión de procedencia, identidad, finalidad y administración real pendiente. Modo TESTNET histórico, ancla y pruebas previas intactos.

## 5. Ruta crítica
Seguir F-14/F-16 con evidencia de operadores y red objetivo; F-15 diseño HA/fencing antes de segundo host real y ensayo controlado, J-02 después. No tocar TESTNET ni repetir integrales por esta entrega. No usar herramientas para aprobar Mainnet por sí solas.
