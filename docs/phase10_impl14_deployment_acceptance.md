# SCAVIUM Wallet — Phase 10 impl14: deterministic CREATE acceptance

**Base:** the complete operator ZIP `scavium-wallet-10.impl13.1.implementado.zip` (575 entries). The impl13.1 corrective verifiers were reported PASS (27/27 and 6/6; 8/8 Python tests). No chain writes were authorized or made for this cut.

## Problem, scope and improvement

Previously Wallet matched the real transaction hash, sender, nonce, CREATE input, receipt status, contract metadata and `owner()`, but did not check that the receipt's reported `contractAddress` is the **unique deterministic EVM CREATE address** derived from the sender+nonce. It also did not confirm the token's on-chain `totalSupply` against the human-entered whole-token supply.

Impl14 adds both checks *before* transitioning the local deployment journal to `confirmed` or making the **Register in Faucet** action available:

1. `ContractCreateAddress.fromSenderAndNonce`: calculate the address as the last 20 bytes of Keccak-256 of RLP `[sender (20 bytes), nonce]` (regular `CREATE`, not `CREATE2`), following canonical RLP encoding including zero nonce and the 127/128 boundary. No RPC writes, signatures or secrets.
2. `ContractDeploymentAcceptance.matches`: require receipt address equals the calculated CREATE address, inspection observes that exact address on the configured chain, expected name/symbol/decimals/owner match, non-empty runtime code SHA-256 is supplied, and `totalSupply == wholeSupply * 10**decimals`.
3. `ScaviumRpcService.getErc20TotalSupply`: strict read-only `eth_call` for the template's mandatory ERC-20 `totalSupply`, with chain validation, nonzero uint256 bound and no fallback to invented/default supply. Read failures leave the journal unresolved rather than pretending it was accepted.
4. Display the predicted CREATE address in the confirmation dialog, alongside account/chain/nonce/gas/payload hash. It is not a contract address until the transaction has actually succeeded.
5. A new domain Flutter test uses Keccak/RLP vectors independently generated with OpenSSL's `KECCAK-256` for nonce 0, 1, 127, 128, 255 and 256, plus explicit negative tests for receipt address, nonce, chain, name, symbol, decimals, owner, code fingerprint and total supply.

The prior impl12 static checker is updated only to follow the delegated owner-verification predicate in the new domain helper; it still requires receipt status/address and the ERC-20 read. No legacy runtime behavior is removed.

## Safety and acceptance boundaries

- **No new signing, RPC broadcasts, retries or recovery/reset operations.** The existing signed-hash-before-broadcast journal contract is preserved; outstanding attempts remain blocked.
- The fixed-supply supply comparison is valid for this pinned template even after token transfers (the user's `balanceOf` can change, `totalSupply` cannot). A transfer of ownership after deployment may require review; we do not claim historical ownership proof from a current `owner()` call.
- These checks **do not authenticate a compiler** or prove that the loaded user-supplied JSON came from Solidity 0.8.30. The canonical compilation is STILL needed, including an independently verified creation bytecode. Runtime-code fingerprint alone is not an audit. Malicious RPC responses, reorgs and finality/dual-RPC evidence are not ruled out merely by returning the expected metadata and address.
- Acceptance is for an **observed** successful CREATE receipt and fixed-supply metadata, not necessarily independently finalized chain history; no real SCAVIUM Testnet deployment has been executed or accepted by this cut.
- Faucet still makes all cryptographic owner and policy decisions. There is no provisional-publication backend modification in this ZIP.
- Windows DPAPI persistence and the separate full platform QA remain pending operational validation. No dependency or MSIX changes.

## Focused operator validation

```powershell
flutter analyze
flutter test test/features/contracts/contract_deployment_acceptance_test.dart test/features/contracts/contract_deployment_intent_test.dart test/features/contracts/contract_deployment_repository_test.dart
flutter test test/features/contracts/erc20_deployment_artifact_test.dart
python tool/verify_phase10_impl12_contract.py
python tool/verify_phase10_impl12_1_contract.py
python tool/verify_phase10_impl13_contract.py
python tool/verify_phase10_impl13_1_contract.py
python tool/verify_phase10_impl14_contract.py
python -m unittest discover -s test/features/contracts -p "test_*.py" -v
```

All are offline and require no private keys, broadcast or Testnet fees. Do **not** make a live deployment without explicit authorization and independently compiled source.

## Next functional closure

- Produce independently reproducible `solc 0.8.30` artifact, compare the pinned source hash and creation bytecode; this environment cannot access `solc` or download it.
- Windows restart/persistence acceptance with a backed-up disposable Wallet; investigate any unexpected exit (a bare `Lost connection to device` alone is not a DPAPI diagnosis).
- After separate explicit Testnet transaction authorization: exercise quote -> sign -> one broadcast -> receipt -> CREATE/metadata/supply acceptance -> Faucet registration -> own campaigns, including backend 6559+ provisional-publication contract when implemented. No admin panel duplication.
