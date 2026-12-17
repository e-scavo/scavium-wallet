# Phase 10 impl26.2.5 — precise amounts and safe Web release
Base: accepted 26.2.4 incremental over the operator 26.2 source and sequential deltas. Only Wallet. No Faucet/6574, isolated CAPTCHA, economic contract, storage schema or key handling change.
- Show full asset precision (SCV 18, ERC-20 metadata), muted trailing fractional zeroes, no hidden significant digits; use raw BigInt for transfer validation.
- Native and ERC-20 review: estimate, cancel, account/lock context, exact fee and amount, separate native fee for ERC-20.
- Build JS-only, prepare a content-versioned release, serve static resources no-store; retire legacy Flutter worker without clearing browser storage or forcing reload.
- Run the focused commands in .agent/commands.md. See docs/phase10_impl26_2_5_stabilization.md before applying; acceptance on Windows/Web still required.
