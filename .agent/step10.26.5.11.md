# Acta coordinada — Faucet 6586 / Wallet 26.5.11 — 21/12/2026

## Bases
ZIP completo Faucet 6585 SHA256 9fe98d880940a0f88e5d9f9e25a010d83b6df96bb095ae1bc732c59de8ccde49; ZIP completo Wallet 26.5.10 SHA256 1ac16569b730eac2d278a24070fd2780a9e03367f3701d30e5d8df4b77104d31. Operador PASS 37/17; reproducción interna de ambos manifiestos y documentos compartidos. El corte no toca código productivo, contrato 6572 r2, dependencias, workflow o publicación Wallet. Wallet sólo recibe continuidad documental necesaria para registro maestro idéntico.

## Implementación real
- F-14: modo consume del verificador custodyproof, recibo privado de uso único por pin+nonce, reserva exclusiva resistente a carreras y fsync del archivo/directorio, con rechazo de prueba inválida y de replay local. Mantener el mismo directorio privado; no hay protección contra eliminación/restauración externa del registro ni coordinación distribuida. No es autorización ni rotación real. Se probaron regresiones del CLI approver-rollover existente.
- F-16: modo mainnet-window verifica 2..32 bloques contiguos, dos vistas, identidad/pin del checkpoint, quorums independientes por altura, enlace padre, cronología, membership fijo sin votos, detección de bifurcación y recheck de punta. No acredita procedencia de RPC, autoridad histórica ni finalidad operacional real; no aplica a rotaciones de membership o selección por contrato. Modo histórico intacto.
- F-15: ensayo ejecutable de witness SQLite local sintético: CAS monotónico de epoch y propietario, operación idempotente, caída real de subprocess antes de commit, takeover, rechazo del escritor antiguo incluso al retornar propietario, integridad final. No integrado en sender ni replicación real: el fencing del efecto externo (RPC/pago) requiere mecanismo autorizado y segunda VPS. Nunca usar DB de producción.
- J-02: cotejo offline de bytes originales de informes contra hashes declarados en la revisión privada 6585 y wrapper previo, rechazo de fuente modificada/reutilizada y enlaces, faltantes explícitos. No certifica contenido, identidad del revisor ni autenticidad externa.
- Ciclos internos: pruebas Go/Python focalizadas, negativas de replay/concurrencia/quorum/fork/alteraciones, regresiones previas, auditoría de delta y reproducción sobre bases completas. Log externo incluye resultados. No integrales, no operación real, no publicación. F-14/F-16/J-02 pendientes de evidencia real; F-15 bloqueado para aceptación distribuida.
- X.5 histórico 82/18, Phase10 100% alcance cerrado, 0/4 gates Mainnet certificados; ninguna ponderación nueva aprobada. Piloto TESTNET y diferidos conservados.

# Mainnet — instrumentos operativos offline corte 6586
Complementa 6584/6585. No iniciar despliegue. Los comandos son opcionales para un ensayo autorizado, no requisitos para aplicar el corte.

## F-14 uso único local
Con anchor, pin, desafío y firmas del procedimiento 6585 (rutas absolutas privadas), crear un directorio dedicado 0700 una sola vez. Mantener el mismo registro para todas las verificaciones, no borrarlo ni restaurarlo a una versión anterior.

    go run ./scripts/impl26/custodyproof --consume --anchor-file "$A" --anchor-sha256 "$PIN" --challenge-file "$D/challenge.json" --signature-a "$D/a.json" --signature-b "$D/b.json" --receipt-directory "$R"

El recibo SCAVIUM_MAINNET_CUSTODY_RECEIPT_6586 vincula identidad, pin, SHA desafío, instante y resultado, con todos los flags de autorización falsos. Si falla después de reservar archivo, preservar y revisar; no eliminar para reintentar. El modo verify anterior sólo comprueba firmas y no consume. No hacer pasar prueba por autorización real. Falta promoción/revocación autorizada, recuperación de roles/hardware e independencia comprobada con custodios reales.

## F-16 ventana QBFT
Usar exactamente el anchor aprobado 6585. Para cada RPC, JSON privado schema=SCAVIUM_MAINNET_QBFT_WINDOW_6586, identity, genesis_block_hash, rpc_label, administration, blocks (2..32 objetos endpoint con chain_id, validators, header JSON Ethereum original), recheck_hash (punta canónica reconsultada). Primera altura y hash coinciden con checkpoint; restantes deben ser consecutivas; sin cambios de validadores ni votos. Las fuentes y recheck son declaraciones a contrastar externamente.

    go run ./scripts/impl26/qbftproof --mainnet-window --anchor-file "$A" --anchor-sha256 "$PIN" --rpc-a "$D/window-a.json" --rpc-b "$D/window-b.json"

CONTIGUOUS_COMMIT_WINDOW_VERIFIED acredita los certificados contra membership fijado y continuidad, no autenticidad de cadena histórica ni independencia física. No reemplaza una prueba de finalidad operacional y reconsulta real.

## F-15 laboratorio local
    python3 -B scripts/impl26/rehearse_fencing_6586.py

No recibe ruta de DB de producción; crea y elimina DB temporal. LOCAL_FENCING_FIXTURE_VERIFIED sólo significa que el modelo de witness local excluye escritores obsoletos y evita duplicados en su propia transacción. No simula particiones de red ni hace broadcast. La arquitectura real debe garantizar que toda mutación y efecto externo del sender está cercado por autoridad consistente, no por una copia SQLite independiente; requiere decisión de topología, segundo host, replicación, recuperación y reconciliación.

## J-02 expediente
En la carpeta privada de fuentes 0700, colocar cada informe original previamente revisado, con nombre exacto de criterio seguido de .report y modo 0600. No subir a Git. El auditor no imprime contenido ni el path; comprueba el SHA declarado en revisión humana 6585 y el vínculo del sobre con wrapper.

    python3 -B scripts/impl26/audit_mainnet_sources_6586.py --workspace "$D" --sources "$S"

BLOCKED exit 2 si faltan fuentes/criterios; INVALID exit 1 si evidencia incoherente; SOURCE_BYTES_MATCH_AWAITING_REVIEW exit 3 si todos los bytes coinciden y intake completo. No hay PASS de gate ni salida 0 de certificación. Revisar originales y autoridad por canal independiente.

## Próxima tarea
Preparar evidencia real F-14 (custodios, roles y recuperación), F-16 (identidad, autoridad, RPC y finalidad). F-15 definir arquitectura de fencing de efectos externos antes de probar segundo host. J-02 integrar economía, normal/race diferidas, trust y decisión humana en red objetivo. No repetir pruebas generales TESTNET.
