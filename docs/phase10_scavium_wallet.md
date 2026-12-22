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
- Faucet route and Dashboard quick-action entry point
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
- `FaucetInvalidTokenError`
- `FaucetInvalidResponseError`
- `FaucetServerError`

User-facing messages are intentionally safe and do not expose signatures, private keys, seeds, or backend raw error payloads.

## UX Contract

The Phase 10 Faucet screen exposes:

- active account address;
- configured Faucet base URL;
- wallet-proof enabled/disabled state;
- dynamic Faucet token catalog loaded from `GET /api/v1/tokens`;
- token selector with explicit `token_id` claims and safe legacy/default fallback when no token is selected;
- optional campaign/invitation/captcha/fingerprint inputs with bounded UI lengths;
- claim submission button;
- latest claim response summary.

The Wallet must show clear messages for:

- success/accepted claim;
- cooldown/rate limit;
- budget exhaustion;
- selected token no longer available;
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
- parsing the public Faucet token catalog;
- loading tokens from `GET /api/v1/tokens`;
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
- legacy claim remains available through repository fallback when proof is disabled or no `token_id` is selected;
- Dashboard exposes Faucet as a primary functional action instead of hiding it in Settings;
- token catalog empty/unavailable states keep safe default-token behavior;
- Web origin failures surface clearly;
- no secrets or full signatures are logged by the new Wallet code;
- documentation and tests are updated together.


## Phase 10 Completion Addendum — Dynamic Faucet Tokens

The Wallet now integrates the Faucet token catalog already exposed by the backend:

- `GET /api/v1/tokens` is consumed when the Faucet screen opens;
- response shape is parsed as `{ "tokens": [...] }`;
- token entries support `id`, `symbol`, optional `name`, `type`, optional `address`, `decimals`, `amount_wei`, and optional `daily_budget_wei`;
- users can select a token before requesting funds;
- selected tokens are sent as `token_id` in `POST /api/v1/claim`;
- when the catalog is empty, unavailable, or the user leaves the selector on default, the Wallet omits `token_id` so the Faucet applies its legacy/default token behavior;
- wallet challenge/proof remains unchanged and still signs only the exact `message` returned by the Faucet;
- Faucet is available from Dashboard quick actions because it is a wallet function, while Settings no longer owns the primary entry point.

Out of scope remains token registration, token creator ownership, dynamic token creation, campaign management and any admin frontend.

### Internal completion review notes

The final Phase 10 review additionally verifies token-catalog edge cases from the Wallet side:

- if the public token catalog is empty or unavailable, claims can still omit `token_id` and use the Faucet legacy/default native behavior;
- if a token was selected and then disappears from a refreshed catalog, the UI no longer sends the stale `token_id`;
- the dropdown value is normalized to the currently loaded catalog to avoid a stale selection crashing the form;
- token deletion/disablement between catalog load and claim remains handled defensively by `FaucetInvalidTokenError`;
- Faucet remains a Dashboard action rather than a Settings-owned feature.

## Implementation Review 2 Closure

The second full ZIP review confirms Phase 10 remains complete and tightens two final Wallet-side consistency points:

- stale selected tokens are not submitted when the public token catalog is unavailable or no longer contains the selected `token_id`; the claim safely omits `token_id` and lets Faucet apply its default legacy/native behavior;
- expired wallet challenge HTTP errors are mapped before the broader invalid-challenge bucket, preserving the specific `FaucetExpiredChallengeError` type while keeping retry behavior recoverable;
- Settings tests now assert that Faucet is no longer a Settings-owned entry point; Dashboard quick actions remain the primary user-facing entry point.


## Phase 10 impl6 (Dec 2026) — Wallet owner self-service integration

The existing Phase 10 wallet-proof claim and token catalog remain intact. Impl6 adds a separate user-owned Faucet resource surface: ERC-20 registration request and campaigns list/create/update/disable, with fresh signed challenges per operation. This consumes existing PhaseX impl26/6558 owner routes; it does not embed the SCAVIUM Faucet admin frontend. Admin review and token activation remain server-controlled. Native asset registration is not permitted by the owner endpoint.

Source and acceptance audit: [Phase 10 impl6 cross audit](phase10_impl6_owner_faucet_audit.md). Backend API requests (independent project): [Faucet 6559+ owner API proposal](faucet_6559_wallet_owner_api_requests.md). Operator continuity: [impl6 handoff](phase10_impl6_handoff.md).

The impl6 code and HTTP-level tests exist, but real Testnet/device acceptance and Flutter test execution are not claimed by this ZIP review. Contract deployment, individual Faucet instances, owner review history and owner invite/allowlist CRUD are separate goals, not features silently considered complete.


## Phase 10 impl8 — Owner registration status and public catalog check (validation pending)

The operator-supplied impl7 ZIP preserved the owner registration/campaign UI and its tests. The local Flutter test suite produced 114 passes and one *unrelated light-theme expectation mismatch*; analysis produced five informational notices. Impl8 resolves these in the Wallet without modifying the existing light theme runtime behavior.

Owner registration can be `pending` or `approved` (including optional on-chain automatic verification), yet this **does not** mean the token is publicly distributed. The owner screen now checks the active public Faucet catalog by token ID **and** contract address, and does not infer SCAVIUM curation or token funding. Provisional uncurated public discovery is a future separate Faucet API, documented in `faucet_6559_provisional_publication_spec.md`. Nothing here changes the backend or turns on automatic token claims. Flutter verification and Testnet acceptance remain pending.

## Phase 10 impl9 — On-chain ERC-20 onboarding before signed owner registration

Impl9 builds on the operator-validated impl8, without rebuilding Faucet claims or campaign CRUD. Owner registration now uses a strict read-only SCAVIUM chain preflight for contract bytecode and ERC-20 metadata. The inspection is valid for at most five minutes and must exactly match the submitted address/name/symbol/decimals before the Wallet requests a challenge; the Faucet still independently verifies authority. Owner `owner()` is an optional UI hint, not proof or an admin privilege. The inspected token can be added to the existing Wallet token registry without signing, and an active public-catalog match enables a **draft** campaign handoff, not automatic campaign creation. Full evidence, acceptance criteria and remaining backend boundaries: [impl9 handoff](phase10_impl9_handoff.md). Compilation and device/Testnet acceptance are pending operator validation; contract deployment remains independent future work.


## Phase 10 impl10 — account-scoped observed ERC-20 contract inventory

Impl10 adds a local watchlist of read-only inspected ERC-20 contracts, separate
from the Wallet token asset registry and Faucet's authoritative owner records.
Entries are scoped by chain ID and selected Wallet account. The frontend permits
fresh re-inspection, explicit acknowledgment of bytecode/metadata differences,
asset import after re-inspection, a fresh-signature registration handoff, and
campaign draft handoff only after active public catalog matching. The SHA-256
runtime code fingerprint is advisory: proxies can change behavior without
changing the proxy bytecode. Local tracking is not proof of authorization.
See `docs/phase10_impl10_handoff.md` for exact status and operator verification.


## Phase 10 impl26.1 - transversal acceptance

Faucet TESTNET 6572.1 deployed; contract 6572 r2 unchanged. See `phase10_impl26_1_transversal_acceptance.md` for current evidence and remaining gates.

## Phase 10 impl26.4 — RC4 closed / artifact readiness (19 December 2026)

The operator explicitly closed RC4 with two deferred evidence obligations (browser-only automated test and independent dual RPC confirmation of real wallet transfers). Windows, Linux, Web and Android functional acceptance retained, iOS deferred. The current record and remaining distribution scope are in [26.4 release readiness](phase10_impl26_4_release_readiness.md), superseding older pending statements only where evidence exists. No new economic behavior or Mainnet certification.

## Phase 10 impl26.4.2 — CI compatibility checkpoint (19 December 2026)

Android APK/AAB CI build and upload accepted from operator run 50504510821; Windows C++ failure before MSIX is addressed by pinning windows-2022 and checking VS17.x. Full signed candidate acceptance still pending; see [26.4.2 Windows CI](phase10_impl26_4_2_windows_ci.md). RC4 stays closed with agreed exceptions; no runtime or contract changes.

## Phase 10 impl26.4.3 — scoped closure (19 December 2026)
Phase 10 CLOSED WITH EXCEPTIONS for controlled TESTNET: RC1–RC4 and release-readiness package accepted (5/5). Candidate CI/integrity and Android signing identity validated by operator; MSIX certificate accepted by attestation despite target-trust failure; Linux packaging and functional evidence accepted with headless smoke limitation. Current complete acta: [26.4.3 closure](phase10_impl26_4_3_closure.md). No public/Mainnet certification. Linux CI/DEB proposed nonblocking 26.5; earlier deferrals preserved.

## Phase 10 impl26.5 — complementary Linux distribution
Phase 10 scoped closure remains intact. Linux CI/portable/DEB and mandatory candidate matrix implemented, actual workflow and Ubuntu clean installation acceptance outstanding. See [26.5 Linux distribution](phase10_impl26_5_linux_distribution.md).

## Phase 10 impl26.5.1 — complementary distribution accepted (19 December 2026)
CI, schema-3 candidate hash/integrity, DEB install and portable/installed WSL graphical launch accepted. Scoped 26.5 100%; Phase 10 remains closed with exceptions. See [26.5.1 distribution closure](phase10_impl26_5_1_distribution_closure.md). No public/Mainnet certification, native clean-host installation claim or new signature validation.


## Coordinación documental 26.5.2 — entrada vigente
Leer obligatoriamente `docs/scavium_coordination_register.md` antes de seleccionar cualquier tarea. Registro revisión 1 compartido Wallet 26.5.2 / Faucet 6575; los procedimientos y restricciones de seguridad históricos se conservan. En caso de estados históricos incompatibles prevalece evidencia más reciente únicamente en el alcance acreditado; nunca convertir diferidos en PASS. IDs permanentes, etapas, dependencias, criterios de retorno y protocolo de continuidad allí definidos. No reabrir Phase 10, no repetir SCPROV1/SCTEST1, no tags/deploy/publicación/operaciones económicas por este corte. Verificar el incremental documental con `python -B tool/verify_delivery_26_5_2.py`. Antes de modificar runtime identificar ID y autorización, actualizar estado con evidencia y reconciliar contraparte antes de acta conjunta. Las tareas anteriores son historia, no nuevas órdenes de ejecución.


## Entrada vigente — corte 26.5.3: puerta de salida TESTNET
Leer `docs/scavium_coordination_register.md` (revisión 2 idéntica en ambos repos) y `docs/scavium_testnet_community_gate.md` (runbook/acta F-11). Prioridad acordada punto 4 externo TESTNET; punto 5 preparación Mainnet durante piloto autorizado. Formato de entrega coordinada: un ZIP con dos raíces sólo cuando corresponde, validación independiente. No reabrir Phase 10, no repetir SCPROV1/SCTEST1, no tags/publicación/deploy ni acciones económicas sin autorización. Verificar con `python -B tool/verify_delivery_26_5_3.py`; estados históricos no son órdenes actuales. No declarar PASS de tareas diferidas o no ejecutadas.


## 26.5.4 — avance de aceptación comunitaria
Phase10 sigue cerrada. Consultar registro común r3 y `docs/scavium_testnet_rc_evidence_6579.md`; no reconstruir candidato CI 26.5 por documentos. No publicar ni crear tags. W-16/17/J-09 pendientes; F-11 no aprobada.
## Corte vigente 26.5.5

Leer registro r4 y `docs/scavium_testnet_rc_evidence_6580.md`. Validar con `python -B tool/verify_delivery_26_5_5.py` (Linux python3). F-11 no aprobada; no tag ni integrales ahora.

Workflow manual sólo candidato; publicación automática por push nuevo tag autorizado con comprobación de firmas e integridad y descarga del borrador. Ver acta 6580.



## Corte 26.5.6 — validación de firma en CI y orden histórico

Leer `docs/scavium_testnet_rc_evidence_6581.md`, registro r5 y gate. El run manual #12 falló en verificadores nuevos Android/MSIX, no en compilaciones. Corrección Wallet 26.5.6, sin nuevas operaciones Faucet ni tag. Respetar títulos originales y anexar cortes cronológicamente al final, no anteponer ni reordenar secciones. Verificador nuevo preserva sellos 6579/6580 vía preimágenes.


## Corte 26.5.7 — candidato CI verificado por jobs y recuperación

CI manual 50689521924 PASS, publicación omitida. Ver docs/scavium_testnet_rc_evidence_6582.md, registro r6, verificador del ZIP tool/verify_community_candidate_26_5_7.py. F-11 no aprobada, J-09 operativo y smoke candidato pendientes; no cambio workflow, firma ni runtime; Phase10 cerrada.


## Corte 6583 / Wallet 26.5.8 — avance hacia piloto TESTNET

Leer primero docs/scavium_testnet_rc_evidence_6583.md y registro r7 (en docs/). F-09 y comprobación independiente candidato CI diferidas por operador, no PASS. Propuesta de acceso restringido Web TESTNET, ya aceptada históricamente; no abrir acceso externo hasta decisión expresa y confirmar identidad actual, respaldo, ventana/cupos, soporte y ausencia de P0/P1. Instaladores y publicación de tags quedan fuera de ese primer alcance provisional. F-11: NO APROBADA todavía; autorización del canal y preflight operativo pendientes. J-09 restaura únicamente snapshot offline mediante ensayos focales. X.5 82/18 histórico; Wallet Phase10 100% alcance cerrado. No modificación runtime, versión, workflow ni tags.

Verificador: python -B tool/verify_delivery_26_5_8.py.


## Corte 6584 / 26.5.9 — 21/12/2026
Punto 4, publicación TESTNET v0.2.4 verificada por captura; piloto autorizado, limitaciones conservadas. Punto 5 preparación Mainnet: intake offline F-14/15/16/J-02. Wallet sincroniza version y msix_version desde tag en CI, sin modificar pubspec local ni tags. Consultar docs/scavium_testnet_rc_evidence_6584.md y docs/scavium_mainnet_readiness_6584.md; registro r8 en docs/. X.5 82/18 histórico, Phase10 100% alcance cerrado. No repetir integrales, no activar Mainnet, no crear tag por esta entrega.
En CI: N=2+(GITHUB_RUN_NUMBER-14), tag vX.Y.Z, versión X.Y.Z+N y MSIX X.Y.Z.N. Publicación push nuevo tag autorizado; manual sólo candidato. Rerun conserva número, no sobrescribe release existente. Próxima release sólo cuando operador decida, no retag v0.2.4. No editar version a mano para próximo tag; mantener release.yml en misma ruta/workflow.


## Corte 6585 / 26.5.10 — 21/12/2026
Operador sellos previos PASS. Continuar punto 5: workspace privado, reto dual de custodia y verificación QBFT condicionada a anchor independiente. F-14/F-16/J-02 pendientes de evidencia real; F-15 bloqueado por segundo host. Phase10 cerrada, v0.2.4 TESTNET publicada, próximo tag sólo por operador; no cambiar release.yml ni repetir integrales. Ver docs/scavium_mainnet_readiness_6585.md y docs/scavium_mainnet_evidence_6585.md. X.5 82/18 histórico, Mainnet 0/4 gates certificados.
Uso de tag automatizado y comandos: docs/scavium_mainnet_readiness_6585.md sección 1. Sin modificar toolchain o pubspec.


## Corte 6586 / 26.5.11 — 21/12/2026
Bases completas y sellos previos PASS. Punto 5: F-14 consumo local de prueba dual, F-16 ventana QBFT, F-15 witness fencing local, J-02 cotejo bytes originales. No certificación real, sin cambios productivos, sin publicar ni integrales. Ver docs/scavium_mainnet_readiness_6586.md y docs/scavium_mainnet_evidence_6586.md. X.5 82/18 histórico, Phase10 cerrada.
Wallet sólo continuidad documental; no cambios de release.


## Corte 26.5.12 — 22/12/2026
Sólo documentación coordinada con 6587. Copiar raíz scavium-wallet.
```powershell
python -B tool/verify_delivery_26_5_12.py
```
No recompilar, ni publicar, ni crear tag por este corte. F-15: frontera local efectiva integrada en el sender productivo; no aceptación distribuida. F-14, F-16 y J-02 conservan pendientes reales. Piloto TESTNET 6584 y Phase10 sin reapertura.


## Corte 26.5.13 — 22/12/2026
Sólo documentación coordinada con 6588. Copiar raíz scavium-wallet.
```powershell
python -B tool/verify_delivery_26_5_13.py
```
No recompilar, ni publicar, ni crear tag por este corte. F-14 cotejo criptográfico antes/después, F-16 capturador RPC de sólo lectura, J-02 cotejo de identidad y originales; no aceptación real. F-15 conserva frontera local 6587. Piloto TESTNET y Phase10 sin reapertura.
