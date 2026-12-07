# SCAVIUM Wallet — Current work: Phase 10 impl6 owner self-service

The complete ZIP supplied by the operator is the only Wallet source of truth. This incremental started from `scavium-wallet-10.impl5(1).zip`. The independent Faucet reference is `scavium-netgen-phaseX.impl26.iter6556-6558.implementado.zip` (read-only in Wallet work).

Read `.agent/step10.5.0.md`, `docs/phase10_impl6_owner_faucet_audit.md`, `docs/phase10_impl6_handoff.md`, and the Faucet API change request `docs/faucet_6559_wallet_owner_api_requests.md` before continuing. Preserve existing claim code, wallet custody/security, Phase 10 historical steps, architecture and SCAVIUM global admin independence.

Implemented in impl6: ERC-20 owner registration request; signed campaign list/create/update/disable; navigation and focused synthetic HTTP tests. Do not equate implemented code with live acceptance. Developer must run the focused Flutter tests and Testnet staging checks before declaring closure. No privileged global admin API, arbitrary contracts/funds or production operations without approval.

Next Wallet impl7 depends on backend owner registration status/usage API contract and Testnet validation. Contract deployment requires separate audited artifacts and UX design. Never invent completion percentages. Maintain partial-only ZIP delivery, per-file SHA256 manifest and a handoff.
