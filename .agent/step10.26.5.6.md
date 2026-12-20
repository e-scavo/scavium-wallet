# 26.5.6 — corrección de verificadores de firma CI (post cierre Phase10)

# Evidencia coordinada — Faucet 6581 / Wallet 26.5.6 — 20/12/2026

## Base, alcance y contrato
Wallet ZIP completo aportado `scavium-wallet-impl26.5.5.implementado.zip` SHA256 1687742f2f0e0da31531fa50830a3c10ec4b6112e04712f17525ac520314c8a0; verificador previo estricto PASS. Faucet no se recibió ZIP completo nuevo; reconstrucción exacta 6580 anterior SHA del incremental coordinado b89a4a3197609ebd81160ba8dc71a7186723831b0d520cc518d4fe2a00d59e1c, sellos verificados offline. Operador 6580: Faucet FAIL digest activo registro, otras entradas anteriores al registro PASS; no SHA de archivo fallido, no inferir LF ni versión. Wallet 28/28 y sellos antiguos PASS. El r5 se entrega idéntico y el verificador exige hash (sólo equivalencia CRLF permitida por protocolo existente). No tocar manifiestos previos. Preservar preimagen canónica 6580 aunque archivo local desconocido difiera.
Restituir títulos/orden de comandos, roadmap, index, auditoría acumulativa, Phase10, release y gate: bloques 6579/6580 anexados cronológicamente, no eliminados. Prompts de entrada conservan histórico y leen primero corte vigente. Se incorporan controles de prefijos y orden; el contrato 6572 r2 no cambia.
Faucet sin cambios runtime; Wallet Phase10 cerrada. F-11 no aprobada. No tag, publicación, deploy, transacciones ni generales normal/race.

## Evidencia CI real del operador
GitHub Actions Release #12 workflow_dispatch, main b720004, run 50687143668. Logs reportados (sha de archivos de texto originales):
- Android: 02b23d748828180d9ac12034ca30b781b657fd0ce61663d00b64438ec9e4673c. AAB 51MB y APK 67.1MB construidos. verify_android_release_26_5_5.py ValueError APK signature or signer mismatch; apksigner exit 0 implícito por llegar al parser, pero stdout no registrado: no se conoce causa exacta ni huella CI. No cambiar pin ni considerar PASS.
- Windows: 8c8c44bff28503bcea7b5930552c0bb081e91a4cc836be296706a015da30a62d. EXE/MSIX generados; verificador timeout 3m sin diagnóstico interno. Posible UI de Root CurrentUser o comprobación de cadena/red; no causalidad demostrada. No inferir firma válida ni confianza pública.
- Linux/candidato de este run: no salida final aportada; no recertificar. W-16/17/18 pendientes.

## Correcciones Wallet 26.5.6
- Preflight Java usa carga Properties y alias/keystore/key password equivalentes al Gradle existente; sólo imprime fingerprint público, falla si no coincide con pin histórico. No modificar secretos, keystore ni params build.
- APK: API ApkVerifier de SDK apksigner.jar (selección por versión numérica); verificación criptográfica, único certificado, pin anterior SHA256, vigencia y no rotación. No depender de salida CLI; no aceptar certificado nuevo. AAB mantiene verificación JarFile de cada payload y pin. Falla si falta SDK o verificación.
- MSIX: extraer hoja pública del PFX restaurado antes de build, validar huella histórica. Certutil -f con store Root LocalMachine exclusivamente GitHub-hosted CI efímero evita aprobación interactiva de Root CurrentUser; no toca equipo de usuario. SignTool /pa /v obligatorio y Authenticode Valid + huella real. Fases logueadas; limpieza finally y always antes del upload; nunca elimina confianza preexistente. 6 min límite del paso, no se acepta timeout. No confianza pública ni certificación nueva.
- Mantener build flags, workflow_dispatch sin publicación, tag-only job y matriz schema4 intactos, no cambiar versiones, runners, pubspec ni releases históricas.
- Pruebas focales locales: Java real con fixture PKCS12 y AAB/JAR firmado mediante jarsigner, rechazo pin distinto/password erróneo/JAR alterado o unsigned. No Android SDK real ni Windows/SignTool disponibles localmente: comprobación APK SDK y Windows real queda para CI; no afirmar PASS externo derivado de mocks.

## Siguiente ronda
1. Copiar raíces como siempre. Confirmar SHA r5 en los dos repos y ejecutar verificadores nuevos; si falla, comprobar archivo contra SHA comunicado, no modificar manifiesto. Commit/push main sólo tras revisión.
2. GitHub Actions Release manual main. Si Android preflight muestra fingerprint distinto, detener antes de compilar: comprobar secret existente y cert original, no rotar ni cambiar pin sin autorización. Si falla SDK, conservar nueva salida. MSIX: recoger último mensaje de etapa, no desactivar firma. Job publicación debe quedar SKIPPED.
3. Descargar candidato nuevo, verificar SHA, firmas y smoke no destructivo; resolver J-09 y alcance F-11 conforme acta previa. No repetir operaciones aceptadas. F-08 INCOMPLETE, F-09 FAIL, F-10 PASS histórico; no alterar estados ni declarar externa aprobación.
4. X.5 82%/18% histórico; Wallet 100% alcance funcional de Phase10 cerrado. Sin nueva ponderación ni certificación CI.
