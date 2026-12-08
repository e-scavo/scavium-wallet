# Phase 10 / impl12 — ERC-20 deployment and Wallet owner flow

Source of truth: full impl11.1 archive. Code authored only under Wallet.

Scope: reproducible pinned fixed-supply Solidity template, compile artifact
contract, constructor encoding, chain/gas/nonce/payload-bound preview, explicit
user-confirmed contract CREATE, durable-before-write journal, read-only receipt
and contract verification, and navigation to existing Faucet owner form.

Security gates: no live on-chain writes during implementation; never persist
secrets/bytecode/credentials in journal; no automatic retry after uncertain
broadcast; fail closed on corrupt journal or account/chain changes; Faucet
continues independent ownership verification and global administration.

Verification: Python mocked compiler tests and static checker completed; Flutter
SDK and solc unavailable here. On Windows run targeted commands documented in
`docs/phase10_impl12_contract_deployment.md`; do not run heavy full suite
unless agreed. Do not claim Testnet acceptance without real evidence.

Future: pinned release artifact, independent bytecode review; secure storage
Windows acceptance; provisional public listing coordination with Faucet 6559+;
Flutter/Windows/Linux/Android/Web compatibility; packaging/dependency upgrades
at a later stabilization milestone.
