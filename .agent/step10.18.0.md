# Phase 10 impl18 — exact campaign funding preparation

Use complete operator Wallet impl17.1, independent Faucet DEV 6563.1 as contract. TESTNET 6563 reported deployed. No transfers, real credit, activation or claim authorized.

- Mirror full-budget activation targets with BigInt, distinguishing cumulative credit from available/reserved/spent and shared balance; no target for missing/invalid gas quote.
- Handle HTTP 201 committed-credit acknowledgement with optional snapshot only for `credited_chain_snapshot_pending`; strict GET and identity checks. Invalidate evidence acknowledgement on hash/asset change, block repeat hash in mounted panel, clear stale snapshot and ignore prior resource revision responses.
- Preserve default manual read on, deposit off, existing proof wire format, and no global admin API. Run focused mocks and structural regressions, official Offline v1.0 analyses under isolated namespace, no Pub or platform builds. Temporary graph/loopback support for focused tests only; no resources or dependency modifications.
- Update handoff and audit; partial ZIP only new/modified Wallet source/docs/tests, SHA256 manifest. Do not include SDK/cache/generated state or Faucet code. Real acceptance is separate.
