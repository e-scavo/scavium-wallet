# SCAVIUM Wallet — Phase 10 impl14.1 (Windows native dialog / PIN)

## Base y defecto reproducido

Base: ZIP completo del operador `scavium-wallet-10.impl14.implementado.zip`.
La compilación Solidity 0.8.30 y su verificación reproducible ya habían sido aprobadas por el operador. Al abrir el selector nativo para cargar el JSON del artefacto, Windows provoca pérdida temporal de foco de la ventana Flutter (`inactive`). El `AppLifecycleGuard` original bloqueaba instantáneamente la sesión y GoRouter redirigía al PIN; el desbloqueo en `LockScreen` llevaba a Home, perdiendo la pantalla de despliegue. Esta implementación corrige el motivo principal, no cambia el comportamiento general de la ruta de desbloqueo.

## Cambios

- Nuevo `NativeFileDialogGuard` con ámbito por operación y excepción SOLO para `AppLifecycleState.inactive`, vigente mientras una operación nativa explícita de selección está pendiente y como máximo dos minutos.
- `hidden`, `paused` y `detached` siguen bloqueando inmediatamente y revocan el ámbito, incluso si hay un selector abierto.
- Un temporizador bloquea la Wallet al superar los dos minutos si la operación permanece pendiente. Al completarse, cancelarse o fallar se libera el ámbito en `finally`. No permite operaciones concurrentes que extiendan accidentalmente la excepción.
- Integración en los tres selectores existentes: JSON del despliegue ERC-20, importación de backup y exportación de backup con `getSaveLocation`.
- Se preservan las protecciones de acceso a claves, PIN, journal CREATE, API Faucet y semántica de firma y envío.
- Regresiones offline cubren inactividad legítima, abandono de foco sin selector, ocultación, expiración, error y cancelación del selector.

## Limitaciones y pruebas

El asistente no dispone de Flutter SDK ni Windows; el verificador Python es estructural, no sustituye al analizador de Dart ni a la prueba real de los diálogos nativos.

En Windows, sobre impl14.1:

```powershell
flutter analyze
flutter test test/native_file_dialog_lifecycle_test.dart
flutter test test/features/contracts/contract_deployment_acceptance_test.dart test/features/contracts/contract_deployment_repository_test.dart
python tool/verify_phase10_impl14_1_contract.py
```

Prueba manual **sin desplegar todavía**:

1. Abrir la Wallet desbloqueada y entrar en `My Faucet resources -> My contracts -> Create and deploy an ERC-20 token`.
2. Abrir selector JSON, seleccionar el artefacto verificado y comprobar que el formulario sigue en pantalla y se muestra `Artifact loaded` sin pedir PIN.
3. Reabrir selector y cancelar; comprobar que no bloquea ni navega a Home.
4. Sin selector abierto, cambiar a otra ventana: el PIN debe seguir requerido.
5. Minimizar Wallet mientras el selector está abierto: el PIN debe seguir requerido. (Si el SO no permite minimizar debido al modal, este caso se verifica por la prueba de ciclo de vida.)
6. Si una selección permanece pendiente más de dos minutos, se requiere desbloqueo al retornar.

No introducir dependencias nuevas, no alterar DPAPI, no reintentar transacciones ambiguas, ni ejecutar operaciones on-chain sin autorización explícita.
