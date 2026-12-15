# Phase 10 impl26 — Faucet 6572 r2

Base: operator-applied full ZIP `scavium-wallet-impl25.1.implementado.zip` (SHA256 `1bc12992e7dc73137f5845944db5795381dab0891418851accdc3ac2f76d5192`). Frozen normative documents and fixtures: `docs/faucet6572_contract/`. Contract SHA256 `9e292cfa66df0207ecba84963f674a98275126c023fac66905d2a7119b7df973`. No new package dependencies.

## Implementation

- Managed owner lifecycle discovery, authenticated identity independent of active claim catalog, exact decimal strings and opaque versions, LP1 canonical bytes and digests, specific EIP-191 proof and manual consent, encrypted durable journal with fencing and receipt reconciliation.
- Draft campaign creation/update, separate token and campaign verified activation, owner disable, administrative restrictions, explicit recovery. Historical routes and journals retained.
- ERC-20 and SCV funding using existing transfer and recovery services; partial funding, durable origin/current policy, last pre-broadcast origin snapshot, persist tx hash before broadcast, canonical evidence and deposit-specific intent. No automatic transfer or mutation retry. Custody/no self-service withdrawal warning.
- Portfolio exact decimal presentation, same-account last known balance marked stale during read failures, tracked contract import feedback and authenticated publication check. Existing RPC read failover retained.

## Verification boundaries

Offline Flutter 3.41.5 / Dart 3.11.3. Normative fixture verification and final 40 targeted Dart tests pass. Historical/funding regression run started before final journal evidence refinement; see accompanying verification log for final observed results. No Windows native build/run, browser run, real RPC/Faucet or actual economic mutation performed. No claim that on-chain supply has been verified. End-to-end managed funding and payout still require jointly authorized acceptance. Do not equate deployed Faucet 6572 with complete combined DEV acceptance (6572.1 historical infrastructure corrective pending).

## Local acceptance

Apply only the incremental onto accepted impl25.1, preserving all user data and historical journals. From project root:

```powershell
python tool/verify_phase10_impl26_contract.py --check-delivery
python docs/faucet6572_contract/verify_contract_6572_fixtures.py
flutter analyze
flutter test test/features/faucet test/assets_exact_balance_6572_test.dart
```

The new delivery manifest checks this delta. Do not expect the historical impl25.1 manifest to validate intentionally modified implementation files after applying impl26. Do not regenerate old manifests. Keep the frozen r2 documents byte-exact. No Flutter upgrade required.

## First operational checkpoint (authenticated reads only)

After local acceptance, use the existing SCPROV1 owner in SCAVIUM TESTNET. Read My tokens and My campaigns, check effective `preparation`, managed mode, distribution disabled, draft eligibility, no campaign yet, and preserve the returned identity/versions. GET owner queries use fresh generic proof, and may consume a challenge; no business mutation. Verify publication and claim catalogs remain separate. No campaign creation, deposit, activation, claim, or repeat registration/reverify until separately authorized. Coordinate with Faucet after combined DEV acceptance and verify actual responses against the frozen contract. No hardcoded owner, token, distributor, funding amount or policy.

Remainder: separately authorized draft -> ERC-20 and gas deposits -> canonical reconciliation/solvency -> token enable -> campaign enable -> first claim -> independent accounting checks. Retiros/devoluciones remain outside this cut. Preserve SCTEST1 and native SCV.
