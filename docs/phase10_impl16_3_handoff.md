# SCAVIUM Wallet Phase 10 impl16.3 — Exact owner campaign budget on native Desktop

Base: complete Wallet impl16.2. Faucet remains separate (DEV 6561.1 / TESTNET 6561).

## Evidence and defect

On 2026-12-09 the first owner campaign was created in TESTNET with POST /api/v1/wallet/campaigns HTTP 201 and subsequently listed via GET HTTP 200. Dashboard provided `BudgetWei` as a **JSON number**: `2000000000000000000`. Wallet's `_exactWei` previously recognized only decimal *strings*, returning `null` for the numeric response and intentionally leaving the budget empty on edit. The persisted budget is not missing.

Important: the actual campaign identifier returned by dashboard is `sctest1-pilot-1`, not `sctest1-pilot-01`. Use the persisted identifier in any subsequent follow-up; never create a second campaign based on the spelling difference.

## Implementation

`FaucetOwnerCampaign.fromJson` now accepts exact decimal strings and integral JSON values **on native Dart**, converting `int` to decimal text and validating the result. In Flutter Web numeric values above JS's safe integer limit (2^53-1) remain unavailable: the form asks the user to re-enter an exact decimal string. Double values, null, negative or scientific notation never become budgets. No floating-point conversion, automatic update, or network mutation was added.

`Edit` continues to use `item.budgetWei ?? ''`; it will now prefill `2000000000000000000` on Windows if the JSON decoder exposes an `int`. On Web, unsafe values remain blank by design. Long-term API solution: Faucet could emit an additional quoted exact decimal field (e.g. `budget_wei_exact`) under a coordinated backend contract change, to eliminate platform-specific limitations.

## Acceptance

- Static verifier: `python tool/verify_phase10_impl16_3_contract.py`.
- `flutter analyze`.
- `flutter test test/features/faucet/faucet_campaign_exact_budget_test.dart test/features/faucet/faucet_owner_integration_test.dart`.
- In Windows, **read-only**: My campaigns -> Load -> Edit `sctest1-pilot-1`; verify Budget displays `2000000000000000000`; cancel edit. Do **not** click Save update, enable, finance, or distribute for this test.

No local Flutter/Dart SDK was available during authoring; automated Flutter acceptance must be performed on the user's Windows environment.
