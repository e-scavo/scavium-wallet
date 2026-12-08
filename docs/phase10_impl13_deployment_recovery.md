# SCAVIUM Wallet Phase 10 impl13 — Deterministic deployment recovery

**Source of truth:** operator's complete `scavium-wallet-10.impl12.1.implementado.zip` (563 ZIP entries; SHA256 `ca7441f3cfd7bd7f692bbb2e2e0434a98596a13097c9e50ab3f728368a31d4e0`).

## Why this iteration matters

Previously an `eth_sendRawTransaction` timeout could leave a local `unknown`
entry **without a transaction hash**. The account's deployment journal would
then block subsequent deployments, correctly preventing double sending, but
would offer no precise transaction to investigate. Also, a positive receipt
plus matching ERC-20 metadata did not prove that the *original CREATE payload*
was actually included. Both issues affect funds and owner authorization.

## Implemented pipeline (Wallet only)

1. Keep the existing quote: active wallet account, chain ID, RPC, nonce,
   gas/fee, expected creation payload SHA256, expiration.
2. Reserve a journal entry in state `prepared` before signing or network write.
3. Recheck account, credentials, chain, RPC, pending nonce, balance and payload.
4. **Sign locally once**, using web3dart's `signTransaction`; calculate the
   Keccak-256 hash of those exact signed bytes.
5. **Before any RPC write**, await a journal transition to `signed`, saving
   that predicted hash. The existing journal write/readback guard must pass.
   Failure here prevents broadcast.
6. Call `sendRawTransaction(signed)` **exactly once**, without failover or retry.
   If the RPC responds, compare its returned hash to the locally predicted one.
7. On response, record `submitted`; on timeout/ambiguous result, record
   `unknown` **without erasing the hash**. Never automatically resend.
8. Reconciliation fetches `eth_getTransactionByHash` and verifies hash,
   sender, CREATE (`to == null`), nonce, zero native value and SHA256 of the
   creation input against the original journal. It then verifies the receipt
   hash/status, contract address and live ERC-20 metadata/owner before marking
   `confirmed`. Missing transaction/receipt leaves the attempt unresolved.
   Mismatches move it to `review`, which **also blocks new deployments**.

The raw signed transaction, private key, mnemonic, password and signature are
**never written** to this journal. Only non-secret identifiers and hashes are
persisted. The journal is NOT an authoritative or crash-durable blockchain
ledger; `SharedPreferences` readback is not a filesystem fsync guarantee.

### Compatibility and rollback

The journal now writes schema `version: 2` and accepts valid schema `version: 1`
for **read-only compatibility**, upgrading on the first write. New `signed`
records are incompatible with old impl12.1 code, which must fail closed.
**Do not downgrade a Wallet that has written journal v2**, or delete its journal
because an old build cannot read it. Preserve an encrypted local backup before
upgrading or rolling back. Historical `unknown` entries without hashes cannot
be reconstructed by this change; they still require manual investigation.

State interpretation:

| State | Meaning / next action |
|---|---|
| `prepared` | Journal reservation; no signed hash recorded yet; fail closed if interrupted |
| `signed` | Signed hash persisted; broadcast may or may not have happened; search by hash |
| `unknown` | RPC outcome ambiguous; hash retained for new impl13 attempts; never retry |
| `submitted` | RPC accepted or read-only transaction lookup found the matching CREATE; receipt may be pending |
| `review` | Receipt/intent or contract observation invalid or inconsistent; block new writes |
| `confirmed` | Receipt and on-chain contract checks passed; separate Faucet registration still necessary |
| `reverted` | Transaction failed on-chain |
| `not_sent` | RPC write was never attempted; fresh preview required for a separate attempt |

## Reproducible compiler artifact verification (offline)

Run with a separately installed **trusted** `solc 0.8.30`:

```powershell
python tool/compile_scavium_erc20.py --solc solc --output build/ScaviumFixedSupplyERC20.artifact.json
python tool/compile_scavium_erc20.py --solc solc --verify-artifact build/ScaviumFixedSupplyERC20.artifact.json
```

The second command recomputes the artifact **from the pinned local Solidity
source** and compares the creation bytecode, ABI, compilation settings/source
hash and checksum. It does not trust or overwrite the candidate file. A
maliciously modified payload with a self-consistent checksum fails comparison.
For stronger supply-chain assurance, use an independently obtained trusted
compiler and compare builds on another machine. This is reproducibility
verification, **not a security audit** of Solidity. No compiled bytecode is
included in the ZIP and none was produced in the assistant environment.

## Focused acceptance checklist (operator)

```powershell
flutter analyze
flutter test test/features/contracts/contract_deployment_repository_test.dart
flutter test test/features/contracts/contract_deployment_intent_test.dart
flutter test test/features/contracts/erc20_deployment_artifact_test.dart
python -m unittest discover -s test/features/contracts -p "test_*.py" -v
python tool/verify_phase10_impl12_contract.py
python tool/verify_phase10_impl12_1_contract.py
python tool/verify_phase10_impl13_contract.py
```

The Python unit tests use **simulated `solc` responses** and do not replace
actual compiler execution. Flutter/Dart SDK and `solc` were not available in
this implementation environment; `flutter analyze`, Flutter tests, authentic
compilation, restart/recovery, and Testnet acceptance are **not claimed PASS**.
No on-chain deployment/funds movement is authorized or executed here.

## Remaining acceptance blockers

- Test Windows wallet persistence over repeated restarts with a recovered
  **test-only** account, without destructive resets.
- Independently build/check Solidity 0.8.30 and review code/bytecode before
  use with even Testnet funds.
- On explicit authorization only, perform one disposable Testnet deployment,
  verify receipts, owner and token supply, then exercise the separate Faucet
  owner-registration/campaign workflow.
- Independent Faucet PhaseX 6559+ still needs public provisional listing
  semantics; do not modify Faucet in Wallet's incremental.
- A `prepared` or historical no-hash `unknown` record after a process crash
  requires human investigation. No automated nonce-based release is provided.
- Full dependency upgrades/MSIX production secret rotation remain deferred.
