# SCAVIUM Wallet — Current work: Phase 10 impl8 recovery / owner-publication clarity

The full source ZIP supplied by the operator is the only Wallet source of truth: `scavium-wallet-10.impl7.zip`. The second ZIP with `(1)` suffix is byte-for-byte identical. The current separate Faucet reference remains Impl26 PhaseX DEV 6558, read-only. DO NOT merge repositories or copy Wallet code into Faucet.

Operator results: Flutter analyzer 5 `info`, no compile errors; 114 test passes, one light theme assertion mismatch. Impl8 corrects that expectation and owner screen lints, addresses dynamic form scope selection, provides a read-only public catalog check and truthful registration state copy. See `.agent/step10.6.0.md` and `docs/phase10_impl8_handoff.md`.

Architecture policy: owner-verifiable tokens may ultimately be *provisionally listed* independently of SCAVIUM curation and separately from distribution. Faucet 6558 approved automatic registration still creates disabled tokens: the desired public discovery contract is a future Faucet 6559+ concern in `docs/faucet_6559_provisional_publication_spec.md`. A wallet signature alone does not prove arbitrary contract ownership. Only SCAVIUM global backend retains moderation/curation and privileged policies.

Status: impl8 source prepared; operator Flutter tests and Testnet acceptance pending. Never assert live availability from synthetic tests. Next Wallet impl9 integrates owner-safe status and metrics only when separate Faucet endpoints exist and are verified; ERC-20 deployment requires audited bytecode/templates and transaction safety. Keep partial ZIP and SHA256 historical protocol, no full suite or Testnet writes without permission.
