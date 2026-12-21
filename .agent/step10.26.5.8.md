# Step 10.26.5.8 — piloto TESTNET, Phase 10 cerrada

# Evidencia coordinada — Faucet 6583 / Wallet 26.5.8 — 21/12/2026

## 1. Bases y contrato

- Faucet ZIP completo 6582 SHA256 bf0d4bc4ec612ead1748d1a7b3a1cd0177ca54c7d509020224f93f76a472a09e. Operador PASS 31/31; reproducido local estricto y cadena histórica.
- Wallet ZIP completo 26.5.7 SHA256 feee2db91a115a34e0123f7679a47b6acee0fd9f7a43720ce58d5b0e0e2746cf. Operador PASS 18/18. El archivo comprimido recibido omite tool/test_community_candidate_26_5_7.py, tool/verify_community_candidate_26_5_7.py y tool/verify_delivery_26_5_7.py. Sus bytes recuperados del incremental original coinciden con el manifiesto 26.5.7; verificador previo PASS normal. Las tres rutas se incluyen en el delta para reproducibilidad, sin cambiar sus bytes. Si ya están en el checkout, deben ser iguales.
- Contrato 6572 r2 intacto, documentos compartidos en docs/, registro r7 idéntico; conservar todos los preimages, orden y sellos históricos. No cambiar binarios, código runtime, API, workflow, firmas, versión 0.2.3+2 ni tags. No ejecutar mutación económica, deploy ni publicación.

## 2. Decisiones de operador y límites de certificación

El operador autoriza expresamente diferir F-09 (evidencia original race no aportada) y comprobación independiente del ZIP candidato CI run 50689521924, no bloqueantes para TESTNET. F-09 conserva resultado histórico **FAIL**, 2548/4628 PASS, 2079 incompletas, un skip, 2082 problemas; diagnóstico y cierre integral retenidos para después, no PASS. CI ya PASS 5/5, publicación omitida. No se descargó ni instaló ese ZIP; sus bytes, smoke del instalador y confianza pública no certificados. No se desactivan verificaciones obligatorias en GitHub ni se aprueba una excepción Mainnet.

F-08, autorización del primer canal comunitario y confirmación J-09 se consultaron separadamente; no inferir aceptación por silencio.

## 3. Implementaciones y pruebas reales

- Faucet: 7 pruebas Go normales y las mismas 7 con race, sin skips, en Go 1.23.2 Linux amd64 offline (go.mod 1.23.2), no equivalen a suite operador Go 1.24.13. Flujos CAS, replay de invitación y allowlist, rollback audit, ownership, lifecycle y hold. Prueba focal adicional de roles y owner browser de 6574 PASS. No nueva operación live.
- J-09: nuevo rehearse_rc_snapshot_6583.py restaura offline sólo una copia privada a temporal, coteja SHA registrado, 118 marcadores de migración vigentes y 16 tablas críticas, integrity_check/FK, escritura rollback y conservación de origen. Rechaza live dir, links, sidecars, permisos, hash/marcadores incoherentes; no imprime filas/IDs ni accede SQLite al original. No prueba solvencia, backup real ni restore de VPS. 11 negativas/positivas focales PASS; ensayo adicional usando SQLite de fixture creado con Open/Migrate/Close reales del código Go PASS (118/118, 16 tablas). Fuente Go temporal eliminada, no incluye DB ni cambia tests históricos.
- Wallet: nuevo prepare_community_candidate_26_5_8.py verifica una copia privada estable del ZIP fijado por el verificador 26.5.7, extrae sólo a directorio nuevo y revalida matriz y digests. Permite conservar paquetes para smoke después sin reextraer manualmente; no instala ni autoriza release. 13 pruebas de fixture PASS (8 anteriores + 5 nuevas), negativas hash, inventario, traversal, tamper, destino existente, sin red. La comprobación de bytes reales queda diferida. Workflow y guard de firmas intactos.
- Regresión Wallet: 12 pruebas de publicación simulada y 11 de firmas PASS, sin GitHub real, más 13 de candidato; Faucet 10 pruebas históricas de restore PASS tras corregir invocation (primera llamada directa falló por import de scripts; repetir con python -B -m unittest, sin cambiar test), 11 nuevas PASS.
- Las integrales no se reejecutaron. Nginx no está en PATH del entorno interno, prueba real F-08 pendiente o excepción según decisión explícita. No cambiar tests ni tiempos para fabricar PASS.
- Logs externos de entrega contienen resultados y comandos; los sellos son integridad documental, no runtime.

## 4. Acta F-11 — criterios y alcance

| ID | Resultado vigente / disposición |
|---|---|
| F-01..05/F-07 | Evidencia funcional operador anterior + focales locales adicionales PASS; criterios live no observados permanecen como tales, sin repetir operaciones ya aceptadas |
| F-06 | DIFERIDO autorizado TESTNET; recarga adicional no certificada |
| F-08 | Integral normal INCOMPLETE (4627/4628; nginx omitido); excepción todavía no confirmada; prueba focal pendiente |
| F-09 | Histórico FAIL, DIFERIDO no bloqueante TESTNET por decisión expresa, no certificado |
| F-10 | CLOSED histórico 17 binarios y canonicality, sin atribución a nuevo despliegue |
| W-16/17 | CI PASS; verificación independiente candidato y smoke instaladores diferidos/no bloqueantes, no confianza pública |
| W-18 | Automatización implementada, manual CI PASS y publicación omitida; publicación real pendiente de autorización expresa de nuevo tag/version |
| J-09 | Restauración aislada fixture PASS local, confirmación operativa todavía no recibida |
| F-11 | NO APROBADA todavía; autorización del canal y preflight operativo pendientes |

No autorización Mainnet ni tag real por este corte. P0/P1 reales abiertos conservan carácter bloqueante; diferir evidencia no permite ocultar una regresión. Propuesta de acceso restringido Web TESTNET, ya aceptada históricamente; no abrir acceso externo hasta decisión expresa y confirmar identidad actual, respaldo, ventana/cupos, soporte y ausencia de P0/P1. Instaladores y publicación de tags quedan fuera de ese primer alcance provisional.

## 5. Próximo paso operativo, no repetir pruebas generales

- Si se decide comprobar F-08 posteriormente: en DEV con nginx instalado, ejecutar exclusivamente `go test -count=1 -timeout=180s ./cmd/scavium-faucet/internal/httpapi -run '^TestPX51Nginx5533RealSingleHopAndAdminRoles$' -v`; exigir prueba ejecutada PASS, no SKIP. No declara integral anterior PASS.
- Recuperación J-09 cuando corresponda: ejecutar en DEV sobre backup **ya existente** y aislado, carpeta privada, SHA anotado privadamente al producirlo: `python3 -B scripts/impl26/rehearse_rc_snapshot_6583.py --offline-snapshot /ruta/privada/copia.sqlite --expected-sha256 HASH_REGISTRADO`. No usar DB activa, no compartir DB/backup. Si snapshot de esquema anterior no cumple inventario, no migrar aquí: conservar y revisar. Wallet: backup cifrado y restore aislado con fixture, misma dirección y acceso luego de lock/reinicio; nunca copiar seed/PIN/backup privado.
- Candidato diferido: en equipo Wallet, si más adelante se dispone del candidato exacto descargado de GitHub Actions run 50689521924, ejecutar `python -B tool/prepare_community_candidate_26_5_8.py RUTA_ZIP --output CARPETA_NUEVA`. No recompilar por esta tarea. Output PASS sólo integridad; firma/trust/instalación independientes según canal.
- Soporte del piloto: guía `docs/scavium_testnet_tester_guide.md`, recursos exclusivamente TESTNET, cupos/ventana definidos por operador, sin claves reales ni dinero real; ante P0/P1 detener piloto, preservar pruebas no sensibles, no reintentar pagos inciertos. El piloto no implica habilitar distribución de fixture.
- Punto 5: preparar J-02/F-14..16 y backlog conforme registro durante pilotaje autorizado, sin activar Mainnet.

X.5 82%/18% histórico (sin nueva ponderación); Wallet Phase10 100% alcance cerrado; no reabrir. Estado de piloto y de publicación no se confunden con porcentaje de implementación.
