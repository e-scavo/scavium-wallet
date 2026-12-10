# Phase 10 impl21.3 — Exact-hash funding reconciliation (candidate)

Base: `scavium-wallet-impl21.2.implementado.zip`, SHA256
`066c35188aaffe2dd3fe3912577324a0a2816723c747610426d40730c36ae65a`.

## Proposed 6566 compatibility boundary

Owner-scoped `GET /api/v1/wallet/campaigns/{campaign_id}/funding/deposits/{tx_hash}`.
Query: `asset` (`erc20`/`scv`), `owner_address`, `wallet_challenge_id`,
`wallet_signature`, using a fresh owner proof. No amount and no mutation.
HTTP 200 only, JSON fields `chain_id` (decimal string), `campaign_id`,
`token_id`, `owner_address`, `asset`, `tx_hash`, `status`, `credited_amount_wei`
(decimal string). `status` is `not_credited` (amount exactly `"0"`, global
absence) or `credited` (exact positive amount from the original observation).
All identities must match the persisted deposit. Any other status, HTTP
error, malformed response or attribution conflict fails closed.
The endpoint is proposed, not verified against a deployed 6566 backend.
The backend must use authoritative global hash uniqueness, atomic POST
uniqueness and no caching. 6564 POST payload and existing default-on flags
are unchanged. 6565 remains compatible for other flows, but does not support
the new recovery lookup; never interpret its 404 as no credit.

## Recovery

1. Refresh funding, load recovery journal, select original hash.
2. Select `Reconcile previous deposit with Faucet`. GET only (plus fresh proof).
   If a matching credit exists, update recovery journal first, then transfer
   journal. No POST. Refresh the snapshot separately.
3. For authoritative `not_credited`, re-inspect canonical chain and fresh
   policy, require exact saved scope, amount, recipient and secure transfer
   observation/nonce, then repeat GET. Record a state-preserving audit event.
   Durable state remains `submittedUnknown`; no permission survives restart.
4. Only after independent human consent, register the original hash.
   Re-inspect and re-check policy/context, repeat exact-hash GET; if credited,
   reconcile without POST. Otherwise persist `submittedUnknown` again using
   CAS on saved record and fresh status, then use the existing single POST.
   HTTP 201 follows existing credit acknowledgement rules.
5. On explicit 422, preserve uncertainty barrier and record `post_422_invalid`.
   A 409 attribution/duplicate, timeout, malformed result, 503 or storage
   problem never authorizes replay. Legacy known 409 stale/unconfirmed
   semantics remain for initial (non-reconciled) submissions.
6. Secure transfer journal stays blocking until matching credit is confirmed.
   New quote/send controls block known unresolved transfers; review reloads
   journal before displaying a confirmation and service-level gate remains.
   Cross-device races rely on backend atomic global uniqueness.

The local v1 recovery schema is retained; optional `history` records new
state transitions and reasons, not secrets. Legacy records without history
remain readable. No fabricated historical timestamps. No migration that
deletes, clears or silently unlocks prior records. A successful absence lookup
is not a reservation. The in-process lock and CAS are not a cross-device lock.

## Validation / acceptance

Candidate only: SDK fragments failed exact SHA256 in this session and
Dart/Flutter executables were not available. No partial extraction, alternate
SDK, dependency changes or network build. Source checks and package integrity
are not compilation or mock runtime evidence. Apply by ZIP extraction (do not
autoformat while applying), run verifier, analyzer and targeted tests. If the
IDE formatter changes files, preserve strict manifests and return the full
applied ZIP for normalization audit; never weaken hash verification.
No real network write, credit, SCV funding, activation, claim, or deploy was
performed. Await definitive 6566 API contract and local tests before use with
live money, including TESTNET.

Live acceptance after 6566 and successful local tests: existing campaign
`sctest1-pilot-1`, original hash
`0x98280213961bda90705b8d9083940413265bb46e639770b6fd8faef7be984122`.
First prove not_credited via read-only reconciliation, retain both journals,
and stop before new explicit deposit-registration consent. No new transfer.
