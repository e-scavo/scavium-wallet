# SCAVIUM Wallet — Phase 10 impl13.1 corrective handoff

- **Base**: full operator ZIP `scavium-wallet-10.impl13.implementado.zip` (570 entries; ZIP SHA256 recorded in the delivery audit).
- **Operator validation for impl13**: `flutter analyze` clean; 12/12 targeted Flutter tests; 3/3 Python tests; impl12 20/20 and impl12.1 8/8 structural checks. Impl13 structural checker 26/27 due only to the `journal-hash-before-broadcast` formatting assumption.
- **Root cause**: `dart format` split `onSignedTransactionReady: (signedHash) => journal.transition(...)` across multiple lines. Source and RPC callback order were reviewed; the hash acknowledgement is still awaited before `sendRawTransaction(signed)`.
- **Impl13.1 change**: only the offline verifier and new regressions, plus continuity/documentation. The replacement accepts Dart whitespace but still requires `state: 'signed'`, `txHash: signedHash`, the matching journal callback and all existing checks. This is static verification, not proof of persistence durability.
- **No runtime changes**: all Dart and Solidity byte content, journal schema, credentials, Faucet backend and network settings are unchanged. No live chain writes.

## Focal commands

```powershell
python tool/verify_phase10_impl13_contract.py
python tool/verify_phase10_impl13_1_contract.py
python -m unittest discover -s test/features/contracts -p "test_*.py" -v
```

No need to re-run the heavy Flutter suite for this checker-only fix. The next functional milestone remains trusted `solc 0.8.30` compilation and bytecode verification, Windows restart/DPAPI acceptance, then separately authorized disposable Testnet deployment and registration in Faucet. Do **not** retry unresolved deployment transactions or downgrade a journal v2 installation.
