# Phase 10 — Step 10.24.0 — Windows Desktop owner catalog closure

## Inputs
- Operator-applied full Wallet impl23; immutable source of truth.
- Faucet impl26 6569.2 full ZIP and `SCAVIUM_Faucet_Impl26_WALLET_OWNER_CATALOG_Corte6569.md`.
- No new claim, deposit, administrative action or Testnet mutation authorized.

## Goal
Integrate public discovery, owner tokens/registrations, metadata, invitation/allowlist audiences, claims history, durable idempotency and recovery. Preserve financial and claim journals unchanged.

## Functional requirements
1. Consume `/api/v1/catalog/tokens` and `/api/v1/catalog/campaigns` explicitly with safe pagination; distinguish `published`, `curation_status` and `distribution_enabled`.
2. Connect public campaign selection with the existing live exact pair compatibility; never treat indicative catalog eligibility as a claim authorization.
3. Use fresh owner-signed proof on all privileged GET requests; no global admin credentials.
4. Implement only allowlisted metadata/invitation/allowlist mutations with a persisted exact request and secure random key before any request.
5. Retry pending mutation only with explicit human consent, same original key/body, fresh challenge, no automatic new operation.
6. Preserve current-account/lock checks and the previous funding, claim, contract and campaign flows.
7. Deliver only newly created and modified paths with strict SHA256, tests and audit.

## Acceptance
Static verification; `flutter analyze` and `flutter test test/features/faucet` on FVM Windows. Verify new read-only discovery and signed GET, then seek separate authorization for each live mutation. No operation on the remaining campaign budget.
