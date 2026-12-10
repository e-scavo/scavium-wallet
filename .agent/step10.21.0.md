# Phase 10 impl21 — reviewed funding transfer candidate

Base: operator impl20 exact ZIP (677 entries).
Faucet 6564.1 reference; TESTNET 6564 accepted by operator.

- Reuse web3dart local sign/hash and existing single-active RPC write method.
- Authenticate fresh owner policy and exact campaign shortfall twice, validate
  account/chain/catalog/asset, compare reviewed recipient, amount and fee.
- Journal public signed hash, scope, nonce, policy and exact transfer before
  network submission. No raw signed bytes or secrets stored.
- Do not re-sign/rebroadcast on an uncertain result; read-only canonical
  observation and explicit deposit registration remain separate.
- Block another guided transfer while any prior guided record for that
  owner/chain is unresolved or an external deposit for the campaign is pending.
- Bind recovery to original hash, amount, recipient, token/contract, nonce,
  chain and campaign. Only matching 201 credit acknowledgment resolves it.
- Fix literal backslash-n in financial and claim review text.
- Retain portable EOL delivery rules and existing default-true funding flags.
- Candidate broadcast gate default false, TESTNET chain only. New Dart/Flutter
  tests must pass before real enablement. No network mutations authorized.
- SDK fragments currently fail hash verification: no partial extraction,
  no substitute downloads or toolchain upgrades. See audit for evidence.
