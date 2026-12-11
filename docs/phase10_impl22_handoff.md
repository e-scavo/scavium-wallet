# SCAVIUM Wallet Phase 10 impl22 — handoff TESTNET 6567

## Base y alcance
Faucet 6567 (operativo según operador) publica `claim_admission.version=6567`, `policy=captcha_or_wallet_proof`, `signed_api_enabled=true`, `web_captcha_required=true`, `platform_attested=false`. La política es del servidor; no hay switch obligatorio de compilación nuevo. Preservar el mecanismo firmado existente y controles del servidor. No cambiar binario/config Faucet, ni depósitos, journals financieros, presupuestos o campaña para aplicar impl22.

## Aceptación preparatoria de sólo lectura
1. Aplicar ZIP incremental sobre la fuente completa impl21.3.1. Ejecutar verificador, analyze y tests focales de `.agent/commands.md`.
2. Abrir Wallet normalmente en Windows con `flutter run -d windows`. Seleccionar TESTNET y una cuenta receptora distinta del owner `0x22D35D752A4204CC58E3FA93E944A8cceD35c310`; la usada en la prueba anterior fue `0x3c6Ac9a74F72b467b5CAB7c8c81a6Dba6B102a9E`. Confirmar dirección en pantalla. No exponer claves ni seed.
3. Abrir Faucet público, no My Faucet resources. Verificar `Signed Faucet admission available. No CAPTCHA required for this request.` y ausencia de campo CAPTCHA. Si no aparece, `Refresh admission policy`; no forzar modo ni modificar headers.
4. Seleccionar explícitamente `SCTEST1 (ERC20) · sctest1`, introducir `sctest1-pilot-1`, pulsar `Check public campaign compatibility`. Debe indicar elegible; si no, investigar antes de seguir. Verificar que la cuenta no tenga un reclamo previo incierto (historia Faucet) y que el ledger siga siendo el esperado.
5. Pulsar `Review Faucet claim`. Revisar 1 SCTEST1, chain ID 1987374788, receptor, contrato, campaña, `Admission: Signed wallet proof (no CAPTCHA)` y clave de intención. **Cancelar o detenerse en el diálogo.** Esta etapa no emite challenge ni POST de claim. La autorización del despliegue no autoriza el pago.

## Posterior aceptación operativa (requiere autorización separada)
Confirmar una única intención, sólo si el operador autoriza expresamente. Guardar evidencia segura de HTTP, request ID, UTC, claim ID y estado. HTTP 202 es admisión, no confirmación. Si hay timeout/503/500/409 o respuesta inconsistente, no repetir con otra clave. El journal conserva la clave y digest incluso después de reiniciar; revisar historial y, si corresponde y con autorización, recuperar la misma intención con `Review original claim (same key)` y `Confirm same-key recovery`. La revisión mantiene verificaciones actuales; si la campaña ya no es elegible, esa recuperación por POST permanece bloqueada y requiere conciliación operativa de sólo lectura. No borrar storage ni modificar SQLite para desbloquearlo.

Leer `GET /api/v1/claim/{claim_id}` cuando exista ID, sin POST adicional; comprobar estado final, TX y recibo canónico en R01/R02 y el evento ERC-20 exacto de 1 SCTEST1, saldo receptor, consumo de token y gas real. Correlacionar con ledger owner antes/después, reservas pendientes, y estado de campaña. No presentar estado `received`/`queued` como pago. No iniciar segundo reclamo hasta concluir la aceptación.

## Límites
- Web no adquiere un CAPTCHA integrado en este corte; conserva entrada manual histórica cuando CAPTCHA es requerido. No hay excepción Web ni elusión del veto de navegador; la resolución Turnstile embebida se difiere y requiere aceptación propia. Android/macOS/Linux/iOS no se compilan ni prueban en dispositivo aquí.
- El journal de reclamos usa secure storage, una intención pendiente conservadora por Wallet y última respuesta reconocida; no es historial completo. Serialización dentro del proceso, no coordinación multiinstancia distribuida. El digest enlaza red, endpoint, cuenta, selección, token, contrato, importe, campaña y metadata revisada; no persiste credenciales. Backend sigue siendo autoridad.
- No se ejecutan operaciones reales; la aceptación de pago y conciliación post-claim siguen pendientes.
