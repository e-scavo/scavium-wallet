# SCAVIUM Wallet Phase 10 — impl10: ERC-20 contract watchlist and owner handoff

## Audited baseline and evidence

- Source ZIP: full `scavium-wallet-10.impl9.zip` (operator, 8 Dec 2026).
- Operator states `flutter analyze` and Flutter tests both passed on impl9. No corresponding text logs or test count were attached to this turn, so results are reported rather than independently reproduced.
- Faucet DEV 6558 is an independent reference, **not modified or deployed**.
- Authoring environment contains no Flutter/Dart SDK. Static verifier runs on source text only; it is **not** a compiler or widget test.

## Functional closure

| Function | Implementation | Safety boundary |
| --- | --- | --- |
| Account/chain watchlist | `TrackedContractRepository`, schema `tracked_erc20_contracts_v1` | Stores public observations only, never secrets, signatures or permissions; serialized updates avoid tab-level lost writes |
| Observe contract | `ScaviumRpcService.inspectErc20Contract` retained + runtime bytecode SHA-256 | Checks chain ID + code + ERC-20 metadata on configured RPC; proxy implementations may change without changing proxy bytecode |
| Refresh saved record | `TrackedContractsPanel._refreshContract` | Requires explicit acknowledgement when bytecode/metadata differs; failure preserves saved observation |
| Import into Wallet assets | `TrackedContractsPanel._importIntoAssets` | Reads chain anew and refuses mismatched metadata; asset registry is still legacy global, not owner-proven |
| Owner registration handoff | `TrackedContractsPanel → _RegisterTokenPanel` | Prefills address only; signing still requires NEW fresh on-chain inspection + Faucet challenge |
| Public catalog → campaign draft | `matchingActiveCatalogToken` + existing campaign panel | A matching active claim catalog entry is not public provisional discovery, distribution funding, ownership or curation |
| Local record deletion | `TrackedContractRepository.remove` | Scoped to selected account and chain; does not delete assets, blockchain contracts or Faucet resources |

## Integrity, security and limitations

- Local list is *tracked contracts*, **not** claimed ownership or proof of deployer; owner() is advisory only. Faucet still verifies wallet challenge, on-chain rights, policy and any later curatorship.
- No unsafe automatic resubmission, no new admin endpoint, no funds movement, no live chain writes.
- In-memory snapshots are bounded to 5 minutes for acceptance. The persisted timestamp is historical; a saved record alone cannot be registered or imported without a new inspection.
- Runtime bytecode SHA-256 is an informational fingerprint only; proxy/delegatecall upgrades may not change it. Network reads are not atomic snapshots at a single block.
- The current `token_registry_json` remains unscoped by account/network to preserve existing behavior. Do **not** migrate it in this incremental without backward-compatibility tests.
- No status/history for pending owner registrations and no provisional-publication endpoint exists in Faucet DEV 6558; requires backend 6559+.
- No contract deployment implemented here: the source ZIP has no reproducibly compiled reviewed ERC-20 artifact; don't ship opaque executable EVM bytecode without verification.
- Certificate/MSIX development configuration remains untouched as agreed.

## Focused manual validation

From the Wallet working tree after applying impl10 partial ZIP:

```powershell
flutter analyze
flutter test test/features/faucet/tracked_contract_repository_test.dart
flutter test test/features/faucet/owner_erc20_preflight_test.dart
flutter test test/features/faucet/faucet_owner_integration_test.dart
flutter test test/app_route_category_test.dart
python tool/verify_phase10_impl10_contract.py
```

Manual **read-only** check: switch between two Wallet accounts. For an existing Testnet ERC-20 address, use My Faucet resources → My contracts → Inspect → Save → Re-inspect → Add to Wallet assets. Switch accounts; verify the new watchlist is empty. Choose Register with Faucet: verify it requires a fresh inspection and signature before submitting. Public catalog checking does not sign. Avoid actual registration, campaign creation, deployment, transfer or admin changes until separately authorized.

## Recommended next significant closure

Build a reproducibly compiled/reviewed ERC-20 template and a network/nonce/gas/receipt-verified deployment workflow; store receipt provenance per account/chain and hand off deployment address into this contract inventory and signed Faucet registration. Independently coordinate Faucet 6559+ for provisional listing and owner status/history. Neither may be called operationally accepted before real authorized Testnet evidence.
