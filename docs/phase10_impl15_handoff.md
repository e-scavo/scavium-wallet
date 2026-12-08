# SCAVIUM Wallet — Phase 10 impl15 — Handoff

Base única: `scavium-wallet-10.impl14.2.implementado.zip` (ZIP completo entregado por el operador el 8 de diciembre de 2026). Faucet Implementación 26 PhaseX continúa en otro chat; este incremento **no modifica Faucet**, ni envía transacciones, ni altera claves.

## Bloques implementados

1. **De un deployment confirmado a My contracts.** Tras una transición real a `confirmed` en el coordinador, `ContractDeployScreen` invoca `ConfirmedDeploymentTracker`: lectura ERC-20 on-chain, `totalSupply` y verificación estricta de CREATE, red, cuenta, metadatos, código y propietario. Usa `saveIfAbsent`, serializado y conservador. No se interpreta el owner hint como prueba de autorización del Faucet. No sobrescribe registros existentes ni storage corrupto. Para entradas confirmadas anteriores existe el botón manual **Save to My contracts** en el diario. Este botón también permite retomar la sincronización si falló la escritura inicial, sin retransmitir CREATE. No se vuelve a crear un registro borrado simplemente por entrar a la pantalla de despliegue. Registrar en Faucet sigue siendo una operación firmada **separada**.
2. **Retorno de navegación después de PIN/biometría.** El router conserva en memoria el último destino de una lista explícita de rutas de lectura/administración no transaccional; al desbloquear restaura esa ruta, sin reenviar automáticamente transacciones, firmas ni respaldos. Las rutas sensibles, desconocidas o con parámetros no se restauran: se vuelve a Home. La selección de la pestaña en My Faucet resources se conserva durante la sesión. Los formularios de un modal de Navigator (incluyendo la ventana de creación de contratos) NO se restauran automáticamente; el diario sigue disponible para consultar operaciones inciertas.
3. **Capturas en Windows.** La pérdida de foco de corta duración (hasta 2,2 s) en rutas de bajo riesgo (excluyendo Settings, cuentas, PIN, respaldo, envío y firma) es tolerada para permitir capturas con Print Screen, sin presentar PIN. Se sigue bloqueando inmediatamente al ocultar, pausar o separar la aplicación, o en rutas sensibles. Un cambio de ventana que dure más de 2,2 s bloquea. Un selector nativo sigue usando su guardia específica y acotada de impl14.1. No se garantiza capturar una selección lenta en herramientas externas ni se implementó ningún mecanismo de prevención absoluto de screenshots.

## Pruebas focales nuevas

- `test/features/contracts/confirmed_deployment_tracker_test.dart`: inserción única, propiedad de cadena/cuenta, rechazo de supply/CREATE, registros previos y JSON corrupto.
- `test/lock_return_and_focus_test.dart`: rutas permitidas/prohibidas, regreso seguro, foco corto vs largo, ocultación, rutas sensibles.
- `tool/verify_phase10_impl15_contract.py`: guardarraíles estructurales. Se adaptó `tool/verify_phase10_impl14_1_contract.py` al nuevo modelo de foco acotado (antes exigía bloqueo inmediato para todo `inactive`); su prueba de bloqueo continúa exigiendo límite temporal y bloqueo inmediato en `hidden/paused/detached`. **Son comprobaciones estáticas, no equivalen a `flutter analyze` ni a una aceptación Windows.**

```powershell
flutter analyze
flutter test test/features/contracts/confirmed_deployment_tracker_test.dart test/features/contracts/contract_deployment_acceptance_test.dart
flutter test test/lock_return_and_focus_test.dart test/native_file_dialog_lifecycle_test.dart
flutter test test/features/faucet/tracked_contract_repository_test.dart
python tool/verify_phase10_impl15_contract.py
```

## Aceptación manual sugerida (solo lectura)

- Con una cuenta Testnet respaldada y contrato previamente confirmado, entrar a `My Faucet resources → My contracts → Create and deploy`, consultar el diario. Si el contrato fue confirmado antes de impl15, seleccionar **Save to My contracts**; la entrada debe aparecer en My contracts sin repetir despliegue. Si ya fue guardado, no se duplica.
- En My Faucet resources, intentar Print Screen y volver al foco antes del periodo de gracia. Probar luego minimizar/ocultar: debe bloquear. Tras PIN debe regresar a My Faucet resources y a la pestaña anterior, **sin reanudar automáticamente la confirmación de transacciones**.
- Probar que en Signing/PIN/Backup no exista gracia de foco.

## Estado y dependencias

- SCTEST1: el operador demostró desplegarlo y registrar una solicitud en Faucet Testnet; backend HTTP 202 no prueba publicación pública, curation ni distribución. Esa verificación se sigue realizando en el chat Faucet, sin anticipar resultados.
- Persistencia DPAPI: se observaron reinicios saludables; no declaramos cerrado el escenario de fallo/recuperación. No tocar el almacén seguro.
- La mejora del selector nativo impl14.2 y las pruebas Flutter previas se preservaron. Las APIs de token y campaña no cambiaron.
- No se actualizaron versiones Flutter/Dart/plugins ni MSIX; queda diferido salvo necesidad crítica.
