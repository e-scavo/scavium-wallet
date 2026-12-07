# Proposal for SCAVIUM Faucet — independent Implementation 26 6559+ backlog

**Specification only.** This file belongs to the Wallet incremental delivery. Do not copy Wallet source into Faucet, bypass the existing global admin service, change live policies, or treat this as an approved backend migration.

Reference: `scavium-netgen-phaseX.impl26.iter6556-6558.implementado.zip`, `cmd/scavium-faucet/internal/httpapi/handler.go`, `internal/domain/models.go`, `internal/admin/admin.go`.

## Requested owner-safe API contracts

### A. Proof-in-body owner campaign listing

Proposed: `POST /api/v1/wallet/campaigns/list` with JSON:

```json
{
  "owner_address": "0x...",
  "wallet_challenge_id": "wch_...",
  "wallet_signature": "0x...",
  "limit": 20,
  "offset": 0
}
```

Response: `200 {"campaigns":[...],"next_offset":null}`. Preserve existing `GET` as a compatibility alias until Wallet migrates. Validate Origin like other proof-bearing endpoints; reject malformed pagination before challenge consumption; consume challenge once, check signature and scope owner filtering in server (never trust owner_address alone), no global admin token on Wallet. Configure request logging to redact proof fields.

### B. Owner token registration status/history

Proposed: `POST /api/v1/wallet/token-registrations/list` with the same signed proof fields and `limit`/`offset`. Return only that verified wallet's submissions. Include registration ID, token_id, contract address, submitted time, review `pending/approved/rejected`, safe review reason, activation status from the authoritative Faucet catalog and last updated time. Do not leak cross-owner requests or admin internal audit details. Request remains distinct from approval/rejection/enablement, which stay admin-only.

### C. Owner campaign usage

Proposed: `POST /api/v1/wallet/campaigns/usage` with owner address, signed proof, and a bounded campaign_id or pagination. Return only owner-verified campaign usage totals and bounded recent aggregate metrics; no ability to mutate treasury/policies and no raw identity/IP telemetry. Properly authorize every campaign/token, not just the supplied owner_address string.

### D. Exact amount representation

For new owner-visible campaign read responses, serialize `budget_wei`/`used_wei` as **decimal strings**, not JSON numbers, and expose explicit `updated_at` RFC3339Nano for CAS. Keep old compatibility response unchanged or version the change. Add tests for 256-bit amounts on JS/Web clients to prevent double precision loss.

### E. Owner invitation/allowlist support (later, separately authorized)

If owner campaigns should offer `invite` and `allowlist` scopes without requiring SCAVIUM admin intervention for every recipient, add proof-scoped owner CRUD for *owned campaigns only* with rate limiting, campaign versioning and atomic audit, while preserving global admin moderation and revocation. Never expose `/api/v1/admin/*` credentials in Wallet.

## Acceptance conditions

- Separate unit/http/store tests on Faucet (focused, not whole suite by default).
- Wrong owner, wrong token, disabled token, revoked ownership and replay must fail closed.
- Durable proof consumption and authorization remain atomic where mutations occur.
- Browser Origin allowlist remains explicit; no wildcard.
- No sensitive proof fields in URL or server logs on the new endpoints.
- No work on live RPC or production environments without operator approval.
- Coordinate exact shapes with Wallet Phase 10 impl7 before modifying either release independently.
