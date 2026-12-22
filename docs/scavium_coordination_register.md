# SCAVIUM — Registro maestro coordinado de continuidad
Revisión 12 — 22/12/2026 — Faucet Impl26/6588 y Wallet 26.5.13 (sólo documentación Wallet). Copia idéntica en ambos repositorios. Phase10 cerrada; piloto TESTNET y preparación Mainnet conservados.

## 1. Fuente de verdad y control de alcance

| Repositorio | Base completa recibida | SHA256 |
|---|---|---|
| Faucet | scavium-netgen-phaseX.impl26.iter6575.implementado.zip | 2a8093197f527bd8a9272b31e000de82e9f4ce69b03957aab1965ecdb22a9dc9 |
| Wallet | scavium-wallet-impl26.5.2.implementado.zip | 39f8bea2c3ffe8fdeac351d0cc756a36290fa04886cd12eca0aae07f1a8585dd |

Contrato congelado 6572 r2, SHA256 9e292cfa66df0207ecba84963f674a98275126c023fac66905d2a7119b7df973. TESTNET chain 1987374788 (0x7674eec4), R01/R02 HTTPS, Faucet HTTPS y Wallet Web HTTPS ya autorizada. Wallet 0.2.3+2 / MSIX 0.2.3.2; SDK Flutter 3.41.5/Dart 3.11.3. No autorizar cambios de URL/origin, seguridad, versiones, tags, claves o infraestructura por esta acta. El operador confirma commit Wallet a main; no se verificó Git remoto de ninguno. Los ZIP son fuente de verdad del código; este registro coordina estado, no reemplaza contratos, hechos históricos ni manifiestos. Si hay discrepancia, conservar evidencia, registrar conflicto y resolver con operador antes de cambiar estado.

**Regla de precedencia:** las evidencias fechadas posteriores superseden exclusivamente el estado probado, no las condiciones ni las excepciones de los documentos anteriores. No ejecutar prompts/commands viejos como tareas actuales. No reescribir auditorías ni regenerar hashes históricos. El RC de Wallet y el RC conjunto no son equivalentes. PhaseX es carril permanente, no un proyecto con denominador infinito.

### Base del corte coordinado 6579 / 26.5.4
- Faucet: reconstrucción exacta del ZIP completo 6577 (SHA256 bb75c45180a161a39254a891656336670fd54a2ec75d1e930834af6eb6aacb7c) + incremental 6578 (SHA256 a3dad6858455ae82b8171c04a26a5a0c9927a9b35559b277872878260834a9c1). Operador confirmó verificador 6578 23/23; no se recibió ZIP completo posterior a 6578. No se afirma identidad de cambios locales no entregados.
- Wallet: ZIP completo 26.5.3 SHA256 296d5e4cae1ced75e777763a008aa61182486daf59f5766e6c1b9aa3e1e5fc9f.
- Evidencia nueva y siguiente sesión: `docs/scavium_testnet_rc_evidence_6579.md` en ambos repositorios; precede a instrucciones históricas de repetición. Verificadores previos y contrato congelado conservados. 

### Base del corte 6580 / 26.5.5
Reconstrucción acumulada 6579 / 26.5.4 desde incremental coordinado SHA256 56d2fbb7b63d881a37d75d7451f8528de8702dbf4e557f405ffd8306fa9b5f3f. Wallet operador PASS 16/16 y 17/17 histórico. Faucet operador FAIL en registro activo: SHA256 57a2f834b63fc9049e79009aa674462bb53664f159f1c5b4cd28cbe140e6c19c coincide exactamente con preimagen r2, no CRLF. El ZIP anterior contiene r3 válida a5b58baee31593391eb1eedf27974f0949a5d8cb35bfcaa23163f9d9a4be4624. El corte actual instala r4, recoge r3 original del ZIP sellado y conserva r2 original en histórico 6579. No se afirma identidad de ediciones locales no aportadas ni PASS de instalación 6579 Faucet. Verificar 6580 tras copiar archivos, no cambiar hashes históricos.
Evidencia vigente: `docs/scavium_testnet_rc_evidence_6580.md`.

### Progreso y evidencia
- Wallet Phase10: 5/5 paquetes aceptados (100% alcance funcional y release-readiness TESTNET controlada con excepciones); 26.5 complementaria 100% en alcance acordado. No implica certificación pública, Mainnet o iOS.
- Faucet X.5: 82% completado / 18% pendiente histórico. No hay matriz ponderada nueva auditada; no estimar porcentaje por checks, líneas, gates o número de pendientes. Nueva ponderación sólo con denominador, pesos, pruebas y decisión del operador.
- RC conjunto: RC0 aceptado; RC1/RC2 evidencia complementaria operativa pendiente; RC3 cuatro plataformas aceptadas funcionalmente por operador y CORS 6574 desplegado, con excepciones; RC4 Wallet cerrado, consolidación Faucet y acta conjunta abiertas. RC externo NO certificado. Mainnet NO certificada.
- Estado de evidencia: LOCAL = pruebas controladas/sintéticas, OPERADOR = transcript/capturas/confirmación suministrada, LIVE = operación verificada en alcance y versión descritos, PENDIENTE = no demostrada; DIFERIDO = obligación retenida con autorización o propuesta explícita; BLOQUEADO = dependencia; FUTURO = alcance no aprobado. Nunca convertir un skip, timeout, advertencia, declaración del operador o éxito de build en prueba independiente de seguridad.
- P0 crítico (integridad/solvencia/doble pago/pérdida/acceso indebido), P1 función esencial insegura o incompleta: corrige antes del RC. P2 robustez/observabilidad/ergonomía, P3 ampliaciones: diferir. Un pendiente de evidencia puede bloquear acta sin ser defecto de código. Clasificaciones nuevas de este registro son propuestas de planificación salvo las ya acordadas en fuente normativa.

## 2. Fuentes históricas verificables (rutas relativas al repositorio indicado)
| Clave | Repo / ruta |
|---|---|
| F-RC | Faucet: docs/scavium-faucet/SCAVIUM_Faucet_Impl26_TESTNET_RC.md |
| F-MAT | Faucet: docs/scavium-faucet/SCAVIUM_Faucet_Impl26_RC_MATRIZ_Corte6574.md |
| F-RUN | Faucet: docs/scavium-faucet/SCAVIUM_Faucet_Impl26_RC_RUNBOOK_Corte6574.md |
| F-X5 | Faucet: docs/scavium-faucet/SCAVIUM_Faucet_Impl26_X5_Corte6574.md |
| F-HIST | Faucet: docs/scavium-faucet/evidence/6573-rc12/SCAVIUM_Faucet_Impl26_RC12_HANDOFF_Corte6573.md |
| F-AUD | Faucet: docs/scavium-faucet/phasex-impl26-static-implementation-audit.md |
| F-OLD | Faucet: docs/scavium-faucet/SCAVIUM_Faucet_Impl26_HANDOFF_Corte6569.5.md |
| F-ROAD | Faucet: docs/scavium-faucet/implementation-roadmap-after-phase19.md |
| F-EXT | Faucet: docs/scavium-faucet/phasex-extensions-roadmap.md |
| W-WEB | Wallet: docs/phase10_impl26_2_web_acceptance.md |
| W-UX | Wallet: docs/phase10_impl26_3_1_rc4_acceptance.md |
| W-FUNC | Wallet: docs/phase10_impl26_3_3_rc4_closure.md |
| W-RC | Wallet: docs/phase10_impl26_4_release_readiness.md |
| W-SIGN | Wallet: docs/phase10_impl26_4_3_closure.md |
| W-LIN | Wallet: docs/phase10_impl26_5_1_distribution_closure.md |
| W-REL | Wallet: docs/release.md |
| W-ROAD | Wallet: docs/phase10_scavium_wallet.md |
| W-OWNER | Wallet: docs/phase10_impl26_handoff.md |

## 3. Evidencias cerradas que NO se repiten

| ID | Evidencia aceptada | Límite |
|---|---|---|
| C-01 | SCPROV1: primer claim 43/43; RC12 52/52 exit 0; único pago, recarga ERC20, balances/receipts dual RPC, recuperación GET, cero reservas; curaduría, suspension, restore, hold/release, reactivación independiente, disable | F-HIST; estado final histórico curated/published, sin hold, distribución false, resume_required. No repetir ni modificar SCPROV1/SCTEST1. |
| C-02 | SCTEST1: APPLY, replay idempotente y POST-APPLY aceptados; 2 acreditados, 1 distribuido, 1 disponible | F-OLD; no reconstruir contabilidad ni volver a aplicar. |
| C-03 | Tres roles AUTHENTICATED read-only (6533), 306 negativas/33 rutas/3 roles por pasada 6574 y transiciones admin reales RC12 | F-MAT, F-HIST. No afirmar POST negativos live ni volver a mutar para demostrar roles. |
| C-04 | 6574 CORS PUT narrow fix local; despliegue y 44/44 CORS y readiness 4/4 confirmados en Wallet 26.2 | W-WEB; supersede pendiente despliegue/CORS en F-MAT, no demuestra PUT firmado real de edición privada. |
| C-05 | Windows, Web, Linux y Android funcionales; MAX, exactitud/fee y rechazo saldo completo; transferencias SCV/ERC20 reales confirmadas por operador | W-FUNC/W-UX; receipt independiente W-02 no realizado. Web journal local, no sincronización remota prometida. Bloqueo Web al perder foco no es defecto sin nueva evidencia. |
| C-06 | Wallet VM 486 PASS, 1 browser-only skip y analyzer limpio históricos | W-FUNC; Chrome específico no PASS. |
| C-07 | CI 26.4.2 run 50507545628 Android/Windows candidato SHA256 7c231bb6f7253e165a178054938d01d34b7e3ed047a3411468354a85c137d282, APK/AAB y alias original match, MSIX excepción | W-SIGN; evidencia de ese candidato, no de nuevos bytes. |
| C-08 | CI 26.5 run 50526299410 commit 97b8538f549b2a8145d746c3a06fc08340f2e9d9, 5/5 jobs, 53/53 focales, 12 archivos/11 sumas, SHA256 aab16d0eb9cab88d8b3fd8f66dd52508bde32103752553592eb9bb7cca676885; DEB instalado y portable lanzado en WSL | W-LIN; integridad no firma, GUI unlock no suite nativa limpia; Mesa no bloqueó. |
| C-09 | Reinicio systemd real aceptado, backup/restore aislado 6558, 6572.1 correctivo SQLite desplegado; dos RPC reales | F-X5/F-AUD; segunda VPS, nueva contención real e independencia formal siguen abiertos. |
| C-10 | Web despliegue 26.3 y hash JS aceptados; runtime sin cambios 26.5.1 | W-UX/W-FUNC; no redeploy para esta revisión. |

## 4. Inventario único de pendientes
Cada fila tiene ID permanente, dueño primario (W=Wallet, F=Faucet, J=conjunto, O=operador/infra), gate/alcance, estado, referencia y condición verificable de cierre. No reutilizar IDs; marcar CLOSED con evidencia y fecha o SUPERSEDED con sucesor, nunca borrar. Prioridad P2/P3 no se eleva a blocker salvo nueva evidencia. Filas FUTURO no autorizan implementación.

| ID | Dueño | Gate / prioridad | Estado | Pendiente y criterio de retorno/cierre | Fuente |
|---|---|---|---|---|---|
| F-01 | J | RC1, evidencia | EVIDENCIA PARCIAL | PASS funcional edición observada: descripción Modificando RC Fixture 6578, published true, provisional, distribution false, preparation. Cancelación/receipt/GET independiente no acreditados; no repetir mutación. | F-MAT F-RUN |
| F-02 | J | RC1, evidencia | EVIDENCIA PARCIAL | PASS funcional operador y HTTP 200 listado de campañas: public, invite, allowlist, 3 tokens de 18 decimales cada una, enabled false. Persistencia confirmada; no inventar CAS/receipt final. | F-MAT F-RUN |
| F-03 | J | RC1, evidencia | EVIDENCIA PARCIAL | Operador confirma prueba histórica satisfactoria de invitaciones; capturas actuales Load/Create y límite 1, no prueban revocación persistida. Reusar referencias existentes; no repetir sin necesidad. | F-MAT F-RUN |
| F-04 | J | RC1, evidencia | EVIDENCIA PARCIAL | Operador confirma prueba histórica satisfactoria allowlist; capturas actuales Load/Add, no prueban ambas mutaciones persistidas. Reusar referencias existentes; no repetir sin necesidad. | F-MAT F-RUN |
| F-05 | J | RC1, evidencia | EVIDENCIA PARCIAL | PASS lectura operador: A ve 3 borradores, B ninguno, discovery público muestra sólo borrador público deshabilitado. Complementar con referencia negativa local histórica, sin mutación ajena. | F-MAT F-RUN |
| F-06 | J | RC1, evidencia | DIFERIDO | Excepción TESTNET expresamente aceptada por operador; funcionalidad confirmada por operador. Recarga SCV real adicional no certificada, refill ERC20 histórico y SCV local conservados; no repetir ni autorizar gasto. Excepción no Mainnet. | F-MAT F-HIST |
| F-07 | J | RC2, evidencia | EVIDENCIA PARCIAL | Wallet SCPROV1 curated/published true, distribution false, resume_required; admin registro approved verified_owner_onchain y listado scprov1-pilot-1 disabled, presupuesto 2e18. Hold/resume_required administrativo no expuesto en respuesta recibida. No mutar. | F-MAT |
| F-08 | F | RC4/PX5.5 | INCOMPLETE | 4627/4628 PASS histórico; skip nginx. Limitación explícita de piloto TESTNET, no nuevo PASS ni excepción Mainnet. Prueba focal pendiente. | F-RUN |
| F-09 | F | RC4/PX5.5 | DIFERIDO | FAIL integral histórico conservado (2548/4628 PASS, 2079 incompletas, 1 skip, 2082 problemas). Operador autoriza diferir diagnóstico/aceptación y no bloquear piloto TESTNET; no PASS, no excepción Mainnet. | F-RUN |
| F-10 | F | RC4 | CLOSED | PASS operador 20/12/2026 en alcance candidato DEV 6576: guard 323 archivos/50 paquetes, 17 ejecutables y 18 SHA verificados. No certifica nuevos bytes ni runtime remoto. | F-RUN |
| F-11 | J | RC4 | EVIDENCIA PARCIAL | Piloto TESTNET autorizado (Web y releases publicadas v0.2.4 Windows/Android/Linux); distribución disponible, no certificación integral. Límites F-08/F-09/J-09 y confianza pública conservados, ver acta 6584. | F-RC F-RUN W-LIN |
| F-12 | O | PX1 | DIFERIDO | No DB legacy genuina por primera instalación: no aplicable histórico; si aparece una DB real, plan/backup/migración/restore verificados. No inventar legacy. | F-X5 |
| F-13 | O | PX1/PX5.4 | DIFERIDO | Recuperación operativa adicional cuando gate lo requiera: backup consistente, restore aislado, identidad/reconciliación, procedimiento autorizado; evidencia previa C-09 conservada. | F-X5 F-RUN |
| F-14 | O | PX5.1/PX5.3 Mainnet | PENDIENTE | Recibo dual 6586 y cotejo antes/después 6588 de firmas y recibos anclados; aceptación de custodia, promoción/revocación y recuperación real pendiente. | F-X5 F-RC |
| F-15 | O | PX5.4 Mainnet | BLOQUEADO | Modelo witness SQLite offline 6586; 6587 frontera local efectiva del sender productivo con identidad signer/DB/inode, journal durable y fail-stop. Segunda VPS, autoridad consistente, fencing distribuido de efectos externos y aceptación operacional pendientes. | F-X5 F-RC |
| F-16 | O | PX6.1 Mainnet | PENDIENTE | Ventana QBFT 6586 + captura y reconsulta read-only 6588 de dos RPC con identidad y configuración fijadas; red objetivo, autoridad histórica, independencia y finalidad operacional pendientes. | F-X5 F-RC |
| F-17 | O | HIST-01/PX6.1 | BLOQUEADO | Autoridad retrospectiva bloque 9419950 no disponible; conseguir evidencia histórica genuina o retener limitación, sin reconstrucción ficticia. | F-HIST F-X5 |
| F-18 | F | HIST-01 | BLOQUEADO | Audit original 6571.1 ausente; recuperar bytes originales contra seal, no reescribir manifests ni inventar audit. Shadow 6572.1 PASS sólo tras reparación autenticada de imports. | F-AUD F-X5 |
| F-19 | F | OPS-01 P2 | DIFERIDO | context canceled durante shutdown solicitado; clarificar logging si procede; elevar si caída espontánea. | F-HIST |
| F-20 | F | OPS-02 P2 | PENDIENTE | dev/unknown y texto SACVIUM: verificar metadatos/typo durante F-10; no atribuir commit inexistente ni cambiar funcionalidad por estética. | F-HIST F-MAT |
| F-21 | F | OPS-03 observación | DIFERIDO | 6572.1 SQLite_BUSY corregido/desplegado; observar nueva contención natural, sin forzar en VPS. Si caída, corrupción o duplicación, P1/P0 inmediato. | F-HIST F-AUD |
| F-22 | F | OPS-04 diagnóstico | DIFERIDO | 503 funding_read histórico no atribuido; correlacionar request/log cuando reaparezca, sin afirmar causa SQLite. | F-HIST |
| F-23 | F | OPS-04 diagnóstico | DIFERIDO | 404 compatibility transitorios: correlacionar si reaparecen, no filtrar existencia privada; no repetir economía por diagnóstico. | F-HIST |
| F-24 | J | RC1-UI-01 P2 | DIFERIDO | Diferenciar funded de permiso efectivo; revisar UI con F-07, elevar P1/P0 si permite autorización insegura. | F-HIST |
| F-25 | F | RC2-UI-01 P2 | DIFERIDO | Motivo libre curaduría/moderación: actualmente actor/acción/estado; aclarar UI y evaluar contrato post RC, elevar si obligación de auditoría. | F-HIST |
| F-26 | F | RC2-UI-02 P3 | FUTURO | Rediseño frontend administrativo, alcance separado posterior RC. | F-HIST |
| F-27 | F | X.5 gobernanza | PENDIENTE | Nueva matriz ponderada sólo con criterios/denominador aprobados y evidencia; mantener 82/18 histórico mientras no exista. | F-X5 |
| W-01 | W | RC4 Wallet P2 | DIFERIDO | Diagnosticar Chrome test/web_acceptance_26_2_test.dart >30 min con timeout y registro launch/compile/load/test; conservar lock/focus y seguridad, no repetir indefinidamente. | W-FUNC W-RC |
| W-02 | W | RC4 Wallet evidencia | DIFERIDO | Obtener hashes originales de transferencias SCV/ERC20 ya realizadas, verificador read-only dual RPC, canonical receipt, sender/target/calldata/log/fee/balances. No retransmitir. | W-FUNC W-RC |
| W-03 | O | iOS | DIFERIDO | Build, firma, instalación y smoke dispositivo real con tooling autorizado; no Apple Store PASS. | W-FUNC W-LIN |
| W-04 | W | P2 propuesta | DIFERIDO | Automatización adicional por dispositivo: storage seguro, lock, reinicio, recuperación y actualización; no declarar tests nuevos por evidencia histórica. | W-FUNC W-LIN |
| W-05 | W | CI P2 | DIFERIDO | Migrar Actions checkout/download/upload v4 Node20 metadata a versiones compatibles; validar CI completa y preservar tag/manual, firmas, manifiestos. No downgrade ni ocultar warnings. | W-SIGN W-LIN |
| W-06 | W | CI P2 | DIFERIDO | setup-java v4 deprecado: migración compatible y build Android con mismas claves/versión/toolchain; combinar con W-05 si seguro. | W-LIN |
| W-07 | W | CI P2 | DIFERIDO | Deprecaciones Node24 punycode/Buffer()/url.parse: revisar dependencias y upstream; registrar las que persistan sin ocultar mensajes. | W-SIGN W-LIN |
| W-08 | W | CI mantenimiento | DIFERIDO | Revisar futuras actualizaciones VS/Flutter/deps; pin windows-2022/VS17.x conservado, actualizar sólo con prueba de matriz completa. | W-REL |
| W-09 | W | Android P2 | DIFERIDO | Java 8 source/target warnings no bloqueantes; actualizar sólo con compatibilidad Gradle/plugins y regresión. | W-FUNC |
| W-10 | W | Distribución Linux | DIFERIDO | DEB instalación en Ubuntu 24.04 amd64 nativa limpia con dependencias/Secret Service; WSL launch PASS no prueba host nativo limpio. | W-LIN |
| W-11 | W | Distribución Linux | DIFERIDO | Upgrade/removal/reinstall de DEB y portable sin perder datos; respaldo cifrado y restore fixture antes de actuar. | W-LIN |
| W-12 | W | Linux P3 | FUTURO | Destinos adicionales sólo con matriz y dependencias explícitas; no prometer compatibilidad universal. | W-LIN |
| W-13 | W | Linux P3 | FUTURO | Firma DEB y repositorio APT propio, distribución/actualización segura si se aprueba. | W-LIN |
| W-14 | W | Linux P2 | DIFERIDO | EGL/MESA/ZINK/cursor WSL: diagnóstico sólo si problema reproducible, no atribuir causa sin evidencia. | W-LIN |
| W-15 | W | MSIX confianza | DIFERIDO | Comparar signer con PFX original autorizado en entorno seguro; SignTool /pa falló (exit1), self-issued CN=SCAVO Technologies thumbprint AB6C34C720320DDC815A19EA427CC9D56B7ED257, vigencia hasta 23/03/2027. Atestación operador limitada TESTNET, nunca PASS criptográfico. | W-SIGN |
| W-16 | W | Distribución externa | EVIDENCIA PARCIAL | Prerelease TESTNET v0.2.4 publicada con MSIX 0.2.4+2; validadores CI obligatorios intactos; confianza pública y smoke exacto no certificados. | W-SIGN W-LIN |
| W-17 | W | Android distribución | EVIDENCIA PARCIAL | Prerelease TESTNET v0.2.4 publicada con APK/AAB 0.2.4+2; CI conserva firmas; smoke de APK exacto y cotejo independiente no certificados. | W-SIGN W-LIN |
| W-18 | O | Publicación | CLOSED | Operador publicó v0.2.4 TESTNET por push, Release #14, commit b68ce44, cinco paquetes y manifiestos visibles. Mejora W-18.V sincroniza siguiente tag/version CI offline; no reabre aceptación, falta CI del cambio en próximo tag autorizado. | W-REL W-LIN |
| W-19 | O | Distribución P3 | FUTURO | Microsoft Store y Google Play/Apple distribución, metadata/políticas y revisión de firma cuando se apruebe alcance. | W-REL |
| W-20 | W | Signing hardening P2 | DIFERIDO | CLI privada evita logs/persistencia; inspección privilegiada de procesos aún posible. Entorno aislado, revisar/rotar credenciales DEV reutilizadas si aplica, no exponer secrets. | W-RC |
| J-01 | J | ECON-01 P3 | FUTURO | Retiros/devoluciones autónomos y resolución de rotación permanente incompatible requieren contrato económico separado, ledger/solvencia/autoridad y autorización; no parte de 6572 r2. | F-HIST F-AUD W-OWNER |
| J-02 | J | Mainnet | PENDIENTE | Cotejo bytes originales 6586 y artefactos de identidad 6588 bajo lock; 0/4 gates certificados; pruebas, trust y decisión operativa pendientes. | F-RC W-SIGN |
| J-03 | W | P3 | FUTURO | WalletConnect/dApps, nuevo alcance y modelo de permisos/firma. | W-RC W-REL |
| J-04 | W | P3 | FUTURO | Besu/RPC local desktop: propuesta del operador en conversación, no requisito de Phase10; diseño recursos/seguridad/actualización separado. | W-RC |
| J-05 | W | P3 | FUTURO | Actualización automática, telemetría/diagnóstico remoto: alcance, privacidad y consentimiento separados. | W-REL |
| J-06 | F | Stage4 P3 | FUTURO | Multi-network/multi-wallet, multi-instance, locks distribuidos, Redis/PostgreSQL; diseñar compatibilidad y HA, no asumir que PostgreSQL es requisito del RC. Relacionado F-15. | F-ROAD |
| J-07 | F | Stage4 P3 | FUTURO | Hot/cold automation, refill tesorería, replacement avanzado de tx; política de riesgos y cadena primero. | F-ROAD |
| J-08 | F | Stage4 P3 | FUTURO | Webhooks, audit tamper-evident, reporting/export y analítica, observabilidad externa y retención/rotación logs; auditar capacidades ya implementadas antes de definir huecos. | F-ROAD |
| J-09 | J | RC4 | EVIDENCIA PARCIAL | Rehearsal local backup 6583 y recuperación histórica C-09 conservados. Confirmación operativa nueva no aportada; limitación del piloto, no PASS de restore live. | F-RUN W-REL |

## 5. Hoja de ruta obligatoria (no autorización de acciones)

**Prioridad operativa vigente (revisión 8; acta 6584):** punto estratégico 4 = piloto TESTNET autorizado y prerelease v0.2.4 publicada, con limitaciones explícitas; punto 5 = preparación Mainnet en paralelo. Los pasos técnicos históricos siguientes conservan los criterios para certificación completa, no instrucciones de repetir pruebas ya aceptadas. No activar Mainnet. Consultar docs/scavium_mainnet_readiness_6584.md.
1. Aplicar y verificar esta consolidación en ambos repositorios, comprobar igualdad del registro. Si uno falta, registrar desfase; no declarar sincronizado.
2. Cerrar primero F-01 a F-07 (sesión única aislada, cubrir sólo huecos; F-06 requiere autorización aparte). Mantener C-01/C-02 inmutados. No esperar F-15/F-16/iOS. Si se detecta P0/P1, detener flujo afectado, conservar evidencia y corregir en repo responsable.
3. En paralelo, F-08/F-09/F-10/F-20 y J-09 en DEV operador; no hacer integral/race por cada parche focal. Comandos históricos F-RUN vigentes en alcance, no repetir despliegue ni CORS ya evidenciado. Flutter integral histórico C-06 retenido; correr nuevamente sólo si cambia runtime o se exige evidencia del candidato exacto, no por docs.
4. W-01/W-02 y W-05–W-09/W-20 como mantenimiento separado no bloqueante TESTNET controlada; W-16/W-17 antes de distribución general. W-10/W-11 si se requiere compatibilidad nativa/upgrade amplia. iOS permanece diferido. Cualquier excepción adicional necesita decisión escrita del operador.
5. F-11 con comprobación RC0–RC4, matriz de resultados y limitaciones, J-09 y aceptación operador. Para testers externos, validar el instalador exacto y confianza/firma apropiada a cada destino; definir canales y alcance. W-18 sólo con autorización expresa. No confundir CI artefactos con publicación. F-27 si se aprueba evaluación ponderada.
6. J-02 Mainnet: F-14/F-15/F-16 y demás criterios, nunca activar automáticamente. F-12/13/17/18/19/21/22/23/24/25 quedan rastreados; F-26 y J-01/J-03..08/W-12/W-13/W-19 son fases futuras si se aprueban. Un pendiente bloqueado no detiene independientes.

## 6. Matriz de coordinación y límites de responsabilidad
| Dominio | Autoridad / responsable | Contrato y aceptación |
|---|---|---|
| Owner proof/LP1, versiones, autorización, ledger, solvencia, finalización/estado, registros y receipts | Faucet | 6572 r2; servidor decide, UI no concede derechos, cambios incompatibles sólo con aprobación en ambos. |
| Signing, consentimiento, precisión BigInt, PIN/lock, import, journal local, interfaz owner | Wallet | No auto-replay de operación incierta; recuperar GET por ID/hash/receipt; no confundir local con servidor. |
| Moderación/admin, roles, private scopes | Faucet | Admin global independiente; sin credenciales admin en Wallet, no filtrar privados. |
| CORS/TLS/RPC/Phase30 | Operador + Faucet/Wallet según origin | C-04 aceptado, no wildcard ni desactivar seguridad; cambios explícitos plan/backup/rollback. |
| Artefactos, build y release Wallet | Wallet + operador | Flutter pin, firma autorizada, matriz CI actual, checksums; tag/manual semántica preservada. |
| Build, staging y pruebas integrales Faucet | Faucet + operador | 17 ejecutables identificados, guard canónico, inventario normal/race estricto, verificación previa a acta. |
| Custodia, segunda VPS, independencia y Mainnet | Operador + ambos | F-14/15/16, J-02 independientes del cierre funcional; no operaciones no autorizadas. |

## 7. Protocolo de continuidad (obligatorio en cada corte)
- Entregas coordinadas: si una tarea modifica legítimamente ambos repositorios, generar **un único ZIP incremental**, con raíces `scavium-netgen/` y `scavium-wallet/`, sin rutas cruzadas, manifiesto/verificador independiente por repo y SHA256 global del ZIP. Aplicar cada raíz únicamente al checkout correspondiente. Si sólo un repo necesita intervención, mantener ZIP individual; no forzar modificaciones cruzadas. Registro compartido idéntico y verificación de ambos tras aplicación; no crear tags ni publicar automáticamente.
- Leer reglas activas del repo, este registro y handoff local, documento normativo F-RC, fuentes aplicables y ZIP completos últimos. Verificar SHA/manifest y contrato r2. Consultar otro repo por hash/versión, no mezclar árboles.
- En cada sesión declarar ID(s) objetivo, estado inicial, alcance y evidencia. Si no hay fuente o hubo edición fuera de base, registrar bloqueo; no fabricar ni inferir. No ampliar alcance sin autorización.
- Iteraciones internas reales: reproducir/leer, implementar si procede, pruebas focales, corregir, auditar, repetir hasta cubrir alcance. Mantener dif. incremental acumulativa, preimágenes y verificador; nunca cambiar tests para ocultar error. No nuevo corte del otro repo por obligación si no necesita intervención.
- Registrar cambio de estado por ID, fecha, versión/hash, fuente/log, clase evidencia y límites. Añadir decisión al registro; mantener historia, IDs y porcentajes. Copiar exactamente el registro a ambos repos cuando se coordine un siguiente corte; si sólo uno evoluciona, anotar revisión de la contraparte pendiente y reconciliar antes de acta conjunta. No alterar contrato por sincronizar docs. No depender de memoria/chat.
- Cierre: manifest + ZIP SHA, tests realmente ejecutados/omitidos y motivo, diff exacto, nuevos bloqueos, pendientes y próximos comandos, X.5 histórico con método, y acta operador antes de despliegue/publicación. No enviar operaciones económicas comprometidas de nuevo, ni secretos, PIN, seed, proofs, keys, bearer, logs/DB privados. Para recuperar una operación incierta, leer primero; cualquier mutación adicional exige autorización.
- Nuevo chat: entregar base(s) verificadas, revisión del registro, handoff local, resultados posteriores aprobados y pedido de ID(s) concretos. Si el crédito/entorno se agota, reanudar desde ZIP aplicado, no desde suposiciones ni temporales.

## 8. Registro de decisiones (append-only)
- 16/12/2026, F-RC: terminar producto TESTNET para terceros antes de endurecimiento indefinido; P0/P1 bloquean, P2/P3 difieren.
- 17/12/2026, F-HIST/W-WEB: RC12 52/52, despliegue 6574 y CORS 44/44 informados; no repetir piloto, distinguir transporte de negocio.
- 19/12/2026, W-FUNC/W-RC: RC4 Wallet aceptado con W-01/W-02 diferidos, iOS ya diferido; no repetir transferencias.
- 19/12/2026, W-SIGN: MSIX autofirmado aceptado por atestación del operador para TESTNET, trust FAIL conservado; no aprobación pública.
- 19/12/2026, W-LIN: 26.5 Linux cierre controlado CI/DEB/TAR.GZ/WSL; distribución general y firmas nuevas no certificadas.
- 19/12/2026, solicitud actual: consolidación documental 6575/26.5.2, sin código funcional, sin reapertura ni nuevos tags. Revisiones futuras preservan esta entrada.
- 20/12/2026: operador aporta ambos ZIP completos aplicados y logs de verificación documental: Faucet 22/22, Wallet 15/15 EXACT, registro compartido. Verificadores base repetidos localmente PASS. Se aprueba formato ZIP coordinado cuando corresponda y prioridad inmediata del punto estratégico 4; punto 5 avanza durante pruebas comunitarias autorizadas. No se aprueba aún RC externo ni publicación. Todos los IDs mantienen su estado; evidencias focales locales adicionales no sustituyen flujos live ni suites integrales.
- 20/12/2026: pruebas internas en bases completas F6575/W26.5.2: dos pasadas de runner focal F6574, cada una 30 top-level Go + 101 subtests, sin skips; 3 pruebas edge por pasada y checks JS/contrato. Wallet Flutter 3.41.5/Dart 3.11.3 offline, analyze sin issues, 311 pruebas focales PASS. No nueva aceptación operativa. F-10: nuevo staging local para sello 6576 y procedencia honesta (Git limpio o sello del delta), pendiente validación DEV operador; primer ensayo interno guard PASS (323 archivos/50 paquetes), 17 binarios y 18 SHA PASS, sello preliminar fa90d9d429bedd8508a25c2ee43c52bcbb3a7bb4c18f2b0ee864f98d9425224f, sin Git en ZIP. Segunda regresión Wallet 35 Flutter + 11 matrix + 2 workflow PASS; ver logs del corte. Se conservan las limitaciones 82/18 y 100% alcance Wallet cerrado.

- 20/12/2026: corte 6579 / 26.5.4. Fixture dedicado registrado; revisión de capturas y confirmaciones operador F-02..07. F-10 cerrado en alcance histórico, F-06 excepción TESTNET, F-08 INCOMPLETE y F-09 FAIL sin reejecución. No cambiar estados no demostrados ni aprobar RC externo. Ver evidencia común.

- 20/12/2026 — 6580 / 26.5.5: evidencia funcional adicional F-01/F-02/F-07 y automatización W-18 offline; no nueva certificación runtime. Incidencia registro r2/r3 resuelta en entrega por reconciliación de bases, sin rebajar verificación. F-08/09 conservan estados; F-11 no aprobada.

- 20/12/2026 — 6581 / 26.5.6: operador reporta verificación Wallet 28/28 y sellos históricos PASS, Faucet 6580 FAIL digest registro; sin SHA actual no determinar causa. CI manual #12 b720004: builds APK/AAB/MSIX PASS, validadores Android y Windows FAIL/timeout. Reparar verificación sin cambiar certificados, publicación ni versión. Contrato documental: títulos, orden histórico y preimágenes completos; restaurar 6579/6580. F-11 NO APROBADA. Ver `docs/scavium_testnet_rc_evidence_6581.md`.

- 20/12/2026 — 6582 / 26.5.7: bases completas operador Faucet SHA256 6dda44142eb8763e282edc51b568335b5fa92fa150e46d7334b9fc15643c9879; Wallet SHA256 e0ce0d713b8a5d8000f2595d2f32dc7b90b35fe374ddbb7587578f6a7c7b8e88. Discrepancia reproducida: registro activo Faucet r2 y gate previo, mientras los cinco archivos compartidos entregados 6579–6581 estaban en docs/scavium-faucet/ (coincidencia exacta con sellos); faltaban tres evidencias en docs/. Reparación de rutas, preimágenes observadas y selladas separadas, sin sobrescribir las copias desplazadas ni corregir hashes históricos. Wallet 6581 verificado con equivalencia EOL histórica de un PS1; no cambiar su contenido. CI manual run 50689521924 main 2ba525e PASS 5/5, publicación omitida, 6 warnings Node/setup-java diferidos. Candidato ZIP digest de captura 1e9d8b91f8553f7a6555eae281b389bdb91021e916ff4dceab9ebafa67e43f95; no bytes recibidos ni nueva certificación pública. W-16/17/18 y J-09 avanzan a evidencia parcial; F-11 continúa NO APROBADA. F-08 INCOMPLETE y F-09 FAIL sin reejecución. Ver docs/scavium_testnet_rc_evidence_6582.md. Phase10 100% alcance cerrado; X.5 82/18 histórico.

- 21/12/2026 — 6583 / 26.5.8: operador PASS documental 6582/26.5.7; Faucet base SHA256 bf0d4bc4ec612ead1748d1a7b3a1cd0177ca54c7d509020224f93f76a472a09e, Wallet base SHA256 feee2db91a115a34e0123f7679a47b6acee0fd9f7a43720ce58d5b0e0e2746cf. Tres tools Wallet omitidas del ZIP completo recuperadas por sello anterior, sin cambiar bytes. F-09 y comprobación independiente ZIP CI diferidas no bloqueantes TESTNET por operador, sin certificación ficticia. F-08, autorización del primer canal comunitario y confirmación J-09 se consultaron separadamente; no inferir aceptación por silencio. Nuevas focales, restore aislado y staging verificado. X.5 82/18 histórico, Wallet100% alcance cerrado; consultar docs/scavium_testnet_rc_evidence_6583.md.


- 21/12/2026 — 6584 / 26.5.9: publicación v0.2.4 TESTNET probada por captura de release y tag, W-18 CLOSED; piloto autorizado en las cuatro plataformas, con límites explícitos; no afirmar aprobación integral F-11. Nueva automatización de versionado (W-18.V) e intake Mainnet J-02/F-14..16. Desde este corte seguir punto 5 en paralelo, no volver a hacer pruebas integrales TESTNET. Ver docs/scavium_testnet_rc_evidence_6584.md y docs/scavium_mainnet_readiness_6584.md. X.5 82/18 histórico y Phase10 100% sin reapertura.


- 21/12/2026 — 6585 / 26.5.10: operador verificó ambos sellos 6584/26.5.9. Implementación offline F-14/F-16/J-02, sin aprobación Mainnet, sin reabrir Phase10, sin cambiar publicación. F-15 sigue bloqueado; mantener las limitaciones TESTNET. Ver docs/scavium_mainnet_readiness_6585.md y docs/scavium_mainnet_evidence_6585.md. X.5 82/18 histórico.


- 21/12/2026 — 6586 / 26.5.11: bases completas verificadas; F-14 recibo de uso único local, F-16 continuidad QBFT, F-15 modelo SQLite de fencing en laboratorio y J-02 cotejo fuentes. Ninguna certificación Mainnet; no modificar Wallet funcional, publicación ni contrato congelado. Ver docs/scavium_mainnet_readiness_6586.md y docs/scavium_mainnet_evidence_6586.md. X.5 82/18 histórico.


- 22/12/2026 — 6587 / 26.5.12: operador PASS 6586/26.5.11. F-15 frontera local integrada en sender, ver acta 6587; no certificación distribuida. Clasificación de bloqueos en docs/scavium_mainnet_readiness_6587.md. Mantener X.5 82/18 histórico y Phase10 100% alcance cerrado. No integral ni despliegue.


- 22/12/2026 — 6588 / 26.5.13: operador PASS 6587/26.5.12; F-14/F-16/J-02 instrumentos de evidencia, no certificación real; F-15 sin cambio. Base Faucet reconstruida de 6586 + 6587; ver docs/scavium_mainnet_evidence_6588.md. X.5 82/18 histórico y Phase10 100% alcance cerrado. No integral ni despliegue.
