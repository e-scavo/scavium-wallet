# SCAVIUM Wallet Phase 10 impl24 — Faucet 6569.2 owner catalog

## Source identity and scope

- Base operator-applied Wallet impl23 full ZIP SHA256: `fb078780218f3c222e9831594fb253a8223a557fd0ed1643db53ae23e4ea49b4`.
- Backend Faucet 6569.2 full ZIP SHA256: `f186294a2804a270bfa96ed70699e2bd84e7f9fd915171177ef1e5d74376b82d`.
- Backend owner/catalog API: `docs/scavium-faucet/SCAVIUM_Faucet_Impl26_WALLET_OWNER_CATALOG_Corte6569.md` in backend ZIP.
- Backend TESTNET deployment and `SCAVIUM_FAUCET_TOKEN_AUTO_APPROVE=true`: operator-reported, 12 Dec 2026.
- Phase 10 Windows Desktop functional completion is the priority. Other platforms and overall UI/UX refactor are deliberately deferred. This implementation changes no contracts, RPC sender, deposits, claims, campaign funding or archival claim journals.

## New UI

- Public Faucet: **Discover published tokens and campaigns**. Explicit read-only paged browsing; provisional and curated statuses distinguished from `distribution_enabled`. A public campaign can be selected only if it is indicatively eligible and its token is in the existing active distributor catalog; the old live compatibility, signed admission and review still gate the actual claim. No automatic claim is sent. Previous manual campaign-ID workflow remains available.
- My Faucet resources: **My tokens** fourth tab displays owner-scoped token publication and registration history. Metadata edit permits only description, HTTPS site and publication; it cannot change contract, token economics, curation, owner or distribution authorization.
- My campaigns: campaign expansion now includes owner-scoped invitation list/create/disable; allowlist list/add/remove; campaign claim history. Create/add are only available for the matching audience scope; disable/remove may be used after scope changes.
- A persistent **Owner mutation recovery** panel is shown across owner tabs. It never silently replays requests. It displays the safe route and action without invitation codes/signatures.

## Durable mutation safety

- New requests use cryptographically random `wallet-<32 hex>` request keys. Invitation codes use 16 random bytes (32 lowercase hex).
- A validated, scope-bound and checksummed exact payload and key is written using `SecureStorageService.writeAndVerify` **before the first proof**. No challenge or signature is persisted.
- A new owner mutation is blocked if a different unresolved mutation exists for that account / chain / backend URL. Retry requires an explicit confirmation, uses the original key + exact saved payload, and obtains a *fresh* signed one-use challenge.
- The journal is cleared only for HTTP 200 `{"status":"ok","replayed":false|true}` and a successful verified secure-storage deletion. An error, 409, 503, timeout, malformed response or a scope/account change keeps the pending intent protected.
- There is no automatic retry and no authorization to run an owner mutation against TESTNET during development.
- The journal locks one outstanding mutation **per account/network/backend within the process**; it is not a distributed cross-process lock. A permanently rejected ambiguous mutation may require a separate supervised reconciliation mechanism before unblocking; do not clear secure storage manually.

## Running on the operator's Windows machine

Apply the 24 incremental ZIP over **impl23**, preserving the original Wallet installation and secure data. From the project root:

```powershell
python tool/verify_phase10_impl24_contract.py --check-delivery
python test/features/faucet/test_verify_delivery_manifest.py
flutter analyze
flutter test test/features/faucet
flutter test test/features/faucet/faucet_owner_catalog_6569_test.dart
flutter test --dart-define=FAUCET_FUNDING_TRANSFER_ENABLED=false test/features/faucet/campaign_funding_panel_test.dart test/features/faucet/faucet_funding_transfer_test.dart test/features/faucet/faucet_policy_6564_integration_test.dart test/features/faucet/faucet_funding_reconciliation_test.dart
```

Normal `flutter run -d windows` does not require feature flags. Accept read-only public discovery first, then signed owner GETs. **Do not** create/modify real tokens, invitations or allowlists or consume remaining SCTEST1 without independent authorization. The preexisting accounting repair is closed and must not be replayed.

## Limitations / pending acceptance

The new APIs were inspected directly in backend Go and the contract document. No new TESTNET request or mutation was performed from this development environment. The Flutter SDK mounted in the execution environment did **not** match the official transfer SHA256; the corrupt parts were not used. Only static/integrity checks could be run locally in this cut. The operator must supply Flutter analyze and focused test results before accepting impl24, and any failures must be corrected against this exact cut without proceeding to live mutation.
