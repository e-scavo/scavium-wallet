# SCAVIUM Wallet — Phase 10 impl6 — Cross-project code audit

Baseline: `scavium-wallet-10.impl5(1).zip` (488 entries). Cross-project reference: `scavium-netgen-phaseX.impl26.iter6556-6558.implementado.zip` (7,064 entries). No backend file is part of this Wallet delivery.

## Evidence-backed functional matrix

| Capability | Wallet source evidence | Faucet 6558 source evidence | Evidence status |
|---|---|---|---|
| Profile, accounts, backup and signing | `lib/features/wallet/`, `lib/features/signing/` | backend verifies personal signatures | Implemented code and focused tests exist; no live end-to-end acceptance in this audit |
| SCAV network and native/ERC-20 sends | `lib/features/blockchain/`, `lib/features/assets/` | existing RPC/on-chain integrations | Code present; no live transfer in this audit |
| Local token import and display | `lib/features/assets/{application,data,presentation}/` | separate public catalog | Local tokens are not Faucet registration |
| Faucet challenge/claim | `lib/features/faucet/` (impl5) | `handler.go` routes `/api/v1/wallet/challenge`, `/api/v1/claim` | Existing challenge + exact-message signing + claim, synthetically tested |
| Public Faucet catalog | `faucet_client.dart` and `faucet_screen.dart` | `GET /api/v1/tokens` | Existing, not rebuilt |
| ERC-20 owner submission | **impl6** `faucet_owner_models.dart`, `faucet_owner_repository.dart`, `faucet_owner_screen.dart` | `POST /api/v1/wallet/tokens/register` in `handler.go:2130` | New Wallet client and UI; needs live validation; 202 response is not publication |
| Owner campaign list | **impl6** same owner modules | `GET /api/v1/wallet/campaigns` in `handler.go:2644` | New signed/paginated client and UI; one-time proof currently in URL query |
| Owner campaign create/update/disable | **impl6** same owner modules | `handler.go:2644,2766` | New Wallet UI and client using body proofs and CAS/keyed mutation for updates; acceptance pending |
| Token administrative review/activation | No Wallet admin UI (correct) | `/api/v1/admin/token-registrations`, `/api/v1/admin/tokens/` | Explicitly reserved to SCAVIUM admin; permission boundaries preserved |
| Contract compilation/deploy | No contract source/artifact, compiler, deploy UI or deployment receipt tracker found under Wallet `lib/` | Faucet expects already-deployed ERC-20 | Not implemented in this ZIP; should not be mistaken for token import/send |
| Individual Faucet instance provisioning | No Wallet instance provisioner found | No public wallet-owner instance create endpoint in `handler.go` | Not supported by current contract; campaigns share existing Faucet |
| Owner-managed invite/allowlist audiences | No Wallet management UI/API | Only admin invitation/allowlist routes in `handler.go` | Not available as owner self-service; scope can be expressed but audience remains admin-controlled |
| Owner registration status/history | New UI retains most recent submission response only | Admin list exists; no owner-scoped registrations listing route | Cannot refresh review state after session; requires dedicated backend owner API |
| Campaign metrics/usage | No owner metrics panel | `domain.CampaignUsage` exists; no public owner-specific usage endpoint | Not owner-accessible; requires scoped API |

## Actual wire contracts verified against Go source

- `walletTokenRegistrationRequest` in `cmd/scavium-faucet/internal/httpapi/handler.go:2108`: `owner_address`, `token_id`, `symbol`, `name`, `type`, `address`, `decimals`, `amount_wei`, `daily_budget_wei`, `wallet_challenge_id`, `wallet_signature`, optional `fingerprint`. Wallet enforces `type: erc20` and a nonzero contract address; backend rejects native registrations.
- `walletOwnerCampaignRequest` embeds `admin.CampaignRequest` (`internal/admin/admin.go:167`) with `id`, `name`, `token_id`, `scope`, `budget_wei`, `enabled`, `starts_at`, `ends_at`, `owner_address`, `expected_updated_at`, `request_key` and wallet proof. GET uses `owner_address`, `wallet_challenge_id` and `wallet_signature` query parameters, plus `limit`/`offset`.
- Real Go `domain.Campaign` / `domain.FaucetTokenRegistration` structs lack JSON snake-case tags (`internal/domain/models.go:145–190,279–292`), so HTTP responses expose PascalCase members such as `ID`, `TokenID`, `Status`, `BudgetWei`, `UpdatedAt`. New Wallet parsers accept these and explicit lowercase alternatives.
- Backend 6558 requires a fresh challenge for each owner action. Wallet reuses the already implemented exact-message `FaucetWalletProofService`, which validates the active profile before signing.

## Critical risk and integrity decisions

1. **Proof material in GET URLs.** The 6558 owner campaign listing contract puts `wallet_signature` in the query. A short-lived, consumed proof is not equivalent to a permanent credential, but URLs can be logged by proxies/diagnostics. The client never logs the URL or echoes it in error messages. Recommend an owner `POST .../list` proof-body route in Faucet 6559+, then migrate Wallet. Treat this as an API hardening priority, not an admin permission shortcut.
2. **Precision.** Go serializes `*big.Int` campaign `BudgetWei` as a JSON number. Browser JSON parsing can lose precision for large amounts. Wallet impl6 refuses to infer an exact amount from a JSON `num`; the edit form forces manual exact decimal entry. Recommend server serialization as decimal string in a new versioned owner response.
3. **Mutation ambiguity.** A lost response after 202/201/200 may follow a committed operation. The owner client does not retry POST/PUT/disable automatically. Updates use `expected_updated_at` and unique `request_key`; disables send a unique key; failures require a new read/check. Challenge replay is never attempted across unrelated actions.
4. **SCAVIUM authority.** A signed registration proves wallet address control, not on-chain ERC-20 admin/owner rights. Review, optional verified enablement, policy, fund availability and campaign authorization remain enforced by Faucet. New UI must not advertise automatic approval.
5. **Current pubspec build credential.** `pubspec.yaml` contains an embedded development MSIX certificate password. It was present in the input ZIP and is not changed by impl6 to avoid unexpected signing/build disruption. Rotate/remove it from tracked configuration and inject via a secure release pipeline before distribution; confirm whether the corresponding certificate exists or is used.
6. **No SDK and no remote side effects.** Flutter/Dart executables were not available in the audit container. The tests added in `test/features/faucet/faucet_owner_integration_test.dart` are not claimed as executed; the operator should run them before live usage. No RPC, token, contract, funds, or production endpoints were invoked.

## First implementation order and acceptance gates

1. **Phase 10 impl6 (this ZIP):** owner ERC-20 registration request, campaign list/create/update/disable screens, safe proof orchestration and focused synthetic HTTP tests. Requires local Flutter tests + staging acceptance before calling it operationally complete.
2. **Faucet independent 6559+ specification:** signed POST listing without proof in URL; owner registration status/history; usage read API; decimal string amount fields; owner invite/allowlist APIs if intended. See `faucet_6559_wallet_owner_api_requests.md`.
3. **Wallet Phase 10 impl7:** integrate owner registration status/history and owner campaign usage when backend exposes them; improve live request reconciliation, invitations and allowlists as supported. Verify across Desktop/Web/Android/iOS staging.
4. **Wallet Phase 11 candidate:** contract build/deploy interface only after choosing audited token source/artifacts, signing/gas/nonce semantics, chain ID gating, receipt confirmations and deployment rejection recovery. Registration should consume an already deployed and verified address; do not generate arbitrary unreviewed bytecode in Wallet.
5. **Independent Faucet provisioning:** decide whether “create a personal faucet” means a campaign inside shared Faucet (already partly possible) or an independent instance with budgets/treasury/runtime (no contract/API in 6558). Do not pretend these are equivalent.

No numerical completion percentage is asserted: source presence, synthetically covered behavior, and live acceptance are separate statuses.
