# SCAVIUM Wallet — Phase 10 impl15.1 — Correctivo de archivo de prueba faltante

**Base exclusiva:** ZIP completo `scavium-wallet-10.impl15.implementado.zip` recibido el 8 de diciembre de 2026.

## Hallazgo

El árbol de usuario omite exactamente `test/lock_return_and_focus_test.dart` respecto del incremental impl15 entregado. El archivo sí figuraba en el manifiesto original de impl15, pero no está presente en el ZIP completo. No se determinó la causa de la omisión. El respaldo excluye `*.log`, pero **no excluye** ese archivo Dart mediante los patrones actualmente incluidos en `zip_etapa_limpio.excludes`.

El verificador histórico `tool/verify_phase10_impl15_contract.py` abortaba con `FileNotFoundError` por esta omisión. Los demás archivos del incremental impl15 están presentes en el ZIP completo, aunque algunos fueron reformateados por Dart.

## Corrección

- Restaurado `test/lock_return_and_focus_test.dart` desde el incremental impl15 original, sin alterar su contenido.
- Añadido `tool/verify_phase10_impl15_1_presence.py`: chequeo de **existencia**, basado en el manifiesto histórico `docs/phase10_impl15_manifest.sha256`, tanto en el árbol local como opcionalmente en un ZIP completo exportado. No compara los SHA256 históricos de archivos que el usuario pudo haber reformateado.
- Actualizadas la continuidad y las instrucciones de pruebas. **No se modifica ningún Dart de producción**, ni el Faucet, ni los datos persistidos, ni claves o firmware.

## Verificaciones ejecutadas en el entorno de trabajo

- ZIP base e incremental original: integridad `testzip()` OK.
- Comparación de entradas del incremental contra ZIP completo: un solo archivo ausente, el test restaurado.
- `python tool/verify_phase10_impl15_contract.py`: **25/25 PASS** tras restaurar el archivo.
- `python tool/verify_phase10_impl14_1_contract.py`: **15/15 PASS**.
- Verificación de presencia local y en ZIP reconstruido: PASS.
- Flutter/Dart no disponibles en este entorno. No se debe afirmar que el nuevo test widget pasa antes de ejecutarlo localmente.

## Pruebas focales en Windows

```powershell
flutter analyze
flutter test test/lock_return_and_focus_test.dart test/native_file_dialog_lifecycle_test.dart
python tool/verify_phase10_impl15_contract.py
python tool/verify_phase10_impl15_1_presence.py
```

Para validar un nuevo ZIP completo antes de enviarlo (sustituir la ruta):

```powershell
python tool/verify_phase10_impl15_1_presence.py --zip "..\scavium-wallet-10.impl15.1.implementado.zip"
```

No hace falta repetir los tests de contratos que ya pasaron en impl15, ni ejecutar la suite integral. Conservar los temas de aceptación manual de navegación/foco y verificación Faucet como pendientes separados.
