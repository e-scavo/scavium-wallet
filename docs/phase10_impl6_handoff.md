# SCAVIUM Wallet Phase 10 — impl6 — Handoff

Base: `scavium-wallet-10.impl5(1).zip`. Independent Faucet baseline: Impl26/6558. Implementation output: partial incremental `scavium-wallet-10.impl6.incremental.zip`, contains only new/modified Wallet files.

## Implemented (code, not yet live-accepted)

- Wallet owner route `/faucet/owner`, Dashboard `My Faucet` action, separate from ordinary Faucet claims.
- Register deployed ERC-20 contracts for Faucet review through `/api/v1/wallet/tokens/register`.
- Signed owner-only paginated campaign list and create, CAS/keyed update, keyed disable with confirmation.
- Reuse of Phase 10 exact-message signer and challenge flow; never make owner operations legacy/unauthenticated even if claim proof flag is disabled.
- Server response parsing tolerant of uppercase Go struct JSON keys; precision-safe budget handling for Web.
- Safe network failures without including signed GET URLs; no automatic mutation retries.
- Focused synthetic owner API tests added. Flutter/Dart toolchain unavailable in audit environment, so test runtime status is NOT VERIFIED.

## Operator validation (on local Wallet tree after applying incremental)

```bash
flutter analyze
flutter test test/features/faucet/faucet_owner_integration_test.dart
flutter test test/features/faucet/ test/app_route_category_test.dart
```

Run targeted staging operations with a nonprivileged Testnet account: token registration should return a pending or appropriately reviewed state without auto-publication. After SCAVIUM approves and activates a compatible token, create/read/update/disable a public campaign owned by the signer. Check chain/network and authorized owner profile manually. Review evidence before enabling wider usage. Don't run the full suite during development by default.

## Blockers/risks

- Faucet has no owner registration status/history endpoint. Current Wallet displays only receipt status.
- Go `BudgetWei` is emitted as a JSON number; Wallet requires exact manual budget on edits; propose decimal-string owner response.
- Existing signed GET campaign listing includes signature in URL; propose POST list body in Faucet 6559+.
- Invites/allowlists remain admin-managed; deploying new ERC-20 bytecode is a separate Wallet milestone; owner-personal Faucet instance API absent.
- `pubspec.yaml` includes existing dev MSIX certificate password; rotate/remove from committed build config before release.

No production, VPS, RPC calls or contract deployments were performed. Do not treat generated tests as passing until the operator runs them. No percentages invented.

## Next

Wallet 10.impl7: consume agreed owner-safe status/usage APIs if Faucet delivers them; complete staged acceptance + device platform checks. Separately implement approved contract-deploy UX when audited templates and network constraints are available.
