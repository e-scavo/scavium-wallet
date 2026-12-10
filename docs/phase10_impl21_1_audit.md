# impl21.1 audit

## Evidence and limitations

- Source is the exact operator-applied impl21 archive, SHA256
  `0adde44c510965e9a2de0eecf638ba39b22634915096e8d7f3329bcac2c822b0`,
  686 files, CRC clean.
- Operator supplied clean Flutter Analyze, 140 focused tests, 17 sender
  explicit-true tests, and 8 Python tests for the previous cut only.
- The historical verifier was reproduced on the intact operator base:
  13/14 static, 8 exact + 3 EOL + 6 mismatches. The six Dart differences
  were previously audited as editor formatting. This is not byte identity
  to the historic original. The operator base is not modified.
- Current production Dart diff is one boolean default, its documentation
  comment and a disabled-state UI message. No change to signing, sender,
  RPC, journals, nonce, policy, recovery or claim behavior.
- New static verifier: 15/15; focused Python static-format regressions:
  5/5; existing Python EOL tests: 8/8.
- Strict and portable manifest tests and reconstruction are recorded in
  the separate evidence archive. Historical manifest and verifier remain
  unchanged. The new manifest is generated from the operator base.
- Main container access failed with ClientError. Used the Python runtime
  for exact archive reading, edits and local Python checks. Original SDK
  fragments are incomplete: 319733760 and 310378496 bytes versus
  367001600 and 358230635 bytes expected; both SHA256 checks failed.
  Pub cache SHA256 passed (86209776 bytes). No Dart/Flutter executable
  available; no partial extraction, alternate SDK or dependency update.
  Dart format, Analyze and the changed Flutter tests are not executed here.
  The Dart edits were kept minimal and manually reviewed against the
  operator's formatted base. Actual formatter/Flutter acceptance remains
  pending. Initial Python child startup emitted an unrelated spreadsheet
  warmup warning; isolated Python -S reruns passed without this warning.
- Existing Testnet-only restriction and explicit operator consent retained.
  Default-on means availability, not permission for a real write.
- No live transfers, deposit registrations, activation, claims, network
  writes, Mainnet operations or Faucet changes.
