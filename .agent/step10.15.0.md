# Phase 10 impl15 — Integración postdespliegue y navegación segura

**Base:** ZIP completo impl14.2. **Objetivo:** cierre incremental coordinado de los tres flujos acordados sin modificar Faucet ni hacer despliegues nuevos.

Archivos de producción intervenidos: `lib/features/contracts/application/confirmed_deployment_tracker.dart` (nuevo), `lib/features/contracts/presentation/contract_deploy_screen.dart`, `lib/features/faucet/data/tracked_contract_repository.dart`, `lib/features/faucet/presentation/faucet_owner_screen.dart`, `lib/core/security/app_lifecycle_guard.dart`, `lib/core/security/transient_focus_policy.dart` (nuevo), `lib/app/app.dart`, `lib/app/router/app_router.dart`, `lib/app/router/lock_return_destination.dart` (nuevo), `lib/features/lock/presentation/lock_screen.dart`.

Pruebas: `test/features/contracts/confirmed_deployment_tracker_test.dart`, `test/lock_return_and_focus_test.dart`, `tool/verify_phase10_impl15_contract.py`.

Criterios: no doble CREATE, no overwrites de watchlist, no restaurar navegación sensible ni auto-continuar confirmaciones, `hidden/paused/detached` bloquean, grace solo Windows, idempotencia. Confirmar con Flutter local y aceptación operativa en Windows antes de cierre. Ver `docs/phase10_impl15_handoff.md`.
