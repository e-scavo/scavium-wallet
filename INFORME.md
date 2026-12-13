# SCAVIUM Wallet Phase 10 impl24.1.1 - Auditoria focal de mutaciones inciertas

Fecha: 2026-12-13.

## Fuentes

- Unica base aplicada Wallet: `scavium-wallet-impl24.1.1.implementado.zip`.
- Contrato/codigo Faucet: `scavium-netgen-phaseX.impl26.iter6569.2.implementado.zip`.
- Toolchain offline verificada por SHA256: Flutter 3.41.5 / Dart 3.11.3.

## Alcance y prohibiciones respetadas

Inspeccion de codigo y ejecucion local aislada con `http.MockClient` y almacenamiento seguro simulado. No se hicieron llamadas a TESTNET, reclamos, depositos, nuevos contratos, mutaciones live, cambios SQL, retransmisiones ni operaciones de fondos. Las pruebas NO equivalen a una aceptacion real de fallos de red en TESTNET.

## Hallazgos de codigo

1. `FaucetOwnerMutationJournal.prepare` conserva una sola intencion por owner+chain+base; verifica el digest y falla cerrado si se intenta enviar otra intencion con clave distinta. La escritura durable ocurre antes de pedir un nuevo challenge.
2. `FaucetOwnerCatalogRepository.submit` vuelve a cargar la intencion original para comparar el digest antes de enviar el HTTP. Solo elimina el journal tras un `200` cuyo JSON es `status:ok` y `replayed:boolean` validado.
3. `retrySaved` reutiliza la intencion, payload, ruta, metodo y `request_key` persistidos, solicitando un challenge fresco. No genera una nueva clave. El panel requiere confirmacion explicita del operador y valida bloqueo/cuenta activa.
4. Faucet 6569.2 persiste un recibo por `(owner_address,request_key)` junto a un hash de solicitud y estado materializado, y retorna `replayed:true` cuando el estado coincide. El reintento no vuelve a aplicar el cambio. Si el recurso cambió entre tanto, puede retornar conflicto `409`: Wallet conserva la intencion, correctamente, para conciliacion humana.
5. En las operaciones de invitaciones, la intencion incluye un secreto; el journal utiliza secure storage, y el panel de recuperacion no muestra los secretos ni los mensajes firmados.

## Ejecuciones verificadas

- Suite original `faucet_owner_catalog_6569_test.dart`: 9/9 PASS.
- Nuevas pruebas focales `faucet_owner_mutation_uncertain_acceptance_test.dart`: 10/10 PASS.
- Dos pasadas conjuntas: 19/19 PASS en cada una.
- `flutter analyze --no-pub`: No issues found.
- ZIP original impl24.1.1: CRC PASS, SHA256 `a9c1601026dc853229625b130351a981855c6089e94704e6303368371db0af1a`.

### Casos nuevos

1. PUT de metadatos: commit simulado y perdida HTTP por timeout, reinicio, reintento exacto.
2. POST crear invitacion: mismo escenario.
3. POST deshabilitar invitacion: mismo escenario.
4. POST agregar allowlist: mismo escenario.
5. POST eliminar allowlist: mismo escenario.
6. Caida de conexion despues de commit: conserva intencion y reintenta igual.
7. Falla al borrar la entrada del journal despues del ACK: el reintento idempotente permite completar el borrado.
8. Conflicto de estado al recuperar (HTTP 409): la intencion permanece bloqueada; no se crea reemplazo.
9. Error de challenge despues de persistir, antes de mutar: reintento exacto posible; solo una mutacion.
10. Cuenta activa cambiada tras firmar challenge: ninguna mutacion enviada, journal conservado para recuperacion.

Cada prueba verifica ausencia de doble efecto en el servidor simulado y, donde corresponde, identidad exacta de request_key, payload y challenge renovado. Aislamiento de journal por owner y chain comprobado.

## Decision

No se detecto una regresion que exija una subimplementacion correctiva; se mantiene como fuente de verdad la Wallet impl24.1.1. La prueba Dart adjunta es evidencia reproducible para incorporar en un futuro incremental consolidado. NO aplicar este paquete como ZIP incremental ni mezclarlo con el proyecto Faucet.

## Limites / pendientes

- No se ejercito un fallo HTTP real ni se forzo una mutacion en TESTNET.
- En un `409` por divergencia de estado, no borrar el journal ni regenerar el request_key: escalar a conciliacion operativa.
- Validacion real de publicacion provisional de un token nuevo, tras autorizacion expresa, sigue pendiente.
- Mejoras de UI/UX de confirmaciones y refresco automatico, controles por scope y posible exportacion de invitaciones se agruparan posteriormente.

## Reproduccion opcional (entorno local con Flutter verificado)

```powershell
flutter analyze
flutter test test/features/faucet/faucet_owner_catalog_6569_test.dart test/features/faucet/faucet_owner_mutation_uncertain_acceptance_test.dart
```

La prueba nueva no forma parte del ZIP aplicado impl24.1.1. Si se quiere reproducir sobre el repositorio, copiarla a `test/features/faucet/` para una rama de pruebas y no actualizar los manifests oficiales hasta la siguiente entrega consolidada.
