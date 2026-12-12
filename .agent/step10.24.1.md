# Phase 10 — Step 10.24.1 — Corrective delivery

**Authoritative base**: complete operator-applied `scavium-wallet-impl24.implementado.zip` (SHA256 `3fd75fa557d36ae189dd2752f63b136f2f56b82b239bdcb3cd7bfba339c1da94`). **Backend contract** remains Faucet 6569.2.

## Scope

Fix only the two confirmed local Flutter test failures:

1. `faucet_claim_admission_test.dart`: widget test `native screen hides CAPTCHA...` failed in `tester.ensureVisible` at Campaign ID because an added discovery card pushed the campaign form beyond the lazily built portion of the `ListView`.
2. `faucet_policy_6564_integration_test.dart`: widget test `disabled campaign UI never enables claim...` failed at the same target, for the same reason.

Replace the initial `ensureVisible` of the campaign field with a bounded `scrollUntilVisible` on the main scrollable; preserve assertions for wallet-proof, disabled campaign, no unexpected request, readonly cancellation and exactly one signed claim.

Do not change production code, existing requests, journals, financial calculations or security gates merely to make tests pass.

## Applied-source integrity

The operator formatted ten Dart files after applying impl24. These are source-of-truth changes: *do not silently revert*. Reconcile their exact hashes and the two corrected tests in the impl24 current-manifest while maintaining a separate old→new hash history. The exact original impl24 manifest SHA must be reconstructible from the history.

## Validation

Run Python structural/delivery guards and their negative mutation tests; run the two targeted Flutter tests and the whole Faucet module **on Windows** with the existing Flutter toolchain. Also run the funding-disabled regression. No TESTNET mutation is needed. A source build or `flutter analyze` PASS alone does not close this corrective.

Commands: `.agent/commands.md`; handoff and audit: `docs/phase10_impl24_1_*`.
