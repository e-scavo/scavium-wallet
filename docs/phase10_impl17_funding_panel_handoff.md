# SCAVIUM Wallet Phase 10 impl17 — Campaign financing / Faucet 6562.1

**Wallet input:** full `scavium-wallet-impl16.3.implementado.zip` (637 ZIP entries).  
**Faucet reference:** full `scavium-netgen-phaseX.impl26.iter6562.1.implementado.zip`. This ZIP is used only as a **read-only API contract**; no Go files are included or changed in the Wallet delivery.  
**Primary contract:** `docs/scavium-faucet/SCAVIUM_Faucet_Impl26_FUNDING_WALLET_API_Corte6562.md` inside Faucet 6562.1.

## Background and baseline

The already-deployed SCTEST1 contract and approved published token `sctest1` are **not recreated**. The real campaign is **`sctest1-pilot-1`**, with `budget_wei=2000000000000000000` (2 SCTEST1 at 18 decimals), `enabled=false`, owner `0x22d35d752a4204cc58e3fa93e944a8cced35c310`. Wallet impl16.3 already creates, lists and edits campaigns, with HTTP 201/200 acceptance in Testnet.

**Backend availability:** Faucet 6562.1 is validated in DEV; TESTNET still runs **6561**. The funding API must not be regarded as available there until migrations 112/113 and the supervised deployment have passed acceptance.

## Implemented in Wallet impl17

1. **Owner-scoped signed read:** `GET /api/v1/wallet/campaigns/{id}/funding` with fresh one-use Wallet challenge. Only the path, verb and sanitized HTTP error code/request ID are displayed; proof-bearing query URLs and signatures are never logged or saved.
2. **Exact funding domain model:** all monetary fields are mandatory base-10 decimal **strings**, parsed to Dart `BigInt`. Required identity, status, consistency and count checks fail closed. No money calculation uses `double`.
3. **Financial panel in My campaigns:** separate display of logical budget, verified credits, tokens/gas pending and spent, token/gas available, current gas price, estimated next-claim gas ceiling, affordable/confirmed/pending claims, solvency status, shared distributor balances (clearly **not owner funds**) and latest deposit timestamp. Token decimals come from the public Faucet catalog when available; otherwise the display clearly labels **base units**, rather than assuming a denomination. Native SCV uses configured network-native decimals.
4. **No stale balance acceptance:** refresh requires explicit user interaction and fresh proof. A failed refresh clears the prior snapshot. Changing the campaign identity/updated timestamp discards previous credit. Backend status and flags, not client estimates, determine readiness.
5. **Deposit evidence preparation:** owner can select `erc20`/`scv`, enter a `0x`-prefixed 32-byte tx hash and validate its syntax locally. No funds are transferred or credited from this step.
6. **Future deposit API wired but locked:** `POST /api/v1/wallet/campaigns/{id}/funding/deposits` accepts only `owner_address`, fresh challenge, signature, asset and canonical tx hash. The backend determines the credited amount. A 201 response may have `credited_chain_snapshot_pending` (already committed); 409 duplicate/unconfirmed and 503/timeout must never trigger automatic replay.
7. **Two distinct default-off build gates:**
   - `FAUCET_FUNDING_API_6562_ENABLED=false` keeps all new funding GET calls off until **confirmed** Faucet TESTNET 6562 deployment.
   - `FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED=false` independently blocks real funding credit POST from the UI until **separate operator authorization**, even if signed funding GET is enabled.
   - The UI provides **no transfer button**, does not hardcode the distributor, never calls `/api/v1/admin/wallet`, does not use global admin tokens, and cannot activate any campaign as part of this flow.

## Existing backend contract (not reimplemented)

`GET .../{id}/funding` returns one owner-scoped financial snapshot with `budget_wei`, `per_claim_wei`, `token_credited_wei`, `token_pending_wei`, `token_spent_wei`, `token_available_wei`, corresponding `gas_*_wei` values, `current_gas_price_wei`, `next_claim_gas_ceiling_wei`, `affordable_claims`, `claims_confirmed`, `claims_pending`, `latest_deposit_at`, `solvent`, `status`, and global distributor balances. Those global balances **must never** be interpreted as campaign credits.

`POST .../{id}/funding/deposits` **does not transfer assets**. The backend verifies a previously confirmed canonical direct owner transfer and credits it once. It rejects duplicate/unconfirmed evidence with 409 and non-owner/mismatched evidence under signed proof validation. No client-supplied amount, receiver or gas quote is trusted.

No escrow, refund/withdrawal, automatic top-up, third-party sponsoring or continuous historical reorg recheck is provided by backend 6562.

## Explicit non-acceptance / pending

- Backend TESTNET is still 6561; new APIs cannot yet be used live.
- No real transfer or deposit registration, campaign activation, or ERC-20 claim was performed.
- The funding panel and client are **implemented, statically validated, and covered by mock test sources**, but local `flutter analyze` and Flutter tests still require a usable local SDK or execution on the Windows environment.
- Manual financial panel acceptance in TESTNET must happen **after** Faucet's supervised deployment and migrations 112/113; the existing campaign must remain disabled and have zero credited funding initially.
- A trusted operator-supplied distributor address and chain identity must be independently verified before preparing any transfer. The signed funding snapshot does **not** supply an authorized deposit destination. Do not hardcode the previously observed distributor address in Flutter.
- Permission-negative backend tests and on-chain campaign settlement are separate milestones. Do not infer this acceptance from UI alone.

## Local validation commands (Windows)

```powershell
flutter analyze

flutter test test/features/faucet/faucet_campaign_funding_test.dart test/features/faucet/campaign_funding_panel_test.dart

flutter test test/features/faucet/faucet_owner_integration_test.dart test/features/faucet/faucet_campaign_exact_budget_test.dart

python tool/verify_phase10_impl17_contract.py
python tool/verify_phase10_impl16_3_contract.py
```

The runtime flag is **not** required for mock tests.

**Updated by impl17.1:** the signed, read-only funding query is enabled by
default in a normal build, once the operator has deployed Faucet 6562.1
and verified migrations 112/113:

```powershell
flutter run -d windows
```

When intentionally targeting an older Faucet backend (6561), disable just the
read-only funding action:

```powershell
flutter run -d windows --dart-define=FAUCET_FUNDING_API_6562_ENABLED=false
```

Expanding the funding panel makes no network call until **Refresh funding**
is pressed. A 404 must never be treated as proof the campaign was deleted
or that its credit balance is zero. Deposit registration remains locked
without an independent, explicitly authorized flag:
`FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED` (default false). No transfers,
activations or claims are introduced by impl17.1.
