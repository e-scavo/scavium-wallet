# Phase 10 impl11.1 — corrección focal de pantallas onboarding / wallet entry

Fuente única: ZIP completo impl11 recibido. El error `OnboardingScreen isn't a class` y la importación ambigua se deben a que impl11 puso `WalletEntryScreen` en `onboarding_screen.dart`. El error `RenderFlex` se debe a que el scroll fue colocado en esa clase duplicada, no en la pantalla real `wallet_entry_screen.dart`.

Acciones ya implementadas en impl11.1:
- Restaurar `OnboardingScreen` como tipo propio, preservando la bienvenida y las rutas.
- Poner scroll en `WalletEntryScreen` real, manteniendo las tres acciones.
- Ampliar prueba de widget para tipos separados, viewport 360×420 y botón Restore alcanzable.
- Verificación focal independiente y documentación; sin intervenir DPAPI/secure storage ni Faucet.

Aceptación restante: `flutter analyze`, `flutter test test/wallet_entry_small_viewport_test.dart`, regresión startup y el verificador histórico impl11. No confundir verificadores estáticos con ejecución de Flutter.
