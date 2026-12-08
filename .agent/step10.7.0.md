# Wallet Phase 10 — impl9 — Owner ERC-20 on-chain intake (code delivered; Flutter validation pending)

## Inputs

- Full operator base: `scavium-wallet-10.impl8.zip` (not the impl8 incremental).
- Operator impl8 evidence: `flutter analyze` no issues; `flutter test` 116/116 pass.
- Backend reference only: SCAVIUM Faucet Impl26 PhaseX DEV 6558; wallet never embeds admin routes.

## Functional scope of impl9

1. Read-only strict deployed ERC-20 inspection against configured RPC and chain ID; requires non-empty code and actual `name`, `symbol`, `decimals` (never fallback placeholders).
2. Show `owner()` only as optional non-authoritative hint; backend still verifies signed account plus true contract permissions.
3. Populate registration metadata from chain. Do not sign if the contract or metadata differs, inspection is more than five minutes old, or chain ID differs. Reject before one-use challenge creation.
4. Allow the user to add the inspected ERC-20 into Wallet's existing local token registry; do not identify this as Faucet publication.
5. Keep existing registration result/status, then check active public Faucet catalog by both token ID and contract. Only when present enable a *draft* handoff to the owner's own campaign form (never auto-create).
6. Existing backend routes and privileged review/activation policies remain unchanged.

## Manual focused validation (operator)

```powershell
flutter analyze
flutter test test/features/faucet/owner_erc20_preflight_test.dart
flutter test test/features/faucet/faucet_owner_integration_test.dart
flutter test test/features/faucet/ test/app_route_category_test.dart
python tool/verify_phase10_impl9_contract.py
```

Optional offline cross-contract validation with the independent Faucet repo:

```powershell
python tool/verify_phase10_impl9_contract.py --faucet-root ../scavium-netgen
```

## Operational safety

No live chain write, token registration submission, owner campaign creation, fund movement or deployment is authorized by this incremental. Manual read-only inspection is safe; any later real signed submission must be explicitly initiated by the operator. Do not infer curation or token funding from the public claim catalog. No heavy general suites until agreed.

See `docs/phase10_impl9_handoff.md` for audit, known limitations and acceptance gate. Future contract deployment remains blocked pending a pinned, independently reviewed Solidity template/compiler/artifact and safe nonce/gas/receipt workflow. Next coordination with the separate Faucet chat remains 6559+ provisional discovery, owner status/history, post-proof campaign listing, decimal-string amounts and usage.
