# Agent Step 10.5.0 — Wallet owner Faucet self-service (impl6)

Base: incremental after Phase 10 impl5. Do not rebuild existing Faucet claims or Wallet signing. Never modify `scavium-netgen` from this Wallet task.

Read: `docs/phase10_impl6_owner_faucet_audit.md`, `docs/faucet_6559_wallet_owner_api_requests.md`, `docs/phase10_impl6_handoff.md`, `lib/features/faucet/**`, `lib/app/router/**`.

Scope: owner signed ERC-20 registration; campaign list/create/update/disable; navigation; typed models; focused mock HTTP tests. Keep SCAVIUM global admin independent and privileged owner proofs mandatory.

Acceptance to run locally (not executed in ChatGPT because no Flutter SDK):

```bash
flutter analyze
flutter test test/features/faucet/faucet_owner_integration_test.dart
flutter test test/features/faucet/ test/app_route_category_test.dart
```

Staging acceptance is separate: verify actual approved owned ERC-20 + campaign lifecycle, including wrong owner, disabled token, expired challenge, Web Origin, 256-bit amounts, and lost response (manual reconciliation, no mutation auto-retry).

No full Flutter suite, real funds, contract deployments or production writes without operator authorization. Handoff to Faucet chat only via the separate written contract request; do not mix iteration numbers.
