# Agent Step 10.1.0 — Document Faucet Phase 30 Integration Contract

Scope:
- Read `docs/phase10_scavium_wallet.md`.
- Confirm the Wallet/Faucet contract against `scavium-netgen/cmd/scavium-faucet`.
- Include dynamic token catalog contract from `GET /api/v1/tokens`.
- Do not implement code before the documentation contract is complete.

Validation:
- Faucet challenge request uses `address`.
- Faucet challenge response uses `id`, `address`, `message`, `expires_at`.
- Claim proof fields are `wallet_challenge_id` and `wallet_signature`.
- Token catalog response is `{ "tokens": [...] }` with public-safe token metadata.
- The Wallet must sign the exact returned `message` string.
