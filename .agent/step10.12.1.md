# SCAVIUM Wallet Phase 10 — impl12.1 (analyzer follow-up)

**Source of truth:** `scavium-wallet-10.impl12.implementado.zip`.

## Corrective scope

- Replace the deprecated `EthPrivateKey.extractAddress()` in the contract-CREATE signer check with the existing synchronous `EthPrivateKey.address` property.
- Preserve address-to-quote comparison, chain/nonce checks, journal-before-broadcast, single write path, and existing security behavior.
- No Solidity, Faucet/backend, signing flow, persistence format, dependencies or key-management changes.
- Include read-only regression contract and reproducible incremental manifest.

## Acceptance on developer's Windows machine

```powershell
flutter analyze
flutter test test/features/contracts/erc20_deployment_artifact_test.dart test/features/contracts/contract_deployment_repository_test.dart
flutter test test/features/faucet/tracked_contract_repository_test.dart test/app_route_category_test.dart
python tool/verify_phase10_impl12_contract.py
python tool/verify_phase10_impl12_1_contract.py
```

Do **not** execute real contract deployment until the artifact is independently compiled/verified, wallet persistence restart behavior is accepted and a separate explicit authorization is given. Treat a passed test as a test, not a Testnet acceptance.
