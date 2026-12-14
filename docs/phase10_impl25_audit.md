# SCAVIUM Wallet Phase 10 impl25 — Auditoría de registro/reverificación Faucet 6571

Fecha: 2026-12-14. Base Wallet impl24.1.1, SHA256 `a9c1601026dc853229625b130351a981855c6089e94704e6303368371db0af1a`. Contrato Faucet 6571 SHA256 `58d917571ec5e34556f6b921f1b7f924bfecbee648fdef1c676ba4ff9975290f`. Inspección del documento `SCAVIUM_Faucet_Impl26_WALLET_REGISTRATION_Corte6571.md` y de los DTO/rutas Go en ese ZIP.

## Diagnóstico de base

- `FaucetClient.timeout=15s` se aplicaba a challenges y POST de registro; una operación Faucet de 11.675 s quedó incierta para Wallet.
- `registerOwnerToken` ya aceptaba HTTP 202 y parseaba las claves exportadas de Go (`ID`, `TokenID`, `Status`, `Reason`). `pending` no era clasificado como error.
- El GET owner-scoped ya usaba challenge fresco por página; sus DTO ignoraban los campos económicos aditivos presentes desde Faucet 6570.
- `My tokens` ya mostraba el registro `pending` de SCPROV1 con GET autenticado, pero no había acción para resolver ese registro mediante `/reverify`.
- El journal histórico `owner_registration_journal.dart` no almacena los importes originales; se conserva byte a byte. El GET 6571 es la fuente de dichos importes para reverificar.

## Cambios correctivos

1. Timeouts exclusivos: challenge=20s, registro=40s, reverify=40s; otros métodos mantienen 15s.
2. Parsing exacto y validaciones de los campos `token_type`, `decimals`, `amount_wei`, `daily_budget_wei` en el GET, sin conversión vía double/JS. Compatibilidad con registros históricos que los omiten: se leen, pero se bloquea la reverificación.
3. Nueva API con ruta del ID interno y cuerpo JSON estricto (owner_address, wallet_challenge_id, wallet_signature). HTTP 200 lower-case aprobado; 202 pending original continúa separado.
4. Service owner que realiza consulta fresca antes de permitir reverify; valida identidad y economía exacta, crea journal cifrado antes de firmar, y comprueba la respuesta contra el registro original.
5. Journal nuevo, serializado por propietario/cadena/backend; conserva cada snapshot inmutable, fecha y estado de resolución. No contiene challenge, firma, clave privada o seed, no toca el journal original. Un resultado incierto bloquea otra reverificación. Si falla el challenge/firma **antes del POST**, se deja evidencia `not_sent` y se permite una nueva autorización explícita, sin borrar historia; un resultado ya `approved` o realmente incierto no se reenvía.
6. Recuperación read-only después de error/EOF/reinicio. Solo un GET autenticado que verifica el mismo ID y economía puede cerrar la incertidumbre si `status=approved` con motivo de autoridad autorizado.
7. UI exige confirmación explícita de propietario para cada reverificación; ofrece recuperación read-only; no hay reintentos o firmas automáticos al abrir o refrescar.

## Cobertura de pruebas agregada

`test/features/faucet/faucet_registration_reverify_6571_test.dart`:
- HTTP 202 `pending` original con JSON Go exportado;
- timeout individual de registro y challenge;
- parseo exacto de DTO lower-case y rechazo de números JSON inseguros;
- ruta del ID interno y cuerpo JSON de tres claves;
- rechazo de ID lógico como respuesta;
- validación del ACK con economía alterada;
- confirmación HTTP 200 y registro cifrado;
- HTTP timeout después de commit, reinicio y recuperación GET;
- HTTP 503/409 sin reintentos;
- fallo previo de secure storage sin POST;
- fallo de challenge anterior al POST, persistencia `not_sent` y nueva autorización explícita sin pérdida histórica;
- cambio de contexto activo;
- cambio de estado en preflight sin POST.

Todas son pruebas mock sin red ni firma real.

## Pruebas ejecutadas aquí

- Lectura ZIP completo de Wallet impl24.1.1 y Faucet 6571: PASS.
- `dart format` seis fuentes: PASS.
- Verificación estructural/manifest de entrega: consultar `tool/verify_phase10_impl25_contract.py`.
- Flutter analyze/test: **NO ejecutados**, SDK Linux offline no coincide con SHA256SUMS y gzip está incompleto/corrupto. Se exige ejecución local en Windows antes de aceptación.
- No hubo POST, transacción, depósito ni acción TESTNET.

## Criterios de aceptación diferidos

Faucet 6571 debe superar despliegue/aceptación operativa TESTNET antes de autorizar una sola reverificación de SCPROV1 ya `pending`; el operador verificará preflight SQLite read-only, mismo ID interno, mismo owner, mismo token/contrato/montos, un challenge original consumido y una auditoría de submit original. Después de un HTTP 200 `approved`, comparar `created_at` y `id` preservados, auditoría `token_registration_auto_reverified_6571`, `faucet_tokens.enabled=false`, publicación listed=true/curation=provisional, distribución=false y exclusión de `/api/v1/tokens`. No considerar el estado de publicación aceptado por una respuesta HTTP sola.
