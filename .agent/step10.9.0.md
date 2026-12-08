# Phase 10 — Wallet impl11: Windows storage/startup safety

Base: ZIP impl10.1 validado localmente por el operador. Esta intervención no reconstruye faucet ni autoriza transacciones.

Objetivo: cerrar los errores reproducibles de bootstrap/layout y mitigar la pérdida de acceso a Wallet si el almacenamiento Windows DPAPI falla.

Cambios: misma zona para `ensureInitialized` y `runApp`; snapshot DPAPI cifrado previo al plugin y sin sobrescribir/borrar; cola de almacenamiento segura por proceso; error de lectura nunca simula Wallet ausente; estado multicuenta corrupto nunca se reescribe; onboarding scroll.

Criterios de aceptación: `flutter analyze` sin errores, pruebas de snapshot y persistencia, test widget de ventana corta, arranques/reinicios Windows con Wallet de prueba y backup fuera del repo. Solo cuando el operador valide se considera aceptado.

Riesgo aún abierto: plugin Windows 3.1.2, incidentes de concurrencia y falla DPAPI; posterior migración de dependencia exige pruebas de compatibilidad y recuperación explícitas.
