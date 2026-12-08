# SCAVIUM Wallet — Phase 10 impl16.1 — Diagnóstico seguro de campañas

**Base exclusiva:** `scavium-wallet-10.impl16.implementado.zip` completo. Esta es una intervención focalizada de Wallet; no modifica ni despliega Faucet.

## Motivo

En Windows Desktop, la consulta del propietario a `GET /api/v1/wallet/campaigns` devolvió anteriormente HTTP 503 y Wallet solo mostraba `The Faucet is unavailable`. Los dos códigos de error que deben diferenciarse en Faucet Implementación 26 / 6558 son:

- `wallet_proof_unavailable`: error en el servicio de verificación de pruebas firmadas (puede incluir almacenamiento de desafíos).
- `owner_campaigns_unavailable`: error de disponibilidad del servicio de campañas (no determina por sí solo si falla un adaptador, una operación SQLite o una cancelación).

El handler HTTP del Faucet 6558 devuelve `ErrorEnvelope` con `code`, `message`, `details` y `request_id`; Wallet ya mapeaba `code` y `statusCode`, pero no conservaba el identificador de correlación ni mostraba una salida segura en la pantalla de campañas.

## Implementación

- Las excepciones `FaucetException` ahora conservan opcionalmente `requestId`, `endpointPath` y `httpMethod`, preservando las clases y firmas existentes mediante parámetros nombrados opcionales.
- `FaucetClient` extrae únicamente el `request_id` superior con formato permitido (32 caracteres hexadecimales o fallback numérico), y solo conserva `uri.path`, **nunca `uri.toString()` ni parámetros de consulta**.
- En `My Faucet resources → My campaigns`, cada error produce un panel **Campaign request diagnostic (safe to share)** y el botón **Copy safe diagnostic**. En compilaciones debug también se registra exclusivamente el reporte depurado en la consola.
- El reporte contiene: fecha UTC, operación HTTP con ruta pública canonizada, estado HTTP (si hubo respuesta), código interno validado, `request_id` y tipo general de fallo. No contiene firma, clave privada, seed, PIN, wallet address, challenge ID, mensajes arbitrarios del backend, detalles ni URL completa.
- Si un proxy devuelve HTTP 503 con HTML o sin un `code` JSON, aparece `Backend code: not_provided`. **No se inventa una causa.** En ese caso usar UTC y logs del proxy/Faucet.
- La pantalla distingue `POST /api/v1/wallet/challenge` de `GET /api/v1/wallet/campaigns`; consultar campañas consume un desafío de un solo uso, pero este cambio no agrega ningún reintento automático.
- El reporte es **temporal**, visible solo en la pantalla de campañas; no guarda logs, firmas ni diagnósticos en SharedPreferences ni en secure storage.

## Pruebas focales Windows (sin repetir suite general)

```powershell
flutter analyze
flutter test test/features/faucet/faucet_campaign_diagnostic_test.dart
flutter test test/features/faucet/faucet_owner_integration_test.dart
python tool/verify_phase10_impl16_1_contract.py
```

Para reproducir el problema con el backend ya operativo: iniciar Wallet Windows → **My Faucet resources → My campaigns → Load my campaigns** una sola vez. Si falla, copiar exclusivamente el contenido de **Copy safe diagnostic** y compartirlo en el chat Faucet, junto con la fecha. **No** pegar la URL completa, solicitudes HTTP, el challenge, firmas, headers sensibles ni logs de red sin depurar. Si la lista carga con 0 campañas, es una respuesta válida y no debería presentarse un diagnóstico de error.

## Límites

- No se ejecutó Flutter ni Dart dentro del entorno de preparación del ZIP; los chequeos estructurales no sustituyen `flutter analyze` o pruebas en Windows.
- No se realizaron solicitudes live, mutaciones ni transacciones. Este corte **no resuelve** el HTTP 503 del backend: permite identificar su rama y su request ID de manera segura.
- Aprobación y publicación de `sctest1` ya quedaron verificadas en la línea Faucet; campañas propias y distribución ERC-20 siguen pendientes de aceptación operacional.
- Próxima intervención Faucet: diagnosticar con el request ID si corresponde a `wallet_proof_unavailable`, `owner_campaigns_unavailable` o un 503 sin `code` por proxy. No modificar ambos repositorios en este corte.
