# SCAVIUM Wallet Phase 10 — impl16.2 (correctivo focalizado de verificación)

**Fuente exclusiva:** `scavium-wallet-10.impl16.1.implementado.zip` completo aportado por el operador el 8 de diciembre de 2026.

## Validación de impl16.1 en el entorno Windows del operador

- `flutter analyze` pasó **sin incidencias** después de que el operador corrigiera dos advertencias `unnecessary_null_comparison` en `faucet_campaign_diagnostic.dart` (las correcciones están en el ZIP base).
- `flutter test test/features/faucet/faucet_campaign_diagnostic_test.dart` 7/7 PASS.
- `flutter test test/features/faucet/faucet_owner_integration_test.dart` 10/10 PASS.
- Verificador estructural impl16.1 tuvo 3 falsos negativos debidos a `dart format` que partió los parámetros `endpointPath: uri.path` y `httpMethod: 'GET'/'POST'/'PUT'` en líneas distintas. El reporte quedó en 15/18 pese a que las funciones reales conservaban metadatos sanitizados.
- Dos consultas fallaron de modo intermitente: HTTP 503 `wallet_proof_unavailable` desde `GET /api/v1/wallet/campaigns` con sendos `request_id` identificados. Un intento intermedio mostró cero campañas sin error. Ver detalle y correlación en `docs/phase10_impl16_2_faucet_diagnostic_handoff.md`.

## Intervención

- Se corrige `tool/verify_phase10_impl16_1_contract.py`: la comprobación ahora extrae y valida por separado los bloques HTTP GET, POST y PUT, tolera espacios y saltos de línea, exige que **todas** las parejas de metadatos utilicen únicamente `uri.path` y el método correcto, y rechaza `uri.toString()` y `uri.query`.
- Se añaden tests Python de aceptación de formato y rechazo de URI completa, query, método falso y metadatos omitidos.
- Se incorpora `tool/verify_phase10_impl16_2_contract.py`, además de continuidad y handoff independiente al chat Faucet.
- **Cero cambios** a archivos Dart de producción, Go, RPC, firma Wallet, claves, SQLite, almacenamiento DPAPI, contratos desplegados o estado del servidor Faucet.

## Comandos focalizados (Windows)

```powershell
python tool/verify_phase10_impl16_1_contract.py
python tool/verify_phase10_impl16_2_contract.py
python -m unittest discover -s test/features/faucet -p "test_*.py" -v
```

No hace falta repetir `flutter analyze` ni `flutter test` por este correctivo: no se cambió código Dart. No ejecutar nuevas campañas ni nuevos desafíos para probar solamente el verificador.

## Próximo hito

Faucet: investigar la causa real de `wallet_proof_unavailable` en los dos `request_id`, corregirla y demostrar respuestas HTTP 200 estables en `GET /api/v1/wallet/campaigns` sin degradar seguridad. Wallet: solo después, comprobar listado propietario y, cuando se autorice, la campaña SCTEST1 y su financiación ERC-20. El modelo de publicación provisional inmediata sigue independiente del flujo administrativo probado.
