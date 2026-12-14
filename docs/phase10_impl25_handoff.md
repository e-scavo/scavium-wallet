# SCAVIUM Wallet — handoff Phase10 impl25 (Windows Desktop / Faucet 6571)

**Base exclusiva:** `scavium-wallet-impl24.1.1.implementado.zip` (a9c1601026dc853229625b130351a981855c6089e94704e6303368371db0af1a).
**Referencia externa:** `scavium-netgen-phaseX.impl26.iter6571.implementado.zip` (58d917571ec5e34556f6b921f1b7f924bfecbee648fdef1c676ba4ff9975290f).
Este incremental solo modifica Wallet. No incluye ni altera Faucet.

## Aplicación

Aplicar el ZIP `scavium-wallet-10.impl25.incremental.zip` sobre el repositorio Wallet impl24.1.1 aplicado; no descomprimirlo sobre una base anterior ni reemplazar `OwnerRegistrationJournal`, secure storage o claves. El ZIP contiene exclusivamente los archivos agregados/modificados, con prefijo `scavium-wallet/`.

## Pruebas Windows antes de operar

```powershell
python tool/verify_phase10_impl25_contract.py --check-delivery
python test/features/faucet/test_verify_impl25_contract.py
flutter analyze
flutter test test/features/faucet/faucet_registration_reverify_6571_test.dart
flutter test test/features/faucet/faucet_owner_catalog_6569_test.dart test/features/faucet/faucet_owner_integration_test.dart
flutter test test/features/faucet/faucet_owner_responsive_test.dart
```

No se debe interpretar el PASS estático como equivalente a los tests Flutter. Esas pruebas no pudieron ejecutarse aquí porque el SDK offline presente no superó integridad ni pudo descomprimirse.

## UI y recuperación

En `My Faucet resources -> My tokens -> Load my registrations`, un registro `pending` con economía completa muestra un botón `Reverify existing registration (6571)`. Su confirmación muestra el **ID interno**, contrato y cantidades exactas. No se solicita challenge para reverificar hasta después de confirmar. El servicio hace un GET autenticado de preflight, guarda un journal **cifrado** e inmutable, solicita nuevo challenge y envía **una única** reverificación.

Ante HTTP 503, timeout, EOF, 409, respuesta 200 inválida, cierre o cambio de cuenta, el journal permanece sin resolver. Después de reabrir, cargar registros recupera el journal; `Recover saved reverify (read-only)` hace únicamente GETs con challenges frescos, comprueba los datos originales y resuelve si encuentra el mismo ID `approved`. Nunca reenvía POST. Un resultado `pending` bloquea otra reverificación hasta revisión.

La pantalla no aprueba administrativamente, no permite editar la economía histórica y no habilita distribución. El registro histórico del 14/12, su request ID y la consulta de publicación existente no se modifican.

## Puerta operativa

**NO ejecutar una reverificación real en TESTNET todavía.** Faucet 6571 se confirmó DEV pero falta evidencia del despliegue/aceptación TESTNET y autorización independiente del propietario. El operador deberá dar consentimiento explícito posterior para el **registro interno existente**, no para el token ID. No repetir POST de registro, no desplegar otro contrato, no tocar balances, SQLite, campañas, invitaciones ni claims. El botón en la versión integrada no constituye permiso operativo.

Al aceptar real: revisar previamente documentación Faucet 6571, registro pendiente, contrato/owner/economía, challenge original consumido, auditoría única y ausencia de token/publicación; confirmar backend actual, health/ready, proxy. Tras una sola reverificación autorizada, revisar GET autenticado, catálogo público provisional/no-distribuible, journal después de reinicio y evidencia SQLite/auditoría read-only. Si `pending` o resultado incierto: detener, recuperar por GET, pasar nuevo Request ID a Faucet. Nunca reiterar por error.

Si el challenge o firma fallan antes de iniciar el POST, el journal conserva la anotación `not_sent` sin bloqueo permanente: una nueva acción humana explícita puede volver a solicitar un challenge nuevo. Si el POST llegó a iniciarse, la incertidumbre exige recuperación GET y nunca autoriza otro envío automático.
