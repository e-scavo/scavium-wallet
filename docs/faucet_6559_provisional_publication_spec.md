# SCAVIUM Faucet — implementation 26 / PhaseX 6559+ — Public listing vs distribution vs curation

**Specification for the separate Faucet development line; no Faucet code is modified by Wallet impl8.**

## Product decision (7 Dec 2026)

An authenticated contract owner should be able to submit an ERC-20 and, **after the backend has verified genuine on-chain authority and required policy checks**, obtain a public **provisional / non-curated listing** without waiting for manual curatorial review. SCAVIUM continues to moderate, revoke, suspend and ultimately curate. Official curation does **not** create an Exchange trading pair; Exchange is independent and later.

The signature of a Wallet EOA alone proves control of an address and **does not** prove authority over an arbitrary ERC-20 contract. Verification must bind chain ID, contract address, caller and on-chain owner()/supported access-control role; chain observation must be fresh/canonical. Where authority cannot be confirmed, retain pending/manual review; never publish an unverified claim as a verified owner. Keep anti-spam, impersonation, trademark, funding and policy controls under SCAVIUM.

## Evidence from reference 6558

- `internal/config/config.go`: `SCAVIUM_FAUCET_TOKEN_AUTO_APPROVE` opt-in, default off.
- `internal/faucet/persistent_service.go` `SubmitTokenRegistration`: with opt-in and a compatible authority reader it invokes `chain.VerifyERC20Authority`, requires matching name/symbol/decimals and commits verified evidence atomically; otherwise creates a pending registration.
- `internal/store/sqlite/store.go` `createVerifiedTokenRegistration`: sets registration to `approved`, persists durable evidence/audit, but inserts the corresponding `faucet_tokens` row with `enabled = 0`.
- `internal/httpapi/handler.go` `handleFaucetTokens` + runtime catalog: `GET /api/v1/tokens` exposes *enabled* Faucet tokens; a verified `approved` registration is therefore **not automatically visible** in the public enabled-token catalog.

**Conclusion:** 6558 already has a significant on-chain verification foundation. Its `approved` status is not the same thing as public listing or distribution. Do not remove the disabled/funding/safety barrier merely to make a token visible; introduce a distinct public discovery state or explicitly designed semantics.

## Requested separate Faucet contracts

1. **Public token discovery (new view or dedicated endpoint).** Expose `listed_provisional` and `curated` independently of distribution/claims eligibility (`distribution_enabled`). An owner-verified token may become publicly discoverable while remaining ineligible for funded claims. Define explicit public metadata, contract address, chain ID, display status, and safe moderation outcomes. Avoid conflating this endpoint with today's `GET /api/v1/tokens` claim catalog.
2. **Permission-scoped owner status.** Authenticated owner list of registrations with `pending`, `approved`, `rejected`, `listed_provisional`, `curated`, `suspended`, and separate `distribution_enabled` as appropriate; return truthful fields, not fabricated transitions. Make state transitions auditable, atomic and idempotent. Include owner-filtered history; no admin credentials in Wallet.
3. **Moderation/curation.** Existing SCAVIUM admin frontend/backend remains sole authority to curate, unpublish/suspend, reject, revoke and block unsafe actors. On-chain ownership/role revocation and chain reorgs must affect listing/distribution correctly.
4. **Campaign eligibility.** Owner campaign create/update/disable still requires authorization over the specific enabled Faucet token and sufficient treasury/funding/policy checks. A provisional listing **must not** silently authorize distributions. Use the existing owner API permissions.
5. **Proof transport and exact amounts.** Migrate signed owner campaign list from GET query to POST JSON body; use decimal strings for 256-bit amounts, and provide bounded owner usage summaries. See `faucet_6559_wallet_owner_api_requests.md`.
6. **Cross-device and signature contract.** Wallet 6558 currently signs the exact personal challenge returned by Faucet. Any future EIP-712 structured challenge must be versioned and jointly migrated, with domain separation (chain ID, backend audience, action, expiry, nonce) and replay rejection. Do not send EIP-712 signatures to an endpoint expecting a personal signature.

## Proposed acceptance gates (Faucet chat)

- Verified owner + matching ERC-20 metadata can reach provisional public discovery, while claim distribution remains disabled unless separately authorized.
- Nonowner, revoked owner, wrong chain, stale/reorg evidence, unsupported ownership patterns and replay cannot self-publish.
- Pending/manual-review submission is not presented as published or curated.
- Curation is assigned only by SCAVIUM admin; admin suspension immediately removes or clearly marks the public record as appropriate.
- Public listing and distribution can be audited independently, with clear tests for token catalog compatibility.
- No broad Go suite until agreed; no live Testnet writes, funds or production changes without operator authorization.
