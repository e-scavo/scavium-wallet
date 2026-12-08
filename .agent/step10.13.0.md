# Phase 10 — impl13 — deterministic signed CREATE journal and artifact verification

Base: complete operator-provided impl12.1 ZIP. No code change in Faucet.

## Closed coding scope

- Persist Keccak256 hash of locally signed raw CREATE transaction *before* one RPC broadcast; fail closed on journal write failure.
- Read-only reconcile by hash, verify sender/nonce/to/value/input and receipt before marking deploy confirmed.
- Keep historical journal records readable; new journal v2 writes, no automatic recovery or replay.
- Add independent offline `solc 0.8.30` recompilation equality check for imported artifact and negative test.
- Add focused tests and audit/continuity. No production scripts, funds movement or dependency upgrade.

## Manual validation

See `docs/phase10_impl13_deployment_recovery.md` for scoped commands and acceptance boundary.
