# SCAVIUM Wallet Phase 10 — impl9: on-chain ERC-20 intake, local import and campaign handoff

## Sources and validation evidence

- Wallet baseline: operator full `scavium-wallet-10.impl8.zip`.
- Operator result for **impl8 only**: `flutter analyze` **No issues found**; `flutter test` **116/116 PASS**.
- Independent Faucet reference: Impl26 PhaseX DEV 6558 (`cmd/scavium-faucet/internal/httpapi/handler.go`); not modified.
- No Dart/Flutter SDK in the authoring container. Impl9 has not been compiled or run with Flutter in this environment. Python structural checks are labeled separately; no RPC or Testnet calls performed.

## Functional slice implemented

| Flow | Evidence | What it means |
| --- | --- | --- |
| Strict deployed contract inspection | `ScaviumRpcService.inspectErc20Contract` | Checks configured chain ID, actual deployed bytecode, real `name`, `symbol`, `decimals`, nonzero address and bounded metadata in one RPC pass. Does not use fallback placeholder names. |
| Ownership hint | `Erc20ContractInspection.ownerFunctionMatches` | Optional `owner()` result is explicitly informational. ERC-20 does not define `owner()`. Backend still authoritatively validates roles, permissions and owner proof. |
| Signed registration gate | `FaucetOwnerRepository.registerInspectedToken` | Refuses stale (>5m), mismatched chain, address, name/symbol/decimals **before** requesting/signing a one-use challenge. New UI passes the inspected snapshot. |
| Local Wallet token import | `FaucetOwnerScreen._importIntoWallet` | Adds strictly observed token metadata into the existing registry, no extra signature or chain write. Local import does **not** register in Faucet. |
| Registration → catalog → campaign draft | Owner screen + existing catalog client | Faucet registration retains pending/approved state, public claim catalog checked by ID+contract. Only after matching *active catalog* presence, owner may open campaign tab prefilled with token ID. No campaign is automatically created. |
| Scoped tests | `owner_erc20_preflight_test.dart` | Case/matching checks, five-minute expiry, chain/address/name rejection without consuming proof, successful single signed submission under mock HTTP. **Must run in operator Flutter environment.** |

## Trust and policy boundaries

1. Strict on-chain read validates what the configured RPC reports; not a cryptographic proof that the wallet owns the ERC-20, not a bytecode audit, and not a substitute for Faucet backend verification of owner rights and token policies.
2. `owner()` mismatch/unavailability is shown as advisory, because authority may live in AccessControl, DAO, multisig or proxy. Faucet is sole authority for the registration decision.
3. An approved registration in 6558 still creates a disabled Faucet token by default. Catalog presence indicates **active claim catalog** inclusion, not provisional discovery, funding, curation, or exchange listing.
4. Campaign handoff only drafts token ID. User must review and explicitly sign creation; backend validates permissions to the selected enabled token.
5. The existing owner campaign GET proof-in-URL limitation, JS `big.Int` response precision hazard, missing owner status/history/usage, owner invite/allowlist CRUD and public provisional discovery remain separate Faucet 6559+ API needs. Do not implement invented endpoints in Wallet.
6. The existing development MSIX signing config is not changed, as previously agreed.
7. RPC state and the Wallet token registry are currently configured for SCAVIUM Testnet; a future Mainnet selector requires chain-scoped registry data and separate acceptance.

## Operator validation

From the updated Wallet working tree after applying impl9 partial ZIP:

```powershell
flutter analyze
flutter test test/features/faucet/owner_erc20_preflight_test.dart
flutter test test/features/faucet/faucet_owner_integration_test.dart
flutter test test/features/faucet/ test/app_route_category_test.dart
python tool/verify_phase10_impl9_contract.py
```

Manual read-only UX: with an existing deployed ERC-20 address in Testnet, open Dashboard → My Faucet → Register ERC-20 → inspect. Confirm strict metadata filled; add token locally; edit contract to invalidate inspection; verify no sign until current inspection; check optional owner hint. Do not actually submit registration/campaign or deploy a token as part of this test unless explicitly authorized. Network failure/wrong chain/non-contract should display safe error and never sign.

## What is and is not closed

- **Implemented, pending Flutter validation:** read-only ERC-20 preflight + registry import + guarded submission path + conditional campaign draft handoff.
- **Preserved:** existing claims, owner campaign CRUD, safe wallet proofs, public catalog, account switching.
- **Not operationally accepted:** Testnet owner registration/campaign end to end; no live owner mutations executed.
- **Not implemented:** contract compilation and deployment. No audited Solidity template/artifact or pinned compiler supplied by the source ZIP; do not generate or deploy unreviewed bytecode. Independent Faucet 6559+ APIs remain blocked on corresponding backend work.
- **Next large closure:** audited ERC-20 template and deterministic compilation, gas/nonce/chain-safe signing and deployment receipt persistence; integrate its verified contract address into this completed on-chain intake workflow, then separate authorized Testnet acceptance.
