# SCAVIUM Wallet Phase 10 — impl24.1 corrective handoff

## Application

Apply `scavium-wallet-10.impl24.1.incremental.zip` directly over the operator-applied **complete impl24** source. This is a partial ZIP containing only new/modified files. Do not copy data directories or delete Windows secure storage. Nothing in the active app's domain or API contracts changes.

This corrective fixes the *two* independently failing Flutter widget tests and repairs the original impl24 delivery manifest for the operator-formatted source tree. There is no change to `FaucetScreen`, the new catalog, owner mutation UI, HTTP requests, any wallet journal, financing or claim behavior.

## Windows commands

```powershell
python tool/verify_phase10_impl24_contract.py --check-delivery
python tool/verify_phase10_impl24_1_contract.py --check-delivery
python test/features/faucet/test_verify_delivery_manifest.py

flutter analyze

flutter test test/features/faucet/faucet_claim_admission_test.dart test/features/faucet/faucet_policy_6564_integration_test.dart

flutter test test/features/faucet

flutter test --dart-define=FAUCET_FUNDING_TRANSFER_ENABLED=false test/features/faucet/campaign_funding_panel_test.dart test/features/faucet/faucet_funding_transfer_test.dart test/features/faucet/faucet_policy_6564_integration_test.dart test/features/faucet/faucet_funding_reconciliation_test.dart
```

The previously reported `+198 -2` represents two distinct failures; expected after the fix is 200 PASS, not verified here. The funding-disabled suite previously had 47 PASS + one shared failed test; expected after the fix is 48 PASS. If any test still fails, provide the new log and preserve the applied impl24.1 source as the next corrective base. Do not proceed to live TESTNET mutating acceptance until focused tests PASS.

## Security / release

No new real claims, funding transfers, deployments, token registrations, owner mutations or reconciliation are authorized. Do not consume the remaining SCTEST1. Windows Desktop is the current target; multiplatform compatibility and cosmetic UI polish remain deferred.
