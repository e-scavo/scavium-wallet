# Acta coordinada — Faucet 6588 / Wallet 26.5.13 — 22/12/2026

## Bases y alcance
Operador reportó PASS Faucet 6587 (34 entradas) y Wallet 26.5.12 (17 entradas). Wallet ZIP completo SHA256 9287825ced4283328df172e49703308be45573ef26169336d76228866413cb54. Faucet completo 6587 no disponible en este turno; base reconstruida del ZIP completo 6586 SHA256 123164ed247d27a9ee8a1b13b126d18d329bee1281818a51a0dc6cbe80605309 más incremental coordinado 6587 SHA256 a25edc28286578887e3f6fa83d6dd5b7286cf0088a2c866bbb6b9ad67a8d0b44, con sellos y paridad verificados. No se afirma identidad de archivos externos al sello respecto de la copia local del operador. `--base-zip` de Faucet comprueba el incremental anterior, no un supuesto ZIP completo.

## Implementación real
- F-16: captura opt-in HTTPS de dos orígenes y administraciones declaradas, configuración y anchor con pins externos. Sólo tres métodos de lectura; sin proxy, redirects ni bypass TLS. Comprueba chainId y hash de genesis declarados, captura 2–32 alturas desde checkpoint, reconsulta ambos extremos y cada header y membership, verifica firmas QBFT y continuidad vía instrumento 6586. Destino nuevo privado, sin sobreescritura. No prueba independencia administrativa/física ni autenticidad histórica del anchor.
- F-14: auditoría retrospectiva de dos recibos de consumo 6586 con SHA independientes, identidad, desafío, dos firmas Ed25519 por muestra, instante y secuencia no repetida. No consume nuevamente, no toca claves, no ejecuta revocación ni verifica recuperación física. Requiere testigo externo que apruebe los pins de recibos.
- J-02: coteja bytes de genesis, binario Faucet y manifiesto Wallet contra identidad del dossier y fuentes originales bajo el mismo lock cooperativo. No certifica contenido semántico ni autoridad; no modifica el expediente.
- F-15: se conserva código de frontera local 6587. No convertir ensayo local en certificación distribuida.

## Evidencias y límites
Pruebas Go focalizadas con fixtures criptográficos, TLS local y negativas; pruebas Python de bytes alterados, enlaces y fuentes. La primera corrida F-16 encontró test de ruta incorrecto (normalización por Path Join), corregido y vuelta a probar; se reforzó reconsulta de header y permisos de salida. Log externo incluye resultados y toolchain real. Sin acceso a los RPC Mainnet, custodios, hardware ni binarios operativos objetivo; sin pruebas integrales, sin cambios de contratos, app, firmas de Wallet, workflows, tags ni despliegue. Wallet sólo continuidad documental. Mainnet 0/4 gates certificados. X.5 82/18 histórico y Phase10 100% alcance cerrado; no recalcular sin denominador. 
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
## Corte 26.5.13 — 22/12/2026
Sólo documentación coordinada con 6588. Copiar raíz scavium-wallet.
```powershell
python -B tool/verify_delivery_26_5_13.py
```
No recompilar, ni publicar, ni crear tag por este corte. F-14 cotejo criptográfico antes/después, F-16 capturador RPC de sólo lectura, J-02 cotejo de identidad y originales; no aceptación real. F-15 conserva frontera local 6587. Piloto TESTNET y Phase10 sin reapertura.
