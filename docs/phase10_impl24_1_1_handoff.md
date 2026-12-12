# SCAVIUM Wallet — handoff impl24.1.1 (Windows Desktop)

**Objetivo**: reparar el fallo bloqueante de runtime introducido en impl24.
**Base**: ZIP completo aplicado impl24.1; Faucet 6569.2 sin cambios.

## Cambios

- `My Faucet resources` usa cuatro pestanas coherentes (Register ERC-20,
  My campaigns, My contracts, My tokens) y un unico origen para su cantidad.
- Al reducir altura, Owner y Owner mutation recovery se pueden desplazar,
  mientras las pestanas y sus formularios conservan espacio disponible.
- El indice 3 se restaura sin asercion cuando se vuelve a la pantalla.
- Se agrega regresion real de redimensionado y cambio de pestana, sin
  consultas, transferencias, firmas ni mutaciones externas.

## Instrucciones de aplicacion

Aplicar el ZIP parcial `scavium-wallet-10.impl24.1.1.incremental.zip` sobre
la instalacion de Wallet impl24.1 aplicada. No borrar archivos, repositorios
locales ni almacenamiento seguro DPAPI. Compilar de nuevo la app (hot reload
no sustituye la recompilacion de la app para aceptacion).

Ejecutar comandos `.agent/commands.md` (seccion impl24.1.1). En particular:

```powershell
python tool/verify_phase10_impl24_1_1_contract.py --check-delivery
flutter analyze
flutter test test/features/faucet/faucet_owner_responsive_test.dart
flutter test test/features/faucet
flutter run -d windows
```

En Windows abrir `My Faucet resources`, cambiar entre las cuatro pestanas,
reducir la altura y anchura de la ventana y restaurarla. Verificar que no se
emitan aserciones TabController ni RenderFlex overflow y que el panel de
recuperacion de mutaciones permanezca accesible desplazandose en la cabecera.
Ninguna operacion economica o mutacion autenticada esta autorizada para esta
prueba. No es necesario entregar nuevas capturas del reclamo historico.

Si algun overflow persiste, indicar pantalla, dimensiones y mensaje: la
regresion fatal de pestañas no debe confundirse con la futura pasada general
UI/UX. No continuar aceptacion operativa de nuevas APIs hasta esa validacion.
