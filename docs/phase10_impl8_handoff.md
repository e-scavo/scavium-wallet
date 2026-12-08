# SCAVIUM Wallet Phase 10 impl8 — Validation recovery and owner publication clarity

**Base of truth:** `scavium-wallet-10.impl7.zip`, verified identical to the separately supplied `scavium-wallet-10.impl7(1).zip`. The Faucet reference remains the separate Impl26 PhaseX DEV 6558 ZIP; no Faucet files are delivered here.

## Evidence received from operator

- `contracts_analyze_output.txt`: `flutter analyze` reported **5 `info`**, no errors/warnings: 2 missing block braces in the owner screen, 2 in the owner HTTP tests, 1 deprecated `DropdownButtonFormField.value`.
- `contracts_test_output.txt`: **114 passed, 1 failed** (the light theme expected zero card elevation but `AppTheme.lightTheme` intentionally uses `ScavoElevation.raised == 2.0`). Owner-specific focused synthetic HTTP tests were successful in that run.
- The operator's `flutter test` run was a broader suite; this corrective incremental does **not** rerun a heavy suite.

## Changes implemented in impl8

1. Align the *light* theme test with the actual light theme design token, leaving runtime `AppTheme` and its appearance unchanged.
2. Resolve the 4 missing-brace lints. Replace deprecated dropdown `value` with `initialValue` and key the scope form field so selecting a different campaign repopulates it reliably.
3. Make token-registration response copy reflect `pending`, `approved`, `rejected`, or unknown state; do not claim auto-publication or imply that approval is SCAVIUM curation.
4. Add read-only public-catalog check from the owner panel using `GET /api/v1/tokens`. Match both exact token ID and ERC-20 contract address before declaring presence. Capture the submitted contract **before** awaiting the signature/network to avoid drift if the user edits inputs. Catalog presence means enabled public claim catalog; it does not certify curation, treasury funding or unlimited usage.
5. Add a focused test showing `approved` registration alone is insufficient to imply catalog presence, plus positive and wrong-contract match cases.
6. Record the owner's stated target for provisional, non-curated public discovery separately from the token's actual Faucet distribution state; open a separate Faucet API specification for future 6559+ iterations.

## Validation and operator commands

Flutter/Dart CLI is not available in the ChatGPT execution environment. Static source verification and ZIP SHA256 verification are **not Flutter compilation**. Apply the partial ZIP to the impl7 working tree then execute the following focused commands locally:

```powershell
flutter analyze
flutter test test/app_theme_tokens_test.dart
flutter test test/features/faucet/faucet_owner_integration_test.dart
flutter test test/features/faucet/ test/app_route_category_test.dart
```

Manual read-only UX check: in `My Faucet`, a `pending` registration must not show public availability; an `approved` registration must still require explicit catalog verification; the catalog check should say present only for the matching ERC-20 contract. Edit two campaigns with different scopes and verify selection is refreshed. No Testnet write, payment, contract deployment or owner mutation is authorized by this handoff.

## Known limitations and risks

- No live owner-operation end-to-end Testnet acceptance yet; synthetic HTTP passes are not operational acceptance.
- 6558 `GET /api/v1/wallet/campaigns` still carries short-lived proof in query URL; update must originate in the Faucet line before changing the Wallet contract.
- 6558 approved on-chain registration creates an initially **disabled** token. Provisional public discovery is a new API requirement, not a feature already available. See `faucet_6559_provisional_publication_spec.md`.
- Large campaign budgets serialized as JSON numbers by the 6558 backend are not safely reconstructed on Web; edit requires manual exact decimal amount until API changes.
- Owner status/history, usage, invite/allowlist audiences and deploying new ERC-20 contracts remain independently pending.
- Existing development MSIX signing configuration is deliberately unchanged until release hardening, as agreed with the operator.

## Next

After the operator validates impl8, continue Wallet Phase 10 impl9 from the **updated full operator ZIP** and the newest independently verified Faucet contract. Prioritize (a) owner read/status/usage support as soon as the backend has the endpoints, (b) complete Testnet owner lifecycle acceptance, (c) audited ERC-20 deployment feature preparation with exact network, gas, nonce, deployed address/receipt and chain checks. Do not equate public discovery with claim eligibility or curation. Keep separate Wallet and Faucet iteration numbers.
