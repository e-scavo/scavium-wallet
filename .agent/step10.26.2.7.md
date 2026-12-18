# Phase 10 impl26.2.7 — restore local PIN, transaction preflight, owner registration diagnostics

Base is the complete operator ZIP 26.2.6. Maintain Faucet 6574 and frozen owner contract 6572 r2.
- Existing encrypted backup versions 1/2 remain readable. Require new matching numeric local PIN before restoring. Validate root/active/account derivations and identities before writing; no existing wallet overwrite.
- Recovery is offered on lock only for an existing wallet without PIN and without configured lock marker. Require original authenticated backup and exact matching local root and account identities; only establish local PIN, keep locked until normal authentication; no PIN replacement, no storage reset.
- Native preflight requires exact amount plus intrinsic minimum fee before estimating, then exact actual estimated fee; sanitize RPC errors on native and token send. No automatic transfers or fee fallback.
- Separate remote registration list and local reverify journal. Keep strict parsing and owner scope. Display controlled diagnostic categories/HTTP status; block reverify when journal unverified.
- Keep same Web deployment paths, hostname, preflight, hashes, backups and rollback. See docs/phase10_impl26_2_7_rc3_recovery.md. No live economic operations or Faucet changes.
