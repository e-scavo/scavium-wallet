# SCAVIUM Wallet Phase 10 impl25 — Faucet 6571 pending-registration reverify

**Fuente única:** ZIP completo aplicado `scavium-wallet-impl24.1.1.implementado.zip`, SHA256 `a9c1601026dc853229625b130351a981855c6089e94704e6303368371db0af1a`.
**Contrato de referencia:** ZIP completo Faucet impl26 6571, SHA256 `58d917571ec5e34556f6b921f1b7f924bfecbee648fdef1c676ba4ff9975290f`.
**Estado de Faucet al comenzar:** aceptado DEV; no aceptado/desplegado en TESTNET.

## Objetivo único
Permitir que el propietario reverifique explícitamente el registro existente `pending` (ID interno retornado por GET), conservando el POST y los journals de registro históricos. No se repite el registro original ni se crea otro token.

## Invariantes
1. Challenge HTTP 20s; POST registro y POST reverify HTTP 40s; resto de Faucet conserva timeout general 15s.
2. `POST /api/v1/wallet/tokens/register`: respuesta Go exportada HTTP 202, `pending` válido.
3. `POST /api/v1/wallet/token-registrations/{registration_id}/reverify`: cuerpo exacto de tres campos; nuevo challenge y firma; respuesta HTTP 200 DTO lower-case.
4. El `registration_id` es el ID interno desde el GET autenticado paginado, NUNCA `token_id` ni el Request ID HTTP.
5. Preflight GET autenticado y comparación estricta de token, contrato, fecha de creación y economía antes de firmar.
6. Journal seguro exclusivo de reverificación, persistido antes de pedir la firma. No guarda firma, challenge ni credenciales. Mantiene historial de operaciones resueltas; operación incierta bloquea otras reverificaciones.
7. Si la respuesta se pierde, la recuperación es GET autenticado con challenge nuevo; **no** se repite el POST automáticamente ni por botón de recuperación.
8. Se verifica la identidad/economía original también sobre un ACK exitoso; se conserva el journal original `OwnerRegistrationJournal` sin cambios.
9. UI solamente ofrece reverificación de `pending` con campos 6570+ completos, confirmación visible e intervención humana. No hay petición automática en `initState`, navegación, carga o reinicio.
10. No tocar Faucet, SCTEST1, financiación, campañas, claims, CREATE, Mainnet ni almacenamiento histórico.

## Validación local
Consultar `.agent/commands.md` y `docs/phase10_impl25_handoff.md`; usar fixtures y mocks. La aceptación TESTNET requiere despliegue confirmado de Faucet 6571 y autorización independiente del propietario. El código instalado no concede esa autorización.

## Nota sobre el entorno de creación
Se ejecutó `dart format` contra los seis fuentes Dart. El SDK Flutter Linux dividido disponible aquí no superó el SHA256 histórico y la reconstrucción gzip falló, por lo que `flutter analyze` y `flutter test` no se consideran ejecutados en este entorno. Ejecutarlos en Windows antes de aplicar como base de aceptación.
