# SCAVIUM Wallet Phase 10 — impl24.1 — failure analysis and corrective audit

## Source identity

- Canonical applied Wallet impl24 ZIP SHA256: `3fd75fa557d36ae189dd2752f63b136f2f56b82b239bdcb3cd7bfba339c1da94`.
- Faucet 6569.2 remains unchanged; no backend updates, live requests or financial operations.
- Operator reported: impl24 structural checks 15/15 PASS, eight Python delivery-unit tests PASS, `flutter analyze` no issues. Focused Faucet suite finished `+198 -2`; funding-disabled group `+47 -1`.
- We only count two distinct failed widget tests. The disabled-campaign test appears in both suites.

## Root cause and changes

The new `FaucetPublicCatalogPanel` sits between the public token picker and the campaign metadata card in `FaucetScreen`. The top-level `ListView` lazily instantiates children. At standard test viewport, the `Campaign ID` field may not exist as a mounted `Element` immediately after selecting the token. Both old tests called `tester.ensureVisible` on a finder that returned no element and failed with `StateError: Bad state: No element`.

Fix: change those *two test setup steps* to `tester.scrollUntilVisible(finder, 240, scrollable: find.byType(Scrollable).first)`, which scrolls the main list until the form is instantiated. Keep all existing business and security assertions intact. The optional public discovery panel does not automatically call the new API or submit a claim; there is no justification to remove the test coverage.

## Manifest repair

The operator-applied ZIP contains ten Dart files that differ from the original impl24 delivery manifest due to formatting and explicit braces for single-statement `if` branches. The code review found no new economic operation in those differences. Rather than reverting the source or treating arbitrary code changes as permitted, the current manifest is updated with exact SHA256 of these ten applied files, the two corrected tests and the operator command/current documents. `docs/phase10_impl24_1_manifest_history.json` records original and new hashes plus the exact original manifest SHA256. The corrective verifier reconstructs that original manifest and checks its SHA256.

The new impl24.1 delta/retained manifest is independently checked. No production Dart file was modified by this corrective.

## Acceptance criteria

- Both targeted tests PASS on operator's Flutter toolchain.
- `flutter test test/features/faucet` PASS (expected 200 test cases, assuming no environment-specific changes).
- Funding-disabled regression PASS (expected 48 cases).
- `flutter analyze` no issues.
- Both manifest verifiers and Python delivery-unit tests PASS.
- No new claim, deposit, retransmission, token registration, smart-contract deployment or live owner mutation.

The above Flutter outcomes require operator execution: the available Flutter SDK part files in this environment **do not match** their recorded SHA256 and were not used. No local Flutter PASS is claimed.
