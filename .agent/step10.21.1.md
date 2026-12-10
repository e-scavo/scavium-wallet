# Phase 10 — impl21.1 default-on guided funding

- Base: operator applied impl21, SHA256 in the current task and handoff.
- Default-enable optional guided funding flag; preserve explicit false override.
- Keep existing Testnet-only RPC gate, human consent, refreshed policy,
  current account/chain/nonce, verified journal, single broadcast, recovery
  and independent credit controls. Do not modify those code paths.
- Verify default and disabled override through existing MockClient RPC suite
  and UI quote review button. Do not perform live writes.
- Replace the formatting-sensitive static check with a new cut-specific
  verifier recognizing multiline calls and trailing commas; preserve historic
  verifier and manifests. Keep binary/EOL hash checks intact.
- Run focused Python validation and offline Dart/Flutter if the official
  pinned SDK passes integrity. Otherwise explicitly mark as pending.
- Final acceptance requires Windows tests and visual read-only check before
  a separate decision to authorize real pilot financing.
