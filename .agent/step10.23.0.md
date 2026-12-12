# Phase 10 impl23 — read-only recovery of existing Faucet claims

## Scope
Continue only from the applied impl22 ZIP. Use Faucet 6568.1 and the exact recovery contract 6568. Preserve all historical journals and payment/funding evidence. No financial operation is part of development or recovery acceptance.

## Implementation acceptance
1. Explicit read-only GET by known durable claim ID, otherwise by original key and immutable economic scope (invitation header if originally used); no replay POST or new key.
2. Maintain strict response identity and exact decimal strings; verify existing claim ID and hash where known. Invalid/missing/conflicting responses leave original journal protected.
3. Persist commit-known 503 details, correlation separately from claim ID, and nonterminal results. Accept old v1 digest-only records with verified reconstruction, including an old nonterminal last acknowledgement. Do not lose old journal records.
4. Recovery action independent of current campaign eligibility, catalog and admission/CAPTCHA; original recipient, endpoint, chain and unlocked context required. No auto requests of claim recovery on mount.
5. Distinguish reported claim processing/transfer from financial reconciliation. No financial repair, reserve or settlement in Wallet.
6. Run pinned offline SDK static analysis and focused Faucet tests; preserve previous funding contracts and delivery checks. Package only new/modified files plus manifests. Record actual test evidence and residual limits.

## Operational acceptance
Follow the exact-hash/claim-ID handoff in `docs/phase10_impl23_handoff.md`. Only GET recovery is authorized by this development scope. Confirm the original historical claim and persistent state after restart. Separate Faucet operator acceptance is mandatory for accounting reconciliation. Do not start a second claim.
