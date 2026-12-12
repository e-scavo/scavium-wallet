# SCAVIUM Wallet Phase 10 impl23 — handoff Faucet 6568.1

## Preconditions and contract
- Source: operator applied Wallet impl22, backend Faucet 6568.1 (deployment reported by operator, 2026-12-12). The public admission version remains 6567; the new recovery contract is 6568. No extra build flag or Faucet deployment is required.
- Keep secure storage and the original pending journal. Do not reset Wallet, clear storage, reinstall with data loss or downgrade to impl22 after journal migration.
- The old key is stored in the journal. Do not copy it into a URL, logs or diagnostic message. Recovery never creates a key, challenge, signature, payment or POST.
- Scope lookup: `GET /api/v1/claim/{claim_id}` if durable ID is known, else `GET /api/v1/claim-result?address=...&token_id=...&campaign_id=...` with `Idempotency-Key` and optional original `X-Claim-Invitation-Code` header. The only other request in explicit recovery is `GET /api/v1/config` to check the chain, not admission policy. Unknown policy, disabled/expired campaign and unavailable token catalog do not block recovery if config chain is valid. For the key/header transport, HTTPS or loopback test endpoints only; redirects are not followed.

## Apply and verify on Windows
Apply the partial ZIP over impl22, preserving paths. Do not replace app data. Run the new verifier, `flutter analyze` and `flutter test test/features/faucet` as in `.agent/commands.md`; normal `flutter run -d windows` is sufficient. Previous delivery manifests are historical snapshots, not the current verifier.

## Recover the existing first ERC20 claim — read only
1. Open Wallet normally; choose the original recipient `0x3c6Ac9a74F72b467b5CAB7c8c81a6Dba6B102a9E` on SCAVIUM Testnet (chain 1987374788). It is not the campaign owner. Open public **Faucet** (not My Faucet resources).
2. Under the first SCAVIUM Faucet card, locate **Claim recovery and diagnostics**, then **Recover saved claim (read-only)**. New claim review is blocked while the journal is pending. No claim lookup runs on opening the screen; the normal catalog/config loads are GETs.
3. An impl22 journal normally has key and digest only. The first recovery opens **Restore original claim context**. If desired select the original token and enter campaign ID on the main screen first, solely to prefill the dialog; compatibility need not be checked. Enter the original values in the dialog:
   - Token ID `sctest1`; type ERC-20; symbol `SCTEST1`.
   - Contract `0xE8169c2f1285302629a0a99cB852a9f9829047E9`.
   - Exact base units `1000000000000000000`; decimals `18`.
   - Campaign `sctest1-pilot-1`; invitation and fingerprint blank (as in the historical review screenshot).
   - Legacy native default unchecked, original signed admission checked.
   - Use **Verify saved context and look up result**. It verifies the old digest locally first. If it does not match, stop and restore original values; do not delete the journal or invent metadata. No POST is reachable from this dialog.
4. With a matching digest, the existing key is used in the header, not generated again. For a known saved claim ID the lookup uses the existing ID directly. Expected response for this historical operation (not a live response captured during development): HTTP 200, status `confirmed`, claim ID `claim_fc202b4b0f0d453ec3bbbf9781a38add`, TX `0x62e0b19a61329dbbbe33ef3145e8639240f08947f16f2ed295d097e73bc006d7`, 1 SCTEST1, token/campaign as above. The original request correlation `fca77e1a309ca0d5148343c899d4f45e` is operator evidence, not a lookup key; a v1 journal did not persist it on HTTP 500. The current GET correlation is persisted.
5. Capture the result card (HTTP, request ID, UTC, claim ID, hash, status and amount), then close and reopen Wallet. The **Last saved Faucet result** card must show the same durable result without automatic replay. Do not press **Review Faucet claim** or **Confirm claim**. The app allows new explicitly reviewed intentions only after terminal recovery, but operator authorization is not implied by that UI.
6. If GET gives HTTP 400/404/503, timeout, malformed identity, a different hash, or an unexpected status: keep the original journal; copy safe diagnostic and share it with Faucet. Only explicit GET recovery is permitted; no new POST, key or transfer. `paused` and `failed` are held conservatively under reconciliation because Faucet administrative recovery may resume processing.

## Financial separation
The claim GET gives the Faucet's processing result, not a proof of gas settlement. On-chain PASS previously established independently on R01/R02. Historical accounting repair belongs only to Faucet `accounting-reconcile`; expected values after the operator accepts it: token credited 2000000000000000000, distributed 1000000000000000000, available 1000000000000000000, gas credited 600000000, spent 51527000, released 248473000, available 548473000, confirmed 1 and pending 0. No automatic financial mutation in Wallet. Until separate confirmation, keep accounting acceptance pending.

## Limits
The original v1 digest is irreversible; if original metadata has changed and cannot be reconstructed, lookup remains blocked. The UI can restore exact old metadata manually, independent of today's catalog. An old acknowledgement without pending is promoted if nonterminal. Journal serialization is in-process; no claim is made about multi-process locking or OS crash durability beyond verified secure-storage writes. The previous historical manifest remains immutable. No platform build, device or live Testnet operation was performed during development. Web CAPTCHA remains the existing manual flow; no integrated Turnstile solver is added here.
