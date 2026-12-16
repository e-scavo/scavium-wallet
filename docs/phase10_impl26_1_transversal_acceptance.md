# Phase 10 impl26.1 — cierre transversal Wallet/Faucet

Fecha de evidencia: 2026-12-16. Base Wallet impl26; backend oficial DEV y TESTNET 6572.1; contrato congelado 6572 r2. Este corte Wallet corrige UX propia, no es requisito del despliegue backend.

## Evidencia operativa aportada por el operador
- Auditoría previa 86 PASS, autoridad histórica independiente diferida; activación de campaña 48/48 PASS, liquidación del reclamo 43/43 PASS, exit 0. Véase copia inalterada de la conformidad original en `phase10_impl26_faucet_acceptance_6572_1.md`.
- Chain 1987374788, token sctest-provisional-1, campaña scprov1-pilot-1. Claim original claim_978235982be99396dc00d6da826329f1, TX 0x99ed17037a6dace8e3a94919229d1e2572274a9c1a5c66d242a4e53efc82ca42, bloque 9447071. Una transferencia de 1e18, gas 46727 a 1000 wei/gas. Crédito ERC20 1e18, distribuido 1e18, disponible 0; objetivo 2e18. Gas acreditado 600000000, gastado 46727000, disponible 553273000, reservas 0, reclamos financiables 0. Segundo contrato preservado. GET recuperación HTTP 200, misma identidad.
- Confirmación posterior del operador: PLAN/EXECUTE/POSTDEPLOY PASS, exit 0; systemd active, reinicios posteriores 0, backup verificado, rollback no requerido, ENV/Nginx preservados, binario y frontend verificados. SHA256 binario TESTNET 8c38574ade0b2f1a3eb9c5603efa9f934fb10516b90fa250ff38c171456fd04d.
- GET health/ready/status/config/tokens HTTP 200; readiness DB/Queue/RPC/Wallet 4/4; admin autenticado 200, anónimo 401; authority reader disponible. Config: lifecycle 6572 enabled, SCAVIUM-INTENT-LP1, eip191-v1, durable-v1, fenced-v1, captcha_or_wallet_proof, signed API enabled, wallet proof requerido para signed API, dry run false. Native, SCPROV1 y SCTEST1 publicados.
- Despliegue y smoke aceptados por operador; no se ejecutó una nueva aceptación económica ni se verificó independientemente el servidor en esta sesión. El texto anterior de conformidad sobre despliegue pendiente queda superado exclusivamente por la confirmación posterior.

## Delta Wallet
- Diálogo de importe exacto con controller/focus propios, edición, selección, pegado, validación uint256, sugerencias de presupuesto completo y próximo reclamo diferenciadas. No autoriza gasto.
- Barras acumulativas ERC20 y gas, separadas de disponible y consumido; estados y siguientes pasos acordes a financiación parcial. No se convierte estimación en permiso de activación.
- Review de depósito distingue monto observado y configuración firmada del token; campos LP1 intactos. Diagnóstico seguro de preflight vs resultado ambiguo, recuperación original sin replay.
- Sin cambios en dependencias, contrato API, firmas, broadcast, ledger backend ni garantías de autorización.

## Pendientes y aceptación
- Validación de contención SQLite real posterior al despliegue, autoridad histórica bloque 9419950, causa del 503 funding_read, atribución de 404 compatibility: abiertos en Faucet, no bloquean este hito económico. No reproducir operaciones para obtener evidencia.
- Aceptación nativa Windows de teclado y presentación pendiente; pruebas widget offline no sustituyen esa comprobación. No declarar cierre integral de Phase 10 o PhaseX ni alterar porcentajes globales sin auditoría de sus demás gates.
- Aplicar delta sobre impl26, verificar `python tool/verify_phase10_impl26_1_contract.py --check-delivery`, ejecutar `flutter analyze` y `flutter test test/features/faucet test/assets_exact_balance_6572_test.dart`. En Windows revisar diálogo de importe y cancelar sin enviar; consultar saldo del receptor y snapshot propietario, sin repetir depósitos, activaciones o claims. Los valores históricos no sustituyen snapshot actual. Informar a Faucet solo anomalías reales.
