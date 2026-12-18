# Phase 10 impl26.2.6 — isolated owner reads and deployment portability

Base: operator ZIP 26.2.5.1. Faucet 6574 and frozen 6572 r2 unchanged. Do not replay accepted Testnet payments or mutate the pilot.
- Review owner authentication from active local account through fresh challenge, verified signing key and signed GET; invalidate upon lock/unlock or account transition. Keep proof wire format, legacy classification, journals and backend authorities.
- Validate campaign owner, managed lifecycle owner/chain and claim campaign scope at the HTTP response boundary. Do not infer identity of legacy catalog records without owner fields; backend authorization remains decisive. Hide private resource screen while locked and check account again after asynchronous reads.
- Complete presentation of exact fixed-point balances: zero and integer without fractional tail; only redundant zeros of a noninteger subdued in both themes. Do not change raw amounts, estimate or send semantics.
- Write the marker as 65 exact ASCII bytes independent of OS; validate byte-for-byte before swap and give actionable phase diagnostics; preserve TLS, no-store, bridge hashes and rollback. No manual browser storage deletion.
- Run only focal checks and offline synthetic fixtures; actual Chrome/TESTNET acceptance must use operator-controlled test accounts and authorized Wallet deployment. Do not claim RC3/RC4 accepted until evidence.
- See docs/phase10_impl26_2_6_rc3_acceptance.md and latest .agent/commands.md. Preserve historical manifests; new manifest verifies this delta.
