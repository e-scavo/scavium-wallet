# Phase 10 — SCAVIUM Faucet Phase 30 Wallet Proof Integration

## Overview

Phase 10 integrates SCAVIUM Wallet with SCAVIUM Faucet Phase 30.

The Faucet backend already supports optional wallet proof through a short-lived single-use challenge, while still preserving legacy claim compatibility. The Wallet must use the proof flow by default when possible, across Desktop, Android, iOS, and Web.

Phase 10 is intentionally a Faucet integration phase. It does not add WalletConnect, dApp connectivity, new chain/RPC behavior, analytics, telemetry, or changes to private key storage semantics.

## Source of Truth

The Phase 10 implementation is derived from the ZIP-delivered codebase only.

The Faucet implementation included under `scavium-netgen/cmd/scavium-faucet` defines the real HTTP contract:

- `POST /api/v1/wallet/challenge`
- `POST /api/v1/claim`
- compatibility aliases under `/api/v1/faucet/...`
- challenge request field: `address`
- challenge response fields: `id`, `address`, `nonce`, `message`, `expires_at`, `created_at`
- claim proof fields: `wallet_challenge_id`, `wallet_signature`
- optional claim fields: `token_id`, `campaign_id`, `invitation_code`, `captcha_token`, `fingerprint`

The Wallet must not invent alternate runtime field names. Internal models may expose wallet-oriented names, but wire JSON must match Faucet.

## Required User Flow

1. User selects or already has an active SCAVIUM account.
2. Wallet requests a Faucet challenge with the active account address.
3. Wallet signs exactly the `message` string returned by Faucet.
4. Wallet submits a Faucet claim with:
   - `address`
   - optional claim metadata
   - `wallet_challenge_id`
   - `wallet_signature`
5. Wallet displays the accepted claim status or a clear user-facing error.

## Exact Message Signing Rule

The Wallet must sign exactly the challenge `message` received from Faucet.

It must not:

- reconstruct the message from nonce/address/time;
- trim the message;
- normalize whitespace;
- normalize line endings;
- alter casing;
- persist or reuse a challenge after the current flow.

The proof service must verify that the challenge address and the active wallet address match before signing.

## Replay and Expiry Behavior

Faucet challenges are short-lived, single-use, and replay-safe.

The Wallet must:

- treat invalid/expired/used challenge errors as recoverable once;
- request a new challenge and retry the claim once;
- avoid retrying invalid signatures automatically;
- avoid persisting challenge IDs or challenge messages outside the active claim operation.

## Origin Behavior

Flutter Web/browser requests may include `Origin`.

The Faucet deployment must configure explicit allowed origins through `SCAVIUM_FAUCET_WALLET_ALLOWED_ORIGINS` for browser/Web claims. Desktop, Android, and iOS normally do not depend on Origin unless the HTTP client explicitly adds one.

Production deployments must not rely on wildcard origins.

## Phase 10 Implementation Scope

Phase 10 adds:

- `lib/features/faucet/domain/faucet_models.dart`
- `lib/features/faucet/domain/faucet_errors.dart`
- `lib/features/faucet/data/faucet_client.dart`
- `lib/features/faucet/application/faucet_wallet_proof_service.dart`
- `lib/features/faucet/application/faucet_repository.dart`
- `lib/features/faucet/presentation/faucet_screen.dart`
- Faucet route and Settings entry point
- `AppConfig` Faucet environment configuration
- focused Faucet model/client/proof/repository tests
- agent prompts for the Phase 10 execution flow

## Configuration

The Wallet reads Faucet settings through compile-time environment values:

- `FAUCET_BASE_URL`
- `FAUCET_ENABLE_WALLET_PROOF`
- `FAUCET_CHALLENGE_RETRY_ON_EXPIRED`

Defaults target SCAVIUM testnet Faucet behavior and keep wallet proof enabled.

Example Flutter invocation:

```bash
flutter run \
  --dart-define=FAUCET_BASE_URL=https://faucet.testnet.scavium.network \
  --dart-define=FAUCET_ENABLE_WALLET_PROOF=true \
  --dart-define=FAUCET_CHALLENGE_RETRY_ON_EXPIRED=true
```

For Web production, the chosen Wallet origin must also be present in Faucet deployment configuration.

## Error Model

Phase 10 models Faucet errors as typed exceptions:

- `FaucetNetworkError`
- `FaucetTimeoutError`
- `FaucetInvalidChallengeError`
- `FaucetExpiredChallengeError`
- `FaucetInvalidSignatureError`
- `FaucetOriginNotAllowedError`
- `FaucetRateLimitedError`
- `FaucetCooldownError`
- `FaucetBudgetExceededError`
- `FaucetCaptchaRequiredError`
- `FaucetInvalidResponseError`
- `FaucetServerError`

User-facing messages are intentionally safe and do not expose signatures, private keys, seeds, or backend raw error payloads.

## UX Contract

The Phase 10 Faucet screen exposes:

- active account address;
- configured Faucet base URL;
- wallet-proof enabled/disabled state;
- optional token/campaign/invitation/captcha/fingerprint inputs with bounded UI lengths;
- claim submission button;
- latest claim response summary.

The Wallet must show clear messages for:

- success/accepted claim;
- cooldown/rate limit;
- budget exhaustion;
- captcha requirement/failure;
- invalid signature;
- origin not allowed;
- timeout/network/server failure.

## Tests

Phase 10 includes focused tests for:

- parsing real Faucet Phase 30 challenge response shape;
- accepting generic challenge aliases for defensive compatibility;
- serializing real claim JSON with proof fields;
- omitting blank optional fields;
- parsing accepted claim responses;
- posting the real challenge path and `address` body;
- mapping invalid challenge, origin rejection, timeout, proxy/non-JSON 5xx, and invalid success JSON;
- signing the exact returned challenge message without local reconstruction;
- rejecting address mismatch and expired challenges before signing;
- retrying invalid challenge once;
- submitting directly through legacy flow when wallet proof is disabled;
- not retrying invalid signatures.

Recommended follow-up manual validation:

- Desktop challenge + sign + claim;
- Android challenge + sign + claim;
- Web with allowed Origin;
- Web with rejected Origin;
- expired/reused challenge retry behavior against a staging Faucet.

## Done Criteria

Phase 10 is complete when:

- Wallet uses proof flow by default when configured;
- Faucet JSON wire contract matches `cmd/scavium-faucet`;
- challenge message is signed exactly as received;
- invalid/expired/reused challenge retries once with a new challenge;
- invalid signatures are not retried automatically;
- legacy claim remains available through repository fallback when proof is disabled;
- Web origin failures surface clearly;
- no secrets or full signatures are logged by the new Wallet code;
- documentation and tests are updated together.
