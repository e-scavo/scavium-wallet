# Step 10.26.5.7 — post cierre Phase10

# Evidencia coordinada — Faucet 6582 / Wallet 26.5.7 — 20/12/2026

## 1. Bases completas y reconciliación exacta
- Faucet: scavium-netgen-phaseX.impl26.iter6581.implementado.zip SHA256 6dda44142eb8763e282edc51b568335b5fa92fa150e46d7334b9fc15643c9879.
- Wallet: scavium-wallet-impl26.5.6.implementado.zip SHA256 e0ce0d713b8a5d8000f2595d2f32dc7b90b35fe374ddbb7587578f6a7c7b8e88.
- En el ZIP Faucet recibido, docs/scavium_coordination_register.md SHA256 57a2f834b63fc9049e79009aa674462bb53664f159f1c5b4cd28cbe140e6c19c es r2 (no EOL); docs/scavium_testnet_community_gate.md SHA256 d615766cee59e94616d6cff2ad554618b0133c994ca412901a548160b9352c4c está desactualizado. En docs/scavium-faucet/ existen las copias exactas selladas r5, gate 6581 y evidencias 6579, 6580, 6581. Los tres archivos de evidencia no estaban en sus rutas requeridas docs/. Comprobadas las cinco coincidencias contra el replay sellado 6581; restauradas primero las rutas y verificador 6581 estricto PASS. No se altera ni borra ninguna copia desplazada; las rutas normativas son exclusivamente docs/.
- Se guardan preimágenes reales de los dos archivos activos y preimágenes canónicas selladas 6581 separadas. Wallet: 985 archivos, única diferencia respecto de replay 6581: EOL de tool/verify_msix_release_26_5_5.ps1; verificación normal con equivalencia EOL PASS, modo estricto histórico no pasa ese archivo. No cambiarlo. Contrato congelado 6572 r2 idéntico.
- IMPORTANTE: las seis rutas compartidas de este corte van en scavium-netgen/docs/ (NO en scavium-netgen/docs/scavium-faucet/). Copiar el registro, gate y evidencias en ubicación indicada al aplicar; mantener carpetas del ZIP. El verificador nunca reescribe archivos.

## 2. CI manual Wallet — evidencia del operador
Captura image(20261220-224611).webp SHA256 e4fcba797040abf56953dcc55516bcb7f970ad626f7480f91da96c7c66322c1b; run [50689521924](https://github.com/e-scavo/scavium-wallet/actions/runs/50689521924), commit corto 2ba525e, main, workflow_dispatch, Success 8m47s. Cinco jobs verdes: validate 43s, Android 7m3s, Windows 4m39s, Linux 2m44s, candidato 35s. Publicación omitida (correcto). Cuatro artefactos, seis annotations de deprecación Node20/setup-java; sin cambios en acciones ni ocultamiento de warnings.
- Candidato scavium-wallet-verified-draft-candidate 128 MB; SHA256 mostrado 1e9d8b91f8553f7a6555eae281b389bdb91021e916ff4dceab9ebafa67e43f95. Descarga no recibida; no se validan sus bytes localmente.
- Workflow 26.5.6 de base exige preflight keystore, validadores APK/AAB y SignTool/AuthentiCode antes del upload; resultado verde demuestra éxito del job según captura, no validación independiente de certificado, instalación ni confianza pública. No reejecutar CI manual por este corte.
- Se conserva versión 0.2.3+2, tags históricos, workflow, firma, manifiesto schema4 y publicación automática de nuevo tag autorizado. La primera publicación live permanece sin ejecutar. No publicar ni crear tag en este corte; cuando F-11 se apruebe, preparar versión nueva compatible con tag (v0.2.3 existente, no reutilizar/no force) y verificar CI de ese tag.

## 3. Próximo paso exacto del operador (sin nuevas transacciones)
Descargar el candidato de este run, dar nombre distinto al ZIP viejo y ejecutar en PowerShell desde Wallet:

    $zip = "$env:USERPROFILE\Downloads\scavium-wallet-verified-draft-candidate-26.5.6.zip"
    python -B tool/verify_community_candidate_26_5_7.py "$zip"
    if ($LASTEXITCODE -ne 0) { throw "Candidate integrity verification failed" }

El verificador fija SHA del ZIP y versión, exige exactamente 12 miembros (sin duplicados, rutas extra ni symlinks), extrae en temporal y valida schema4 y reportes. No instala ni publica. Si no coincide no cambiar digest; revisar run y archivo. Luego smoke APK exacto en dispositivo/instalación de prueba sin borrar datos: unlock/reinicio, TESTNET, catálogo y saldo, revisar/cancelar envío. AAB no instala directamente; MSIX sólo con confianza en certificado original por política del destino. Si se propone excluir un canal, decisión explícita y alcance anotado. No pedir nuevas transferencias ni recompilar por documentación. Linux y Web historial aceptado, no extrapolar a soporte no probado.

## 4. J-09 — recuperación y soporte
- Faucet: 10 pruebas del restaurador 6556 ejecutadas con SQLite de fixture: copia aislada, integridad, foreign keys, rollback, negativas de permisos/enlaces/sidecars/errores. Conservar evidencia C-09 histórica. No aplicar el ensayo first-install a DB live. Operador: confirmar existencia de backup consistente, hash registrado privadamente, ubicación segura, identidad/versionado y procedimiento de restore aislado y rollback (no revertir pagos). Si hace falta prueba nueva, usar sólo un backup offline autorizado, nunca DB activa. No compartir DB, hashes privados si sensibles, rutas de custodia o credenciales.
- Wallet: pruebas focales de payload, mensajes sanitizados y restore/PIN sobre fixture: 11 PASS (ver log del corte). Operador: confirmar backup cifrado de fixture, restore en perfil aislado, misma dirección y acceso tras lock/reinicio, sin usar ni reemplazar instalación principal. Registrar sólo PASS/FAIL y versión; nunca compartir backup, seed, PIN o claves.
- Canal/cupos, soporte y regla de detención P0/P1 deben ser designados por operador; guía de testers continúa en borrador hasta F-11.

## 5. Acta de situación F-11 (NO APROBADA)
| Gate | Estado / evidencia nueva | Restante |
|---|---|---|
| F-01..05/F-07 | Evidencia parcial anterior conservada | Referencias de criterios no observados; no repetir mutaciones aceptadas |
| F-06 | DIFERIDO autorizado TESTNET | No certificación de recarga real adicional |
| F-08 | INCOMPLETE 4627/4628 PASS, 1 skip nginx | Nginx en PATH DEV y prueba focal exacta; no declarar integral PASS por prueba adicional |
| F-09 | FAIL 2548/4628 PASS, 2079 incompletas, 1 skip; sin test individual fallido reportado | Extraer diagnóstico de logs ya existentes; no afirmar causa ni reiniciar suite ahora |
| F-10 | CLOSED histórico 6576 | Identidad vigente de despliegue y alcance F-20 |
| W-16/17 | CI PASS, evidencia parcial | Candidato exacto, smoke y confianza por canal o exclusión explícita |
| W-18 | Manual PASS, publicación omitida | Tag nuevo autorizado sólo tras acta; no prueba de publicación live |
| J-09 | Pruebas fixture PASS; evidencia parcial | Confirmación operativa descrita arriba |
| F-11 | NO APROBADA | Decisión, criterios preservados, responsable, ventana/cupos, canal y ninguna P0/P1 abierta |
No repetir generales por este corte. Para diagnosticar F-09, basta salida sanitizada de los resultados de paquetes no PASS de summary.json y líneas de timeout/race/panic de test.jsonl previamente guardado. No asumir migrations ni modificar tests para silenciar. F-08/09 siguen con criterios estrictos; cualquier excepción adicional TESTNET requiere decisión explícita y registrada, nunca PASS ficticio. Punto 5 se prepara en paralelo al piloto autorizado sin habilitar Mainnet.
