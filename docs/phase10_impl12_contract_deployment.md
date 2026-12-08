# SCAVIUM Wallet Phase 10 impl12 — ERC-20 fixed-supply deployment

**Base:** Complete `scavium-wallet-10.impl11.1.implementado.zip` (only source of truth).

**Goal:** Wallet users can prepare, estimate, explicitly authorize, submit and
reconcile CREATE transactions for a fixed-supply SCAVIUM Testnet ERC-20 template.
A separate Owner/Faucet action remains necessary for token registration.

## What the repository actually implements

- `contracts/ScaviumFixedSupplyERC20.sol` — Solidity 0.8.30 token template with
  transfer/approve/allowance/transferFrom, fixed constructor mint to deployer,
  `owner()` and ownership transfer. No post-deploy mint, upgrades, fees, roles,
  blacklisting or proxy. **Not independently audited.** Ownership does not
  authorize Faucet automatically; Faucet must prove it separately.
- `tool/compile_scavium_erc20.py` — offline `solc --standard-json` compilation,
  exact solc version 0.8.30, optimizer 200 runs, EVM `paris`, no metadata
  bytecode hash. Writes creation bytecode, ABI, SHA-256 hashes. Source bytes are
  normalized from CRLF to LF before hashing and compilation. `build/` output
  is deliberately omitted from the source ZIP.
- `Erc20DeploymentArtifact.parse()` — only accepts this template/version,
  same declared source hash, expected constructor/function ABI and a consistent
  bytecode checksum. **It cannot prove bytecode authenticity**: an altered
  artifact could contain code that differs from the declared source while
  retaining internally consistent checksums. Operators must independently
  reproduce and compare the build. Do not treat JSON fields as attestation.
- `FixedSupplyTokenDraft` — validates metadata/supply and ABI-encodes the
  constructor. Token amount is an **integer number of whole tokens**, not wei.
- `ScaviumRpcService.quoteContractDeployment()` — verifies chain, pending
  nonce, account, gas estimate, fee and balance on a read RPC. The quote is
  bound to creation payload hash, account, chain, active RPC, nonce, gas
  price/limit and expires in 90 seconds.
- `broadcastContractDeployment()` — rechecks quote/payload, account,
  credentials, chain, RPC, pending nonce and balance. Signs locally with
  existing Wallet credentials and transmits once; never retries on RPC failover.
- `ContractDeploymentRepository` — non-secret local journal, account/chain
  scoped, serialized writes, rejects corrupt schema and unresolved concurrent
  intents. Records prepared -> not_sent / unknown / submitted -> confirmed,
  reverted or review. Journal is not a canonical chain record, backup, or
  permission source.
- `ContractDeploymentCoordinator.reconcile()` — no transaction submission.
  Reads the actual receipt; on success checks deployed address, bytecode,
  name/symbol/decimals and on-chain `owner()` match before marking confirmed.
- `ContractDeployScreen` — opens from **My Faucet resources -> My contracts**,
  provides artifact import, form, explicit cost confirmation and deployment
  journal. **Register in Faucet** only appears for a confirmed, verified
  deployment; clicking it navigates to the already-existing owner registration
  flow and does not auto-submit or auto-publish.

## Prerequisites and locally reproducible build

Compile a **trusted** local Solidity compiler `solc 0.8.30`:

```powershell
solc --version
python tool/compile_scavium_erc20.py --solc solc --output build/ScaviumFixedSupplyERC20.artifact.json
```

Compare the bytecode SHA256 from **two independently trusted builds** before
loading that JSON in Wallet. The Wallet cannot do this comparison for you.
Never paste a private key, mnemonic, Wallet backup, API token or user password
into the compiler command or artifact. The compiler does not need secrets.

Because this environment has no `solc`, no `flutter`, no `dart`, and network
package downloads were unavailable, **no compiled creation bytecode is shipped
and no Solidity execution / Flutter compilation is claimed as verified.**

## User workflow (Testnet only)

1. Back up the Wallet recovery mechanism. Only use a test account funded with
   expendable Testnet SCV. Confirm the Wallet survives restarts in Windows.
2. Open **My Faucet resources -> My contracts -> Create and deploy an ERC-20 token**.
3. Import the independently compiled JSON artifact. Its SHA256 is displayed.
4. Provide name (UTF-8 max 64 bytes), symbol (max 16 bytes), decimals 0–18,
   and a positive integer whole-token supply that fits uint256 after scaling.
5. Estimate cost and read account, Chain ID, RPC, nonce, upper-bound fee in SCV,
   and creation-payload hash. Review the exact artifact and fees.
6. Confirm once. Wallet persists a **prepared** journal record before
   broadcasting. A returned hash becomes **submitted**; unknown outcome
   remains **unknown**, never automatically retried.
7. Refresh receipt/contract status. Confirmed requires successful on-chain
   receipt + correct ERC-20 inspection + expected current on-chain owner.
8. The **Register in Faucet** action fills the existing registration form.
   Faucet checks cryptographic ownership independently. Public provisional
   listing remains a separate backend dependency (6559+).

### Fail-safe cases

- Invalid/expired quote or changed account, chain, nonce, RPC, payload: reject.
- Insufficient gas/balance or abnormal estimate: reject.
- Definitely not sent: journal `not_sent`, a new preview is required.
- Network write timeout or unknown broadcast result: journal `unknown`.
  **Never resubmit automatically.** An operator must check chain/nonce and
  transaction history before manually resolving it in a later controlled flow.
- Broadcast succeeds but local journal write fails: screen prints **tx hash**.
  Save it privately; do not retry.
- RPC receipt `status=false`: `reverted`; contract cannot be registered.
- Receipt success but invalid metadata/owner: `review` instead of confirmed.
- Journal corrupt or unreadable: refuse writes, do not erase or reset.

### Known limits / not accepted yet

- No compiled deployable artifact is committed; local solc compilation and
  independent verification are prerequisites.
- Exact Solidity binary has not been run on a local EVM or Testnet from here.
- `flutter analyze`, Flutter focused tests, app startup and actual testnet
  deployment remain **pending in the user's environment**.
- No automatic gas repricing, replacement transactions, arbitrary contract
  deployment, multisig deployer, or runtime on-device Solidity compiler.
- `SharedPreferences` journal is not a cross-device durable ledger; retain
  transaction hash and explorer references. An unresolved no-hash attempt
  requires manual investigation before a new deployment.
- Windows DPAPI persistence is mitigated by impl11 but requires repeated
  real-device/restart acceptance; no destructive migration is attempted.
- No changes to Faucet, funds, deployments or administrative routes were made.
- Dependency upgrades and certificate hardening remain deferred unless critical.

## Focused validation commands

```powershell
flutter analyze
flutter test test/features/contracts/erc20_deployment_artifact_test.dart
flutter test test/features/contracts/contract_deployment_repository_test.dart
flutter test test/features/faucet/tracked_contract_repository_test.dart
flutter test test/features/faucet/owner_erc20_preflight_test.dart
flutter test test/app_route_category_test.dart
python -m unittest discover -s test/features/contracts -p test_*.py -v
python tool/verify_phase10_impl12_contract.py
```

Do **not** make a live deployment until Flutter tests and compiler build are
verified and a separate explicit Testnet transaction is approved.
