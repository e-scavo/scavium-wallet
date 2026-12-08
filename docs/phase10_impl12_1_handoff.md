# SCAVIUM Wallet — Phase 10 impl12.1 continuity

**Base:** full `scavium-wallet-10.impl12.implementado.zip`, integrity checked before changes.

## Developer validation reported for impl12

- Flutter focused tests: 3 + 5 + 6 + 4 = **18 passed**.
- Python compiler-script tests: **2/2 PASS**, using a simulated compiler.
- Historical static contract checker: **20/20 PASS**.
- `flutter analyze`: **one info-level deprecation**, not an error: `extractAddress` at `lib/features/blockchain/data/scavium_rpc_service.dart:888`.
- No independent `solc 0.8.30` build or Testnet CREATE acceptance reported.

## impl12.1 corrective changes

- Changed deployment signer verification to use `EthPrivateKey.address`, matching the API already used in `wallet_repository_impl.dart`.
- Preserved signer mismatch rejection, payload/chain/nonce checks, single write execution and journal behavior.
- Added `tool/verify_phase10_impl12_1_contract.py` to guard the change.
- Kept Faucet separate, dependencies unchanged, no modifications to keys, stored records or Windows DPAPI.

## Validation and release boundary

- Run focused Python checks locally; Flutter/Dart SDK are not installed here, so `flutter analyze` and Flutter tests require the developer environment.
- Only apply ZIP incremental on top of full impl12. Keep complete original ZIP and encrypted Wallet data backups.
- Next larger milestone: reproducibly compile/audit Solidity bytecode and validate live wallet startup/persistence before a separately authorized Testnet deployment. Continue owner registration and campaign flows in Wallet; provisional public listing changes belong in Faucet 6559+.
