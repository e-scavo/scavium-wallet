# Agent Step 10.2.0 — Implement Faucet Client, Models, Errors, Repository, and Token Catalog

Scope:
- Implement `lib/features/faucet/` domain/data/application layers.
- Add AppConfig Faucet environment values.
- Consume `GET /api/v1/tokens` and parse dynamic Faucet tokens.
- Send selected `token_id` in `POST /api/v1/claim` while omitting it for legacy/default fallback.
- Ensure invalid/expired/used challenge retry occurs once only.
- Ensure invalid signatures are not retried automatically.

Validation:
- `fvm dart format` on changed Dart files.
- `fvm flutter test test/features/faucet`.
- No logs or error messages expose private keys, mnemonic, seed phrases, or full signatures.
