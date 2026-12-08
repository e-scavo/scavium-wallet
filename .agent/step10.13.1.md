# SCAVIUM Wallet Phase 10 — impl13.1 (corrective)

**Source of truth:** operator-supplied complete `scavium-wallet-10.impl13.implementado.zip`.

## Diagnosis

Operator's `flutter analyze` passed cleanly; 12/12 focused Flutter tests,
3/3 Python tests, historical impl12 20/20 and impl12.1 8/8 passed. The sole
`impl13` structural check failure, `journal-hash-before-broadcast`, was due
to an exact one-line substring test for a Dart callback that `dart format`
split across lines. Verified the real coordinator still persists the `signed`
state and its matching transaction hash before the RPC's sole send.

## Correction

- Replace the brittle one-line substring with a formatting-tolerant check of
  the exact callback, journal transition, `signed` state and matching hash.
- Include positive one-line/multiline and negative state/hash/callback tests.
- Leave ALL production Dart, Solidity, nonce handling, journal formats, secure
  storage and Faucet API untouched. No real chain operations.

## Validation

```powershell
python tool/verify_phase10_impl13_contract.py
python tool/verify_phase10_impl13_1_contract.py
python -m unittest discover -s test/features/contracts -p "test_*.py" -v
```

No new Flutter analyze or Dart tests are required by the verifier-only change;
operator may run them to reconfirm the existing impl13 baseline. Real Solidity
compilation, DPAPI Windows acceptance and any Testnet CREATE remain pending.
