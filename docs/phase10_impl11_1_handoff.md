# SCAVIUM Wallet — Phase 10 impl11.1 (correctivo focal)

**Fuente exclusiva:** `scavium-wallet-10.impl11.implementado.zip` entregado por el operador. Mantiene el código y los contratos Wallet/Faucet vigentes. No modifica Faucet ni redes.

## Incidencias comprobadas

- `flutter analyze`: `creation_with_non_type` en `app_router.dart:55` y `ambiguous_import` en `app_router.dart:63`. La implementación anterior sobrescribió por error `onboarding_screen.dart` con una **segunda clase `WalletEntryScreen`**, eliminando `OnboardingScreen`.
- `wallet_entry_small_viewport_test.dart`: `RenderFlex overflowed by 710 pixels`. El `SingleChildScrollView` estaba en el archivo equivocado; el `WalletEntryScreen` importado por router y test aún contenía un `Column` sin scroll.
- `tool/verify_phase10_impl11_contract.py`: `entry-scroll` FAIL (21/22), corroborando la causa anterior.
- Pruebas que sí pasaron, según el operador: 9 de seguridad de arranque, 3 de cuentas/respaldo. No implica aceptación Windows/DPAPI.

## Corrección aplicada

1. `lib/features/onboarding/presentation/onboarding_screen.dart`: restaurada exactamente la implementación `OnboardingScreen` de la base impl10.1 para preservar el flujo Intro → Welcome.
2. `lib/features/onboarding/presentation/wallet_entry_screen.dart`: scroll trasladado a **la pantalla realmente utilizada**, manteniendo las tres acciones Create/Import/Restore y sus destinos originales.
3. Prueba de widget ampliada: ambos tipos se compilan juntos y deben seguir siendo pantallas distintas; en ventana de 360×420 verifica ausencia de overflow y botón Restore visible e interactuable al desplazar.
4. Nuevo verificador estático específico del correctivo, más comando de ejecución en `.agent/commands.md`.

**No intervenido:** `app_router.dart` (la ruta era correcta), `bootstrap.dart`, almacenamiento seguro, DPAPI, backups, claves, contratos, cuentas y Faucet. Sin modificaciones de dependencias ni archivos productivos no relacionados.

## Verificación y aceptación

Los verificadores Python son inspecciones estáticas, no equivalen a `flutter analyze` ni a tests ejecutados. Para cerrar la regresión ejecutar:

```powershell
flutter analyze
flutter test test/wallet_entry_small_viewport_test.dart
flutter test test/wallet_startup_storage_safety_test.dart
flutter test test/app_route_category_test.dart
python tool/verify_phase10_impl11_contract.py
python tool/verify_phase10_impl11_1_contract.py
```

Se mantiene pendiente la aceptación de múltiples arranques reales Windows con **Wallet de prueba respaldada** y la investigación de DPAPI `CryptUnprotectData()`. No usar datos de cuentas con fondos y **nunca** borrar `flutter_secure_storage.dat` para intentar resolver los fallos.

**Próximo paso:** validar este correctivo sobre impl11 completo; solo después continuar las implementaciones funcionales y las pruebas Windows independientes.
