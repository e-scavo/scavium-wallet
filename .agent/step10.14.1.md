# SCAVIUM Wallet — Phase 10 impl14.1 (native picker / PIN focus)

Base: full operator ZIP impl14. Symptom: artifact JSON native file picker caused PIN prompt then Home because AppLifecycleGuard locked on transient `inactive` and LockScreen navigated Home after unlock.

Change: scoped, 2-minute max native file dialog lifecycle exception **only for `inactive`**; `hidden`/`paused`/`detached` still lock. Apply to artifact picker and backup import/export native dialogs. No route changes, no key changes, no chain writes, no dependency upgrade.

Focus tests: `flutter analyze`, `flutter test test/native_file_dialog_lifecycle_test.dart`, existing contract focused tests, `python tool/verify_phase10_impl14_1_contract.py`; test manual Windows file selection and cancellation before any on-chain deployment. See `docs/phase10_impl14_1_native_picker_focus.md`.
