# SCAVIUM Wallet Phase 10 impl23 — implementation audit

## Source authority
- Wallet applied impl22 ZIP SHA256 `61f6b59df5dbe9403014d55e3ca6a3012b96d33e5baa4bdf4f0e9e57b40044d2`. ZIP CRC valid. Baseline verifier 49/49 structural, 19/19 delta, 93/93 retained.
- Faucet 6568.1 ZIP SHA256 `f520812bec3cd9b33ca32578958076c43097a2754eae18707ceac1e8682d5acb`. CRC valid. `SCAVIUM_Faucet_Impl26_WALLET_CLAIM_RECOVERY_Corte6568.md` matches operator attachment byte for byte, SHA256 `683bc01a74896ab51c8e6f1f6e7ba521a04ef747a51fd6cf669c7c72fdf817d5`. Reviewed handler, service and status model.

## Findings and correction
impl22 persisted the reviewed key and digest before sending, but explicit same-key recovery repeated POST, depended on current eligibility/admission, and removed the pending marker on nonterminal success. It did not persist 503 committed claim ID or provide exact-key GET. impl23 introduces a dedicated read-only client and controller method, preserves previous scope under a verified v1-to-v2 migration, retains processing states, reconciles exact ID/amount/identity/hash, and keeps terminal acknowledgements/history. Key reuse and new submissions with pending intent are blocked before challenge and again before write. Recovery uses no proof, admission, campaign compatibility or funding logic; the config GET checks original chain only. The UI exposes recovery early, and no longer prints the key. Errors preserve sanitized request correlations. Finance is not certified by a claim GET.

## Decisions and security limits
- Version 2 uses the same secure storage key, keeps version 1 read compatibility, prevents older readers silently ignoring new state. No downgrade. Old raw fingerprint is not saved; invitation is kept only in the secure storage scope because exact GET requires the original header. Never log/store raw proof, CAPTCHA, challenge or signature.
- Preserve paused/failed as unresolved rather than assuming safe replacement. Only confirmed/rejected archive the active pending slot. New claims still require independent authorization; the historical pilot must not be repeated.
- Current account/chain/base URL and lock/context are checked; GET recovery uses HTTPS or loopback test transport and disallows redirect following. Responses compare strict identity, exact decimal amount, known claim ID and hash. Neither 404 nor timeout authorizes a POST. Secure-storage serialization is in-process; no multi-process guarantee. V1 digest restoration cannot guess unavailable original data.
- Historical structural assertions for impl22 POST recovery are superseded, not edited. The prior 21.3.1 funding contract remains valid. No dependency, financial journal, funding, contract deployment or owner campaign implementation changes outside shared client additions.

## Internal cycles
1. Verify complete applied base and backend. Implement read-only recovery, v2 journal, commit-known error handling, migration dialog and result status.
2. Run targeted admission and recovery tests. Fix offline harness prerequisites (isolated test loopback and generated local package graph) and widget test visibility; move recovery/result panel to top of screen. Add archival key rejection, exact context guards, strict response and no redirect/secret-leak checks.
3. Run focused module regression, funding OFF override, Dart/Flutter strict analyzers and delivery/reconstruction checks. Actual evidence is included separately; no integration calls to live Faucet, RPC, Mainnet or real transfers/claims.

## Final executed validation
- Pinned Flutter 3.41.5 / Dart 3.11.3, original SDK/cache SHA256 verified; official offline initializer and analyzers, isolated network namespace. Widget tests use loopback only; package graph generated locally without Pub.
- Focused admission + recovery cycle: 30/30 PASS. Final all Faucet tests: 191/191 PASS (exit 0). Funding transfer override OFF: 48/48 PASS (exit 0). Python manifest regressions: 8/8 PASS.
- Dart and Flutter strict whole-project analyzers: 0 issues, exit 0 each. Eight changed/new Dart files formatted, zero formatting changes. Initial analyzer run found one unused import and six brace lints; corrected and repeated final tests and analyzers. Intermediate widget failures were corrected and are retained in the evidence archive.
- Prior funding structural checks 38/38; impl23 structural checks 13/13. Delivery: 17 files, 8 modified / 9 added / 0 deleted; 711 untouched baseline files. Delivery manifest excludes only its own bytes. Retained inventory lists original untouched files using verifier action `modified` as a schema placeholder, not a declaration of modification. Strict verification and reconstructed tree comparison performed before packaging acceptance.
