# SCAVIUM Wallet — Phase 10 impl19 handoff

Source: `scavium-wallet-impl18.implementado(1).zip`, SHA256
`64c333bd0668cf9adaf8763f963a15b408c41c83e214bbb5237fcf40c7d1aede`.
Independent Faucet `scavium-netgen-phaseX.impl26.iter6563.1.implementado.zip`,
SHA256 `477d941e011040cd9980e279b5c70258f4b7cf6b608f1804f0d4f7aefe84fcf7`.
Operator reported TESTNET binary 6563. No new live acceptance.

## Implemented

- Explicit native/legacy/ERC20 selection. Missing or lost catalog entries block submission; ERC20 requires wallet proof and a syntactically valid campaign ID. Public config verifies chain. Human confirmation includes asset, contract, amount, destination, campaign and chain. Recheck context before challenge and after signing; compare fresh catalog before and after review. One idempotency key and no automatic retry on the reviewed path. Known response identity/amount checked; uncertain POST blocks new claims in the session. Existing historical repository path remains compatible.
- Campaign list selects a single detail; bounded width and forms on demand. Finance summary separates cumulative credits, targets, available credit, gas and claims; advanced ledger, exact amounts and global balances remain accessible. Manual owner balance reading, no implicit signed funding GET on opening.
- Existing direct ERC20/native transfer inspection: chain, transaction, sender, calldata/value, receipt success and identity, canonical block membership, exact token Transfer and observed depth. Persistent local journal scoped by owner, network, campaign, token, contract, asset and hash; conflicting reallocation and uncertain replay blocked. A committed 201 with unavailable snapshot is not a failed credit. Observed receiver is not trusted. All production observations leave `verifiedDestination=false`; registration flag stays off and cannot override this gate. No transfer sender or estimate exposed because policy absent.

## Boundaries and next step

No broadcast, credit, activation, real claim, deployment or backend changes performed. Pilot SCTEST1 remains as last operator evidence: campaign sctest1-pilot-1 disabled, two-token budget, no attributed credit. Do not use prior addresses or gas amounts as authority. Faucet must expose trusted owner-scoped recipient/confirmation policy and public-safe campaign compatibility. See `phase10_impl19_faucet_handoff.md`. Continue Phase 10 only. Local claim uncertainty is session-scoped, not durable across process restart; journal uses local preferences, not multi-instance distributed consistency. Do not restart to bypass an uncertain claim. Live canonical verification and cross-platform UI require acceptance; all tests here are offline mocks. Existing manual campaign actions remain in the UI; do not use them in this acceptance.

## Local operator

Apply changed/new files only, preserve LF. Run new verifier, `flutter analyze`, `flutter test test/features/faucet`. Normal `flutter run -d windows`; no opt-in define in live Wallet. The separate opt-in test is mocks only. Review panel layout, exact targets and manual read-only refresh. Do not claim or transfer. See audit and evidence ZIP for actual checks.
