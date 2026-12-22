# Mainnet — instrumentos de evidencia, corte 6588

Complementa 6584–6587. Ningún comando obligatorio para aplicar el corte salvo sellos. No iniciar operaciones económicas ni cambiar roles, nodos o distribución.

## F-16 captura opcional (sólo red objetivo aprobada)
Mantener anchor QBFT 6585 y pin revisado por canal independiente. Crear archivo JSON privado schema SCAVIUM_MAINNET_RPC_CAPTURE_6588 con identity idéntica al anchor, anchor_sha256 igual al pin; rpc lista de exactamente dos objetos con url HTTPS de origen (sin credenciales, path o parámetros), label y administration distintos. Revisar la configuración fuera de la herramienta y conservar su SHA-256. El parent del destino debe existir, pertenecer al operador y ser 0700, destino nuevo absoluto. En DEV, cuando existan datos reales y autorización de lecturas:

    go run ./scripts/impl26/qbftproof --capture-mainnet-window --anchor-file "$A" --anchor-sha256 "$PIN" --rpc-config "$C" --rpc-config-sha256 "$CPIN" --blocks 2 --output-dir "$D/new" --confirm-read-only

Resultado READ_ONLY_CAPTURE_VERIFIED; window-a.json y window-b.json reutilizables con --mainnet-window 6586, capture.json registra alcance y pin. No seguir si falla. No certificar finalidad operacional de una red desconocida, identidad administrativa o checkpoint histórico por las etiquetas; obtener validación externa. Lectura no atómica, no sustituye evidencia histórica. Si RPC no expone método QBFT, no debilitar verificación.

## F-14 cotejo retrospectivo opcional
Realizar procedimientos 6585/6586 con custodios reales y recuperación supervisada, registrar externamente SHA de cada recibo original al momento de cada ensayo; conservar desafíos originales (bytes), firmas a y b y recibo. En carpeta privada absoluta E colocar before-challenge.json, before-a.json, before-b.json, before-receipt.json y nombres equivalentes after-*.json. Ambas muestras deben corresponder al mismo anchor, nonces distintos y emisión posterior al consumo anterior. No copiar material privado de firma. Con pins externos P1/P2:

    go run ./scripts/impl26/custodyproof --verify-recovery --anchor-file "$A" --anchor-sha256 "$PIN" --evidence-dir "$E" --before-receipt-sha256 "$P1" --after-receipt-sha256 "$P2"

BEFORE_AFTER_POSSESSION_VERIFIED no implica que la recuperación física o revocación haya sucedido; guardar acta y evidencia independiente.

## J-02 cotejo de originales y artefactos
Con dossier y fuentes 6585/6586, disponer de artefactos exactos que se vincularon (rutas absolutas):
    python3 -B scripts/impl26/audit_mainnet_artifacts_6588.py --workspace "$D" --sources "$S" --genesis "$G" --faucet "$F" --wallet-manifest "$W"
INVALID exit 1, BLOCKED exit 2, ARTIFACTS_AND_SOURCES_MATCH_AWAITING_REVIEW exit 3. No salida de autorización. Mantener artefactos inmutables durante operación; lock coopera con workspace, no bloquea cambios de terceros en las fuentes.

## Bloqueantes y diferibles
Se conserva clasificación detallada 6587, sin convertir excepciones TESTNET en aceptación Mainnet. F-14 custodios/roles/recuperación y revisión real; F-16 anchor histórico, red y fuentes independientes + finalidad; F-15 segunda VPS/arquitectura de autoridad consistente/fencing distribuido; J-02 economía, confianza aplicable y revisión/decisión; F-08 skip nginx y F-09 race no certificados fuera de excepción TESTNET. F-13/J-09 aceptación de recuperación según gate. No pedir integrales durante desarrollo ni repetir flujos live aceptados. iOS, confianza pública MSIX, mantenimiento de CI/SDK, Linux y demás diferidos según registro. No reabrir Phase10.
