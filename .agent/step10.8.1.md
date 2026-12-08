# SCAVIUM Wallet Phase 10 impl10.1 — focused correction / delivery repair

Source: operator's complete `scavium-wallet-10.impl10.zip` (2026-12-08). Do not reconstruct or modify Faucet.

1. Fix `const_eval_property_access` on the three optional `chainId` arguments in `TrackedContractRepository`. Dart requires compile-time-constant defaults; resolve `chainId ?? AppConfig.current.chainId` inside each operation. Explicitly supplied chain IDs must remain authoritative.
2. Restore `test/features/faucet/tracked_contract_repository_test.dart` and `tool/verify_phase10_impl10_contract.py`, both present in the previous impl10 partial archive but absent from the operator's complete impl10 ZIP. The earlier `.log` is a historical artifact and is not required for compilation.
3. Focused test: default and explicit chain selection, account scoping, write serialization, malformed records, bad or stale inspections. No live RPC transactions or Faucet writes.
4. **Do not** change the historical Windows wallet secure-storage implementation in this correction. The reported `CryptUnprotectData()` failure can cause key material to become unavailable. Preserve the affected files and recovery materials; investigate independently before declaring the startup issue resolved.
5. Keep the existing app bootstrap zone warning and onboarding overflow tracked as separate defects; neither is accepted nor corrected in this patch.
6. Require operator `flutter analyze` and focused tests before calling impl10.1 locally accepted. Offline static verification alone is insufficient.
