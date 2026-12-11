# SCAVIUM Wallet Phase 10 impl22 — auditoría

## Fuentes de verdad
- Wallet impl21.3.1 aplicada, 710 archivos regulares; SHA256 `5e88702ae3eda769c485b77d62929750a54c6eaf8a2af2c6572390650ce31cc7`. CRC válido; se ejecutó verificador histórico sobre extracción separada. No se rehacen manifests anteriores.
- Faucet 6567 completo, SHA256 `5714a0af050199b13b78749a5060c5e449fe74c83e803a069144ce0730e76604`. Se revisaron contrato principal, handoff, configuración efectiva/admisión, veto browser, handler y respuesta de claim; los contratos financieros 6564–6566 no se alteran.

## Ciclos y decisiones
1. Auditoría: Wallet tenía entrada CAPTCHA manual, prueba criptográfica anterior y barrera de incertidumbre sólo de sesión. El contrato 6567 requiere capacidad explícita; no confiar en plataforma ni firma sola. Se agregó parser, payload, relectura y adaptación UI.
2. Se añadió journal independiente en secure storage, con verificación de escritura y digest de contexto, recuperación manual de la misma clave, y última respuesta reconocida. Rechazo de una recuperación no elimina incertidumbre anterior. No persistir challenge, firma, CAPTCHA, invitación, fingerprint o URL en claro. La última respuesta no sustituye seguimiento del pago. No se realiza recuperación automática.
3. Se añadió diagnóstico sanitizado y `Retry-After` de challenge, con espera manual. Se mantiene la identidad del receptor, catálogo y compatibilidad vigentes. El cliente firmado exige HTTP 202; una identidad/importe incompatible mantiene incertidumbre. No se modifica la política del servidor.
4. SDK/pines offline verificados. El primer Dart analyze reportó una advertencia de llaves; corregida. Los primeros Flutter Test no arrancaron por directorio XDG, grafo de paquetes ausente y loopback deshabilitado. Se reconstruyó localmente el grafo desde package_config/pubspec de dependencias fijadas (135 paquetes, sin Pub), y se habilitó solamente loopback dentro del namespace sin rutas/interfaces externas. Se corrigieron un constructor no-const en la prueba de widget y un `pumpAndSettle` que esperaba que terminara una animación intencional debajo del diálogo. Se ejecutaron tests reales, no sustituciones estáticas. Después de generar package_config se corrigió formato de un archivo afectado y se repitió validación.
5. Se preservan las tres flags de financiación con sus valores existentes; ninguna modificación al sender, API financiera, modelos de funding o journals anteriores. Manifests exactos/EOL de delta y retención, reconstrucción sobre base limpia y control negativo de contenido. Consultar evidencia separada.

## Resultados de validación local
- 19 nuevos tests mock, incluidos diálogo/cancelación/confirmación, policy unknown/default/Web, firma rechazada, 429/Retry-After, cambio después de firma, persistencia previa al POST, reinicio de controlador, misma clave, rechazo posterior y almacenamiento fallido: PASS.
- Focal Faucet: 180/180 PASS; override de transferencia OFF: 48/48 PASS. Dart analyze integral y Flutter analyze integral sin problemas; Python manifiestos 8/8. Verificador histórico 38 controles + impl22 11 = 49 controles estáticos. No suite integral Flutter de tests ni compilaciones de plataformas.
- SDK Flutter 3.41.5 / Dart 3.11.3, namespace aislado; pubspec y lock inalterados. Logs de pruebas, análisis, formato y reconstrucción en evidencia separada.

## Limitaciones y riesgos residuales
- No se ha ejecutado ningún reclamo real ni llamado a TESTNET/Mainnet desde el entorno de desarrollo. No se modifican balances, campaña, SQLite ni configuración Faucet. El cierre operativo necesita autorización y evidencia HTTP/on-chain/post-claim.
- Web conserva CAPTCHA tradicional (entrada manual histórica), no solver Turnstile embebido. Si lo requiere el servidor y no hay token válido, Wallet no puede completar ese flujo; integración Web diferida. Android y otros nativos no tienen aceptación en dispositivo. No se infiere atestación.
- Journal single-slot conservador, última respuesta reconocida, no historia completa ni coordinación distribuida. Si la campaña cambió/no es elegible o la política está deshabilitada, la recuperación manual por POST permanece bloqueada; requiere conciliación operativa antes de nuevas intenciones. No borrar el journal. Backend mantiene idempotencia/atomicidad. El cliente no certifica pago por HTTP 202.
