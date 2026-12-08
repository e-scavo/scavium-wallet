# Phase 10 Step 10.6.0 — Wallet impl8, release test reconciliation and publication states

Inputs: user ZIP `scavium-wallet-10.impl7.zip`, `contracts_analyze_output.txt`, `contracts_test_output.txt`; read-only Faucet Impl26/6558.

Work: recover 1 light-theme test mismatch and 5 static analyzer info notices; preserve light visual styling; fix selected campaign scope field reinitialization. Align owner registration UI with backend `pending/approved` and independently query active public token catalog by ID+contract. Add mocked contract tests. No owner API privilege escalation, no automatic registration/publishing or on-chain activity.

Manual validation required before operational acceptance:
`flutter analyze`
`flutter test test/app_theme_tokens_test.dart`
`flutter test test/features/faucet/faucet_owner_integration_test.dart`
`flutter test test/features/faucet/ test/app_route_category_test.dart`

See `docs/phase10_impl8_handoff.md`, `docs/faucet_6559_provisional_publication_spec.md`; maintain partial-only ZIP, SHA256 manifest and next-cut continuity. Do not rerun heavy suites in the assistant environment.
