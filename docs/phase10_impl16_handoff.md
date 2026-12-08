# SCAVIUM Wallet — Phase 10 impl16 — Historial de solicitudes de propietario

**Base exclusiva:** `scavium-wallet-10.impl15.1.implementado.zip` (ZIP completo). Faucet Implementación 26 PhaseX continúa de forma independiente; ninguna API no existente es consumida.

## Problema funcional y alcance

Hasta impl15.1, la respuesta de `POST /api/v1/wallet/tokens/register` se mostraba solo mientras la pantalla permanecía abierta. Después de un PIN, cambio de ruta o reinicio, no había un historial local del `request_id`. Se había observado un registro real de **SCTEST1** por Wallet en Testnet, con HTTP 202 y respuesta `pending`, pero eso no demuestra publicación, aprobación ni curaduría.

Esta implementación añade **Local registration history**, visible desde `My Faucet resources → Register ERC-20`, con registros de intentos **nuevos** por cuenta y Chain ID, y un botón para consultar el **catálogo público activo** a través del GET que ya existe. Es información local y de solo lectura. El backend sigue siendo la única autoridad sobre aprobación, publicación, habilitación y campañas.

**No es una sincronización retrospectiva:** el registro anterior de SCTEST1 no puede aparecer mágicamente, porque impl15.1 no guardó su respuesta y Faucet 6558 no ofrece en la Wallet un historial de owner registrations. El próximo contrato de consulta de propietario debe definirse y desarrollarse en el chat Faucet.

## Seguridad de persistencia

- El journal utiliza la clave nueva `owner_registration_journal_v1` en SharedPreferences; no contiene claves, PIN, firmas, challenge IDs ni pruebas de autorización.
- Se guarda un intento con resultado **incierto ANTES** de pedir la firma/desafío. Si falla la escritura, **no se firma ni se envía la solicitud**.
- Se almacena el ID, token, contrato, cuenta y cadena; cuando Faucet responde se incorpora el ID y estado devuelto. Este estado **no se actualiza automáticamente** con cambios posteriores del backend.
- Ante timeout, caída, respuesta perdida o fallo de persistencia: **no hay reintento automático**. El historial conserva la incertidumbre; un nuevo intento con el mismo token ID requiere una confirmación humana explícita si existe una solicitud previa no rechazada.
- JSON malformado o versión no reconocida **bloquean la operación**, sin reiniciar ni sobrescribir el historial.
- La consulta del catálogo compara **token ID + dirección ERC-20** y no usa permisos administrativos. Ausencia en el catálogo no implica rechazo.
- Este almacenamiento es complementario al diario de despliegues y al registro `My contracts`; no migra ni toca el almacenamiento seguro Windows/DPAPI.

## Verificadores históricos

El verificador histórico impl6 aún buscaba un texto literal retirado del UI hace varias iteraciones; ahora comprueba el mensaje actual sobre revisión y separación de curaduría. El verificador impl10 todavía suponía exactamente tres métodos con `int? chainId`; desde impl15 existe un cuarto método (`saveIfAbsent`) con la misma corrección de Chain ID. Se actualiza a una comprobación general por recuento y se registra el test histórico de watchlist en `.agent/commands.md`. No se modifican funcionalidades por esas adaptaciones.

## Archivos

- Nuevos: modelo `owner_registration_record.dart`, repositorio `owner_registration_journal.dart`, orquestador `owner_registration_recorder.dart`, widget `owner_registration_history_panel.dart`, test `owner_registration_journal_test.dart`, verificador `verify_phase10_impl16_contract.py` y documentos de continuidad.
- Intervenidos: `lib/core/constants/storage_keys.dart` y `lib/features/faucet/presentation/faucet_owner_screen.dart`.
- Sin cambios en Faucet, Solidity, firma de transacciones, contratos ya desplegados, red, fondos ni credenciales.

## Pruebas focales Windows

```powershell
flutter analyze
flutter test test/features/faucet/owner_registration_journal_test.dart
flutter test test/features/faucet/faucet_owner_integration_test.dart
flutter test test/lock_return_and_focus_test.dart
python tool/verify_phase10_impl16_contract.py
python tool/verify_phase10_impl15_contract.py
python tool/verify_phase10_impl15_1_presence.py
```

Evitar repetir la suite integral. Para prueba manual sin escribir en Faucet, entrar a `Register ERC-20`, comprobar que **Local registration history** está visible y que **Refresh** no requiere PIN ni firma. El registro SCTEST1 anterior puede seguir ausente hasta disponer del endpoint backend de historial; no repetir `Submit registration` para probar esta función. Las pruebas automáticas usan respuestas simuladas.

## Continuidad

- **Wallet impl17+:** cuando Faucet entregue su consulta de estado/historial de propietario, integrar autenticación, reconciliación y estados `provisional`, `curado`, `habilitado` sin confundirlos. Continuar campañas propias cuando los permisos estén aceptados. Valorar una precarga no invasiva de configuración del token verificado.
- **Faucet 6559+:** mantener diferenciadas publicación provisional inmediata tras verificación, curaduría posterior y habilitación de distribución; proponer GET de registros owner-scope sin poner firmas en URL.
- **Pendiente operativo:** aceptación de Wallet Windows con reinicios y DPAPI; test de registro real ya ocurrió, pero token SCTEST1 no se declara publicado ni habilitado por esta fase.
- Dependencias Flutter/Dart/plugins y MSIX: diferidas salvo seguridad crítica.
