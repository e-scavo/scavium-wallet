# SCAVIUM Wallet — Phase 10 impl14.2 — verificador del selector nativo

## Fuente de verdad y diagnóstico

Base: ZIP completo del operador `scavium-wallet-10.impl14.1.implementado.zip` (589 entradas, integridad ZIP OK). En Windows, el operador obtuvo `flutter analyze` limpio, `native_file_dialog_lifecycle_test.dart` 6/6 PASS y pruebas de contratos 12/12 PASS. El verificador `verify_phase10_impl14_1_contract.py` dio 12/15: únicamente `artifact-dialog-scoped`, `restore-dialog-scoped` y `export-dialog-scoped` fallaron.

La causa fue un falso negativo del verificador, que buscaba la cadena literal `nativeFileDialogGuardProvider).runDialog(`. El código real correcto utiliza el formato multilínea de Dart: `ref` seguido de `.read(nativeFileDialogGuardProvider)` y `.runDialog(() => ...)`. Los tres diálogos utilizan el guard y su callback correspondiente.

## Impl14.2

- Corregido **solamente** el verificador Python histórico para tolerar espacios/saltos de línea, sin perder la exigencia de `ref.read(nativeFileDialogGuardProvider).runDialog(() => picker(...))`.
- Rechaza llamadas directas sin guard, proveedores diferentes, picker incorrecto y llamadas adicionales no protegidas.
- Añadidas diez pruebas Python focalizadas (tres pantallas reales, forma de una línea y casos negativos).
- No se cambia **ningún** archivo Dart de producción, no se cambian datos locales, PIN, claves, rutas, diario de transacciones, Solidity, firma o RPC. No se toca Faucet.
- Se preserva la restricción de dos minutos, `hidden/paused/detached` y el comportamiento de los tests Flutter de impl14.1.

## Verificación

```powershell
python tool/verify_phase10_impl14_1_contract.py
python tool/verify_phase10_impl14_2_contract.py
python -m unittest discover -s test/features/contracts -p "test_verify_impl14_1_picker_structure.py" -v
```

El asistente ejecutó 15/15 impl14.1, 3/3 impl14.2 y 10/10 nuevos tests Python, y el descubrimiento Python completo en `test/features/contracts` terminó 18/18. `flutter analyze` y las pruebas Flutter ya fueron ejecutadas por el operador sobre código Dart **idéntico**; no se repiten por esta corrección exclusivamente de Python.

## Aceptación manual Windows (sin desplegar)

1. Con la Wallet desbloqueada, abrir **My Faucet resources → My contracts → Create and deploy an ERC-20 token**.
2. Abrir el selector JSON, cargar el artefacto compilado y comprobar que permanece el formulario, sin solicitar PIN.
3. Reabrir y cancelar, comprobando que permanece la pantalla.
4. Sin selector abierto, cambiar el foco a otra aplicación: el bloqueo normal debe seguir vigente.
5. No confirmar CREATE ni enviar fondos durante esta prueba. Si el selector excede dos minutos debe bloquear por seguridad.

Si la selección sigue pidiendo PIN pese al verificador PASS, capturar el mensaje de Flutter y revisar el comportamiento de eventos del SO; no ampliar indefinidamente la excepción por inactividad. El compilado Solidity local ya fue verificado, pero el despliegue en Testnet aún no está aceptado en este corte.
