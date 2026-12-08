# Phase 10 — impl14.2 — Corrección del verificador de foco nativo

Base: `scavium-wallet-10.impl14.1.implementado.zip`. Mantener independientes los frontends Wallet y Faucet. El contrato de `NativeFileDialogGuard` no cambia; solo se corrige el falso negativo del verificador estático causado por `dart format` al partir `ref.read(...).runDialog(...)` en líneas distintas.

Evidencia local del usuario: `flutter analyze` 0 incidencias; tests Flutter selector 6/6 y contratos 12/12 PASS. Verificador histórico 12/15 por `artifact-dialog-scoped`, `restore-dialog-scoped`, `export-dialog-scoped` solamente.

Trabajo realizado: verificación tolerante a whitespace con exigencia de guard correcto y llamada única, diez pruebas negativas/positivas, documentación y manifiesto SHA256. No introducir cambios de Dart, wallets/DPAPI, Faucet ni escrituras Testnet. Próximo paso: aplicar el correctivo sobre impl14.1; pruebas Python focalizadas; prueba manual Windows del selector JSON **sin firmar ni desplegar**. Al estar aceptado, retomar el despliegue Testnet controlado por el usuario con el artefacto Solidity 0.8.30 verificado.
