# SCAVIUM Wallet Phase 10 — impl10 contract watchlist and owner workflow

Source of truth: full operator ZIP `scavium-wallet-10.impl9.zip`, delivered 2026-12-08. Operator reports `flutter analyze` and Flutter tests passed on that ZIP; counts/logs for this particular run were not attached. Do not infer live Testnet acceptance. Faucet reference is independently DEV Impl26 PhaseX 6558, untouched.

## Delivered source scope

- Strict on-chain read now records SHA-256 of observed runtime contract bytecode (does not reveal proxy implementation changes).
- Account + Chain ID scoped local ERC-20 contract watchlist, separate from the existing global token asset registry.
- `My Faucet resources → My contracts`: inspect, track, revisit, refresh with explicit acknowledgement when code/metadata differs, import after fresh matching re-inspection, remove local tracking only.
- Watchlist → register handoff to existing signed owner registration, always a NEW independent inspection before signing.
- Watchlist → current active Faucet claim catalog comparison → prepare an owner campaign draft; does not create campaign automatically or imply curation.
- Existing registration panel → save verified contract to watchlist without signing.
- Focused unit tests, static checks and SHA256 delivery documentation.

## Boundaries

Tracking **does not prove ownership**; Faucet remains the authority for signing, on-chain authorization, policies, publication, and moderation. No new Faucet routes, no admin permissions, no RPC writes, no token deployments or production operations. Local contract records are public chain metadata in SharedPreferences; no wallet secret or challenge is persisted. Portfolio token list remains legacy globally scoped, distinct from this account-specific watchlist.

## Acceptance

Run focused commands in `.agent/commands.md`; assistant runtime has no Flutter/Dart SDK. Source checks are not a Flutter build. Manual read-only Testnet acceptance can use a known existing ERC-20 to inspect/save/reinspect/import; external submission must be explicitly authorized. To enable deploy-from-Wallet next, a reproducible reviewed Solidity template and compiled artifact plus safe nonce/gas/receipt workflows are needed; do not generate or deploy unreviewed bytecode.
