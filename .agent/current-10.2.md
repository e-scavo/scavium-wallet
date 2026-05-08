# Agent Step 10.2.0 — Implement Faucet Client, Models, Errors, and Repository

Scope:
- Implement `lib/features/faucet/` domain/data/application layers.
- Add AppConfig Faucet environment values.
- Ensure invalid/expired/used challenge retry occurs once only.
- Ensure invalid signatures are not retried automatically.

Validation:
- `fvm dart format` on changed Dart files.
- `fvm flutter test test/features/faucet`.
- No logs or error messages expose private keys, mnemonic, seed phrases, or full signatures.
