# Wallet Phase 10 impl24.1.1 — Auditoria de regresion Windows

## Base y sintomas

Fuente unica: `scavium-wallet-impl24.1.implementado.zip` SHA256
`0b09647b0da2bb73887860deb5d3cec705b29dfcff61d6df1746799f15d2bed8`,
749 archivos, CRC PASS. El operador reinicio/recompilo Wallet Windows en
`My Faucet resources` y obtuvo aserciones repetidas:

- `Controller's length property (3) does not match the number of tabs (4)`.
- `Controller's length property (3) does not match the number of children (4)`.

`faucet_owner_screen.dart` contiene `DefaultTabController(length: 3)`, pero
impl24 agrego `My tokens` como cuarta entrada en ambos widgets. Es una
regresion de codigo, no un fallo de compilacion. La salida `flutter analyze`
limpia y las pruebas previas no cubrian este montaje real.

## Reproduccion y solucion

La nueva prueba Flutter de widget, ejecutada sobre el codigo original de
impl24.1, fallo primero con assertion de `TabController` por indice 3 al
restaurar la cuarta pestana. Tras corregir la fuente, paso para las cuatro
pestanas a tamanos 1280x900, 920x640, 650x430 y 460x310 y vuelta a 920x640.
El mock prohibe conexiones HTTP y firmas del propietario. Un segundo
caso cubre un journal de mutacion no resuelto: incluso a 460x310 se puede
desplazar hasta el control de recuperacion mientras quedan accesibles las
pestanas.

El cambio de produccion:
- Una lista `const _ownerTabs` alimenta `DefaultTabController.length` y
  `TabBar.tabs`, eliminando la discrepancia al incorporar una nueva pestana.
- Se acota el indice restaurado y se conserva la memoria de navegacion.
- Un `LayoutBuilder` limita la altura de cabecera y mantiene scrollable el
  panel de journal del propietario, con cuerpo de pestana expandido.

No cambia: `faucet_client.dart`, los repositorios, la logica de claims,
financiacion, criptografia, contenido de las mutaciones, almacen seguro,
configuracion de red, Faucet 6569.2 ni otros repositorios.

## Resultado de pruebas y limitacion

- Flutter/Dart 3.41.5 / 3.11.3 offline con transfer SHA256 validados: PASS.
- Reproduccion previa con codigo sin corregir: FAIL esperado, evidencia guardada.
- Prueba responsive post-fix: PASS.
- Owner responsive + catalogo + owner integration: 21/21 PASS.
- Claim admission + policy integration: 26/26 PASS.
- Financiacion OFF: 48/48 PASS.
- Flutter analyze: sin errores.
- 8/8 y 4/4 pruebas Python historicas: PASS.
- La suite Faucet completa en Linux fue interrumpida por timeout en el
  entorno de analisis; no se declara PASS integral de 201 casos.

Las pruebas Flutter se ejecutaron con un motor Linux aunque la regresion
fue reportada en Windows. Requiere `flutter test test/features/faucet`
y una prueba de navegacion/redimensionado real del operador sobre Windows
para aceptacion operativa final.

## Auditoria incremental

El nuevo manifiesto tiene trazabilidad de los SHA256 originales de los
archivos cambiados, preserva los documentos/manifiestos historicos y verifica
SHA256 de cada archivo intacto. Los cambios unicos corresponden a codigo
visual de owner, regresion nueva, documentacion y herramientas de verificacion.
