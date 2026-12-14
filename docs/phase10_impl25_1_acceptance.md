# Phase 10 impl25.1 — local acceptance correction

Base: `scavium-wallet-impl25.implementado(1).zip`, SHA256 `ac5d0cbbe307359c995f3d51665e8510b40e2be05a69da4ffc731462f0148c86`.
Backend reference: Faucet Impl26/6571, accepted TESTNET as reported by operator.
No production Dart sources, runtime journals, keys, or backend files changed.

Historical manifest is preserved. Two original entries match after CRLF-to-LF
normalization; four do not (client, reverify journal, panel, reverify test).
The original delivery bytes are not available for comparison; their differences
cannot be attributed solely to formatting. The new manifest pins the supplied
base's current content plus the explicitly corrected test and tooling. It is
not retrospective proof of original delivery integrity.

The eight Dart analyzer diagnostics are addressed by making the test helper
private and adding seven explicit braces. Python verifier accepts only CRLF/LF
conversion, checks the entire inherited manifest scope and reports all mismatches.
Historical manifest itself is included in the new integrity scope.

Operator evidence for impl25: 20/20 static, 4/4 Python, 15/15 focused Flutter,
217/217 Faucet Flutter, build PASS, eight analyzer infos and manifest FAIL.
Repeat locally for impl25.1:
```
python tool/verify_phase10_impl25_contract.py --check-delivery
python test/features/faucet/test_verify_impl25_contract.py
flutter analyze
flutter test test/features/faucet/faucet_registration_reverify_6571_test.dart
flutter test test/features/faucet
```
The preceding impl25 handoff's TESTNET deployment prerequisite is now reported
satisfied. Local impl25.1 acceptance and separate explicit owner authorization
remain mandatory. Do not execute reverify automatically. No original register
POST, new contract, distribution, campaign, deposit, claim, SQLite modification
or deletion of original journals. On uncertainty, authenticated GET only.
