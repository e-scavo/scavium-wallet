# Phase 10 impl20 — audit and reproducibility

## Verified sources

- Wallet `scavium-wallet-impl19.implementado.zip`: 666 files, CRC PASS, SHA256 `c614ea32399f34f43aa092528dab9c1f351ad5f2fb86130fbf0d71a49396a301`, matches operator log.
- Historical impl19 delivery manifest verified on the unmodified operator base: 15 exact + 7 EOL equivalent = 22/22, no content difference.
- Faucet `scavium-netgen-phaseX.impl26.iter6564.1.implementado.zip`: 7309 entries, CRC PASS, SHA256 `65091cb367b50153fd6ac158e4045c7096bf7c44cc4f165c059fc76a71f18b67`; attached 6564 API document equals archive bytes. Read production Go policy and compatibility implementations. No backend writes.
- Flutter Offline v1.0 original manifests and SDK fragments/cache passed; combined SDK pinned hash verified. Official init exit 0, Flutter 3.41.5 and Dart 3.11.3 verified. `unshare -Urn` failed with Invalid argument; the already authorized unisolated/no-Pub alternative was used. No isolation certification. Temporary package graph derived from the verified local 135-entry package_config (not included in product). First tester attempt failed because graph lacked configVersion; fixed temporary graph, no dependency update. Tool emitted unrelated spreadsheet warmup warnings during subprocess startup; analyzers and focused tests completed. No external real API or RPC was accessed, no Pub, no platform build, no heavy full test suite.

## Actual iterations and results

1. Verify base and 6564 contract; official baseline Dart focal analysis exit 0. Establish policy, pair, recovery and quote scope.
2. Implement strict typed policy/compatibility, client APIs, policy fields in deposit POST and review gates. Implement separate read-only chain-checked fee quotes and policy-bound recovery. Format; first analyzer reported six curly-brace infos, corrected.
3. Focused suite 114/114 exit 0; first integral Dart reported three test-style infos, corrected. Add integration tests for real service path (mock RPC), signed policy display and both quotes, disabled campaign widget and change-of-campaign invalidation. Suite 119/119 exit 0, integral Dart exit 0.
4. Distinguish exact 409 no-credit/duplicate semantics; durable rejectedNoCredit and safe mapped messages. Add regression coverage; final focused Flutter 123/123 exit 0; final Dart focal and integral exit 0; official Flutter integral analyze exit 0, no issues. Default-on registration mock passes within 123; explicit false override mock 1/1 exit 0.
5. Python text-only EOL verifier regression 8/8 exit 0. Historical base 22/22 normalized. Final delivery contains only deliberately changed/new files, text LF; source comparison showed no unexpected mutations of existing files, including pubspec and lock. Original manifests preserved. External exact SHA256 and reconstruction checked separately in evidence.

## Security and limits

- Public eligibility is advisory and time-sensitive; revalidate before human review, after approval, immediately before POST. No executable claim for disabled/unknown/incompatible public pair. Private campaigns are not exposed by 6564 and are fail-closed here; explicit native without campaign remains.
- Deposit policy is authenticated through owner-scoped GET and bound to catalog contract and chain; no fixed distributor. UTC expiration uses exact original string for POST; UI shows expiry and requires fresh policy before actions. A changed instruction cannot be used silently. Rejection due to 409 stale or unconfirmed releases only that known no-credit state after durable persistence; all uncertain, duplicate or credited results remain non-replayable. The journal is local, not a distributed lock.
- Existing sender's return-after-broadcast architecture is not sufficient for campaign-linked pre-broadcast journal/hash. This cut intentionally does not implement signing/broadcast of new funding transfers; read-only quote estimates gas/balances and shortfall. No fake broadcast, no real operation authorized or executed. New quote service's RPC path is statically analyzed; widget quote tests use a mock RPC, not actual chain estimation. Future transfer coordinator requires dedicated tests and an explicit authorization step.
- New normal-build registration feature is default true as requested, but still requires policy, canonical evidence, journal and user confirmation; backend decides credit. No real registration, activation or claim was made.
- API contract tested with mocks and Go source inspected, not a signed live Wallet GET. Operator-reported deployment does not substitute for real Wallet acceptance. Windows/Android/Web manual acceptance remains; iOS build deferred. The existing claim uncertainty guard remains session-scoped. No claim that Phase 10 is complete.
