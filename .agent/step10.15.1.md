# Phase 10 — impl15.1 — missing focused test corrective

- Start from the operator's complete impl15 ZIP, not the previously staged tree.
- Restore exactly `test/lock_return_and_focus_test.dart` from impl15 original incremental.
- Verify impl15 manifest-required files exist in the full exported ZIP using `python tool/verify_phase10_impl15_1_presence.py --zip <full-zip>`.
- Run `flutter analyze`, `flutter test test/lock_return_and_focus_test.dart test/native_file_dialog_lifecycle_test.dart`, then `python tool/verify_phase10_impl15_contract.py` in the operator's Windows environment.
- Do not modify production code, secret storage, RPC transactions, Faucet, or dependency versions in this corrective subiteration.
- After tests pass, resume manual focus/PIN acceptance; do not assume public listing of SCTEST1 until Faucet confirms it.
