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
