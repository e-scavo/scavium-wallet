# impl19 — development and acceptance audit

## Sources / toolchain

Operator Wallet ZIP: 654 entries, CRC correct, SHA256
`64c333bd0668cf9adaf8763f963a15b408c41c83e214bbb5237fcf40c7d1aede`.
Independent Faucet 6563.1 ZIP: 7264 entries, CRC correct, SHA256
`477d941e011040cd9980e279b5c70258f4b7cf6b608f1804f0d4f7aefe84fcf7`.
Both continuity document hashes match. Original Offline v1.0 manifests verified;
official init exit 0, Flutter 3.41.5 / Dart 3.11.3. No SDK or package upgrades.
`unshare -Urn` failed (`Invalid argument`); authorized `--allow-unisolated`
used, no certified network namespace. No Pub invoked, no external service
queried; tests use mocks. Temporary package graph derived from verified local
135-package configuration; not delivered. The environment emitted unrelated
spreadsheet warmup warnings during Python startup; official analyzers completed.

## Actual cycles / evidence

1. Baseline Dart focal and integral: exit 0. Read Wallet, Faucet contract and real handlers, established absent destination and public campaign mapping.
2. Implemented claim review, guarded request, response checks, session uncertainty barrier; funding observation and durable local recovery; compact UI. First focal analyzer found one `use_build_context_synchronously` info (exit 1), corrected by mounted check.
3. Formatted code, tightened explicit selection and proof requirement, reran focal Dart: exit 0; first focused Faucet suite 103/103 exit 0.
4. Added narrow 360 and wide 1100 logical-pixel no-snapshot widget tests; final focused suite 105/105 exit 0. Separate opt-in mock registration 1/1 exit 0. Dart integral and Flutter integral exit 0; no issues. No heavy full test suite or platform build.
5. On untouched impl18 base, historical verifier 24/24 structural and 12/12 delivery, exit 0. Reconstruct changed files over base; exact byte comparison and new manifest verifier documented in delivery evidence. Historical manifests and verifiers preserved. Changes LF UTF-8. No files removed.

## Evidence limits / decisions

- The explicit campaign requirement applies to every ERC20 because catalog 6563 does not differentiate owner-registered tokens. Syntactic validation only; semantic compatibility and activation are not yet verifiable publicly. No public API invented. Legacy mode requires a verified native backend default; older deployments lacking config/status fail closed. Native default can change between read and POST; explicit token mode preferable.
- Context checks and reviewed repository tests cover lost/ambiguous catalog and changed account/network/campaign/amount, header and no POST after invalidation. Dedicated end-to-end FaucetScreen widget tests of account switching, PIN remount and catalog refresh remain pending. The session uncertainty barrier is not process-durable; do not restart to bypass it.
- Read-only observation of direct transaction and canonical receipt is not authorization or finality certification. Production destination remains unverified even if the build flag is true. No transfer or transfer fee estimate until trusted backend policy. Journal persists public metadata in local preferences, not secure proof, multi-instance locking or server reconciliation. No new send method.
- Tests of panel viewport cover missing snapshot, no inferred zero, disabled register, narrow/wide; other existing tests exercise populated and partial 201 paths at their default viewport. Real Windows/Android/Web layouts, owner account negative Testnet, and live funding/activation/claim remain unaccepted. iOS build deferred. No claims of all A–C closed.
- The owner UI retains existing manual create/edit controls; this work did not execute or authorize them. No production Faucet modification. Public provisional publishing not re-certified. No changes to dependencies, PIN/security routing or MSIX.
- Handoff describes proposed APIs, not real deployed fields. See `phase10_impl19_faucet_handoff.md`. Do not reuse historical addresses as approved destination.

## Recommendation

Apply for controlled local review and read-only acceptance after manifest and
local tests pass; keep production deposits/transfers blocked. Do not treat
impl19 as Phase 10 closure or permission for Testnet writes.
