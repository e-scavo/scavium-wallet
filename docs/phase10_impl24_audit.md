# SCAVIUM Wallet Phase 10 impl24 — functional and safety audit

## Features implemented

| Requirement | Implementation |
|---|---|
| Public token discovery | `FaucetClient.catalogTokens`, `FaucetPublicCatalogPanel` |
| Public campaign discovery by token/recipient | `catalogCampaigns`; explicit selection in public Faucet |
| Publication vs curation vs distribution | Typed `FaucetCatalogToken`, dedicated UI labels, old claim gates unchanged |
| Owner token list and registration list | Fresh owner proof per GET, fourth owner tab |
| Owner metadata + visibility | PUT token allowlist, strict fields, user confirmation |
| Invitations | Paged signed GET, create/disable with fresh owner proof |
| Allowlists | Paged signed GET, add/remove with fresh owner proof |
| Claim history | Paged signed GET, amounts as decimal strings, no admin credentials |
| Idempotency and recovery | `FaucetOwnerMutationJournal`, `FaucetOwnerMutationIntent`, explicitly confirmed exact-key retry |
| Account/chain isolation | Journal scope digest; post-await active account and lock checks |
| No historical regression | No change to funding, sender, claim recovery, contract deployment or old storage keys |

## Critical assertions

1. A public entry can be published and provisional while `distribution_enabled=false`; it is not permitted as a claim token. New discovery is advisory; the old public pair compatibility and live signed claim review remain mandatory.
2. Owner GETs use only `owner_address`, `wallet_challenge_id`, `wallet_signature`, limit and offset. A fresh challenge is signed per GET. Full owner query URLs and proof data must never be shown in diagnostics.
3. New owner mutation body includes a backend-validated action, resource ID, `request_key` and proof; actions and paths are allowlisted in the client-side immutable model. The server independently verifies all authorization, resource ownership and replay invariants.
4. Signatures and one-use challenges are never journaled. Invitation code is a secret, stored only in secure storage as part of the exact request and displayed to the owner, never in the error report.
5. The original intent is stored/verified before the first POST or PUT. No auto retry; a 503/timeout/409 leaves it unresolved. The manual retry with fresh challenge is itself a write and not a read-only reconciliation.
6. Cross-account/lock checks fail closed after every async UI transition. The journal and all owner screens use the active account and chain context.
7. No second claim, funding deposit or historical repair was attempted.

## Local validation

- ZIP full sources inspected: base Wallet impl23 (728 files) and Faucet 6569.2 (7638 ZIP entries), CRC PASS.
- Generated source and docs assembled in a partial incremental without deletions.
- Static structure, SHA256 and retained-baseline checks executed with Python.
- Flutter SDK mounted parts failed expected SHA256 `SHA256SUMS-transfer`; therefore **Flutter Analyze and Flutter Test not executed**. This acceptance must be performed on the user's known-good FVM Windows environment before operational acceptance.
- No deploy, internet calls, RPC writes or administrative actions.

## Deferred

- Whole-app Windows UI spacing, overlapping labels and visual cleanup.
- Linux, Android, Web, macOS and iOS acceptance; Web Turnstile solver.
- Cross-process coordination of owner mutations.
- Explicit supervised resolution for a permanently rejected mutation, if needed in actual acceptance.
- A new real provisional ERC20 registration remains independently authorized and unexecuted.
