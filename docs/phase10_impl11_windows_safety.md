# SCAVIUM Wallet — Phase 10 impl11: arranque y persistencia Windows

**Base exclusiva:** ZIP completo `scavium-wallet-10.impl10.1.implementado.zip` aportado por el operador. Se mantienen los contratos Faucet Phase 30/6558 y la numeración de Wallet independiente.

## Evidencia y alcance

El operador comunicó `flutter analyze` limpio y `flutter test` **126/126 PASS** sobre impl10.1. Son resultados del corte anterior, no de impl11.

Incidentes reportados desde ejecuciones Windows de impl8/impl9:

1. `Zone mismatch`: `ensureInitialized()` corría fuera de la zona de `runApp`.
2. `RenderFlex overflowed by 25 pixels` en onboarding `WalletEntryScreen`.
3. DPAPI `CryptUnprotectData()` y `Delete corrupt file: .../flutter_secure_storage.dat`. No debe interpretarse automáticamente como una race; el plugin 3.1.2 tiene incidencias conocidas de concurrencia y también hay posibles problemas de perfil/DPAPI/corrupción.

## Cambios realizados en impl11

- **Arranque**: binding y `runApp` dentro de la misma zona. Comprobación previa de conservación del archivo cifrado en Windows, antes del primer acceso del plugin. Ante fallo de comprobación, pantalla de suspensión segura, no onboarding.
- **Windows DPAPI**: snapshot de bytes cifrados (sin descifrar, sin imprimir datos) en `scavium-dpapi-recovery/pre-read-*.dpapi` bajo el directorio de datos de la misma aplicación. Copia verificada, sin sobrescribir una instantánea previa, sin restauración automática. Si existe snapshot pero desapareció el archivo principal, se bloquea el acceso.
- **Accesos a secure storage**: serialización de operaciones (incluido `writeAndVerify`) entre instancias de `SecureStorageService` del mismo proceso; ante cualquier excepción se bloquean todas las operaciones posteriores de la sesión. Esto **mitiga** intercalados locales pero no controla otros procesos Windows que accedan al mismo archivo.
- **Carga de Wallet**: un marcador `wallet_created` previo o metadatos incompletos/ilegibles no conducen a «crear Wallet». Si falta información indispensable se muestra el error seguro y nunca se limpian automáticamente indicadores de acceso. Se compara la dirección base guardada con la derivada de la clave o frase al cargar el perfil.
- **Multicuenta**: formatos corruptos generan error, no migración silenciosa a cuenta única. Las lecturas de un perfil multicuenta sano no reescriben los metadatos sin necesidad.
- **UI**: pantalla de error con orientación no destructiva; contenido de `WalletEntryScreen` desplazable para ventanas de poca altura.

## Riesgos restantes / no aceptado operativamente

- La dependencia fijada sigue siendo `flutter_secure_storage: ^9.2.4` con implementación `flutter_secure_storage_windows 3.1.2` en `pubspec.lock`. La familia de versiones 4.2.1/4.2.2 incluye arreglos de concurrencia, pero no se aplica ahora una actualización mayor no ensayada del conjunto de plugins, que también afecta compatibilidad y posible migración de Android. No afirmar que la falla DPAPI desapareció.
- Una copia DPAPI **no sustituye** la recovery phrase ni el backup cifrado independiente y puede no descifrarse fuera del usuario/perfil Windows original. Si la clave DPAPI ya se perdió, copiar el archivo no la recupera.
- No se ejecutó Flutter, Dart, Windows DPAPI, pruebas de escritorio ni suites pesadas en este entorno. La aceptación requiere ejecutar tests focales y múltiples arranques reales, sin billeteras financiadas y con datos previamente respaldados.
- La recuperación automatizada de snapshots está **prohibida**: no se restaura ni elimina `flutter_secure_storage.dat` desde código. Nunca compartir `*.dpapi`, private keys, seeds o contraseñas.
- Una instalación afectada por errores anteriores puede haber perdido el original antes de impl11; impl11 no reconstituye secretos ya eliminados.

## Validación focal del operador

```powershell
flutter analyze
flutter test test/wallet_startup_storage_safety_test.dart
flutter test test/wallet_entry_small_viewport_test.dart
flutter test test/accounts_screen_test.dart test/backup_recovery_warning_test.dart
python tool/verify_phase10_impl11_contract.py
```

**Prueba manual Windows**: Antes de ejecutar la app, hacer un respaldo privado de `%APPDATA%\\SCAVO Technologies\\SCAVIUM Wallet` y confirmar un backup de recuperación verificable. Ejecutar en el mismo usuario interactivo (sin elevar/cambiar la cuenta), inspeccionar reinicios de una wallet de prueba, cambios de cuenta, crash/restart, y reportar únicamente códigos de error no secretos. No copiar los archivos DPAPI al repositorio, ZIP ni chat.

**Sin autorización para**: transacciones reales, despliegues de contratos, reset de wallet, borrado del archivo DPAPI, migraciones automáticas ni cambios en Faucet.
