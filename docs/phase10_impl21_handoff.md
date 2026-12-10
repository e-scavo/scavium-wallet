# SCAVIUM Wallet Phase 10 impl21 — guided funding candidate

## Base and acceptance

Wallet `scavium-wallet-impl20.implementado.zip`, SHA256 `62a6a95e4015f23758d284eb24f572d80677c48174dfaa6408b75856626347f5`,
677 files, CRC OK, original normalized delivery 26/26. Independent Faucet
6564.1 SHA256 `65091cb367b50153fd6ac158e4045c7096bf7c44cc4f165c059fc76a71f18b67`, original API document matches attached source.
Operator accepted Windows impl20 (123/123 focal, clean analyze, 8/8 Python).
Read-only real policy, balances and both quotes observed; public compatibility
showed `campaign_disabled` and a disabled review button. Final server-log
correlation for public compatibility still pending; no financial mutations
authorized. Historical quote values/destinations are not instructions.

## Candidate functionality

1. Separate immutable funding intent uses exact BigInt amounts, reviewed gas
   limit and fee, current owner, chain, token, campaign, contract, policy
   revision/expiry and asset-specific destination.
2. New coordinator obtains authenticated policy plus current catalog and exact
   shortfall before signing and again before broadcast. Changes reject.
3. RPC signs locally, computes keccak hash, records nonce and exact reviewed
   intent, awaits secure-storage write and readback, rechecks chain/account,
   pending/latest nonce and freshness, then makes at most one raw RPC write.
   Existing wallet writes share an in-process exclusion gate. No auto retry,
   failover write, rebroadcast or automatic deposit POST.
4. New journal in the existing secure-storage service contains public metadata
   only, no private keys, signed raw transaction or proof. Recovery lists
   saved hashes for the owner/chain; load an original hash in the existing
   canonical receipt inspector. Guided hashes cannot be reassigned. Exact
   observed recipient, amount, contract, owner, asset and nonce must match
   before the existing credit path. A matching committed 201 resolves the
   transfer; a global duplicate 409 does not prove attribution.
5. Existing recovery journal remains intact. Only the live matching 201
   path can promote the secure transfer record to credited. Loading the
   editable historical observation journal never releases that barrier.
   A local acknowledgement failure, a crash between journal writes or a
   signed-but-not-broadcast record may require manual operator reconciliation.
   Pending/unknown remain blocked across normal app restarts; no automatic
   deletion, release or repeat.
6. Literal `\\n` rendering fixed in policy, quote, ledger, and claim review.
   Guided review and recovery controls are added while keeping existing
   read-only preparation and recovery actions.

## Validation boundary

Candidate only. SDK fragments were incomplete/hash mismatched; original
offline toolchain was not initialized and **no Dart analyze, Flutter analyze
or Flutter tests were executed on impl21**. Mock unit/integration/widget
tests were added and must be run locally. The prior impl20 test count is
historical, not an impl21 pass. Python and static/ZIP checks are reported
separately.

The existing funding and deposit registration flags remain default true.
The new `FAUCET_FUNDING_TRANSFER_ENABLED` optional switch defaults **false**
until validation and independent authorization. Use `flutter test
--dart-define=FAUCET_FUNDING_TRANSFER_ENABLED=true
test/features/faucet/faucet_funding_transfer_test.dart` ONLY with the included
mock RPC; do not start a live application with it. Code refuses non-Testnet
chain 1987374788 in the new broadcast method.

Storage readback is not a filesystem fsync, multi-device transaction lock,
or proof against wallet deletion/OS failure. No guarantee of atomic server
policy rotation versus a separately broadcast chain transaction. Recovery
uses current backend policy; a rotated recipient requires operator review.
No automatic activation or claims. Do not send funds or register deposits.
No modifications to Faucet. Phase 10 remains open.
