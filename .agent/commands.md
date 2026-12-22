# Phase 10 impl26.1 - transversal

See `.agent/step10.26.1.md` and `docs/phase10_impl26_1_transversal_acceptance.md`. Verify with `python tool/verify_phase10_impl26_1_contract.py --check-delivery`. No economic replay.

---

# Phase 10 impl26 - offline acceptance

```powershell
python tool/verify_phase10_impl26_contract.py --check-delivery
python docs/faucet6572_contract/verify_contract_6572_fixtures.py
flutter analyze
flutter test test/features/faucet test/assets_exact_balance_6572_test.dart
```

No live writes, deposits, activations or claims. See impl26 handoff.

---

# Phase 10 impl25 — Faucet 6571 offline focal acceptance (Windows)

```powershell
python tool/verify_phase10_impl25_contract.py --check-delivery
python test/features/faucet/test_verify_impl25_contract.py
flutter analyze
flutter test test/features/faucet/faucet_registration_reverify_6571_test.dart
flutter test test/features/faucet/faucet_owner_catalog_6569_test.dart test/features/faucet/faucet_owner_integration_test.dart
flutter test test/features/faucet/faucet_owner_responsive_test.dart
```

These are mock tests only. Do not send a real reverify until Faucet 6571 is TESTNET accepted and the owner explicitly approves its exact existing internal registration ID. Never submit the original registration again, create contracts or mutate finance. The original journal and all historical manifests are immutable.

---

# Phase 10 impl24.1 — Windows corrective acceptance (run from project root)

```powershell
python tool/verify_phase10_impl24_contract.py --check-delivery
python tool/verify_phase10_impl24_1_contract.py --check-delivery
python test/features/faucet/test_verify_delivery_manifest.py
flutter analyze
flutter test test/features/faucet/faucet_claim_admission_test.dart test/features/faucet/faucet_policy_6564_integration_test.dart
flutter test test/features/faucet
flutter test --dart-define=FAUCET_FUNDING_TRANSFER_ENABLED=false test/features/faucet/campaign_funding_panel_test.dart test/features/faucet/faucet_funding_transfer_test.dart test/features/faucet/faucet_policy_6564_integration_test.dart test/features/faucet/faucet_funding_reconciliation_test.dart
```

The tests use mocks. Do not execute live claims, deposits, token registrations, mutations, transactions or accounting repairs to validate the correction. The historical claim and financial accounting are already accepted. A successful `flutter analyze` does not replace the two required widget tests.

---

# Phase 10 impl24 — operator Windows acceptance

```powershell
python tool/verify_phase10_impl24_contract.py --check-delivery
python test/features/faucet/test_verify_delivery_manifest.py
flutter analyze
flutter test test/features/faucet
flutter test --dart-define=FAUCET_FUNDING_TRANSFER_ENABLED=false test/features/faucet/campaign_funding_panel_test.dart test/features/faucet/faucet_funding_transfer_test.dart test/features/faucet/faucet_policy_6564_integration_test.dart test/features/faucet/faucet_funding_reconciliation_test.dart
```

No live claim, registration, token/catalog mutation, faucet configuration change or financial operation is authorized by these commands.

---

# Impl16.2 - verificador de diagnostico de campanas (solo Python)

```powershell
python tool/verify_phase10_impl16_1_contract.py
python tool/verify_phase10_impl16_2_contract.py
python -m unittest discover -s test/features/faucet -p "test_*.py" -v
```

---

# SCAVIUM Wallet Phase 10 — impl16 (2026-12-08)

Base ZIP completo impl15.1 validado localmente por el operador. Impl16: historial LOCAL de solicitudes Faucet por cuenta y Chain ID; sin firmas ni challenge IDs persistidos, sin reintentos automáticos. No equivale a estado real de revisión. No backfill de SCTEST1 anterior. Faucet se mantiene en otro chat. Ver `docs/phase10_impl16_handoff.md` y `.agent/step10.16.0.md`.

Pruebas focales Windows (no suite integral):

```powershell
flutter analyze
flutter test test/features/faucet/owner_registration_journal_test.dart
flutter test test/features/faucet/faucet_owner_integration_test.dart
flutter test test/features/faucet/tracked_contract_repository_test.dart
python tool/verify_phase10_impl16_contract.py
python tool/verify_phase10_impl15_contract.py
python tool/verify_phase10_impl15_1_presence.py
```

El test de watchlist `test/features/faucet/tracked_contract_repository_test.dart` sigue siendo parte de los comandos históricos de impl10.

---

# SCAVIUM Wallet Phase 10 — impl15.1 (2026-12-08)

Base: ZIP completo impl15 del operador. Correctivo de paquete, NO de logica de Wallet: restaurado el test de foco `test/lock_return_and_focus_test.dart` que faltaba; verificador de presencia de manifiesto incluido. Impl15 historico 25/25 PASS y impl14.1 15/15 PASS tras restaurar el archivo. Pruebas Flutter de ese test pendientes en Windows. Ver `docs/phase10_impl15_1_handoff.md` y `.agent/step10.15.1.md`.

---

# SCAVIUM Wallet Phase 10 — impl15 (2026-12-08)

Base: ZIP completo impl14.2 recibido del operador; flujo SCTEST1 desplegado en Testnet, inspeccionado y registrado por Wallet con HTTP 202 en Faucet (aún pendiente publicación/curaduría). Impl15 implementa sincronización controlada de CREATE confirmado con My contracts, destino seguro tras desbloquear y tolerancia breve de foco en pantallas no sensibles Windows. No se modifica Faucet ni se envían transacciones. Validación Flutter y aceptación Windows pendientes; ver `docs/phase10_impl15_handoff.md` y `.agent/step10.15.0.md`.

---

# SCAVIUM Wallet Phase 10 — impl14.2 verifier-only correction

Base: complete operator ZIP impl14.1 (589 entries); local `flutter analyze` and Flutter focused tests passed. Python impl14.1 checker was 12/15 because of Dart formatter multiline chaining; runtime picker guard code was correct. Impl14.2 updates only structural Python verifier, adds 10 regression tests, docs and manifest; no changes to Dart production, wallet data or Faucet. Manual Windows JSON picker acceptance without any CREATE transaction is next. See `docs/phase10_impl14_2_handoff.md` and `.agent/step10.14.2.md`.

---

# SCAVIUM Wallet Phase 10 — impl14.1 native file dialog focus correction

Base: user full `scavium-wallet-10.impl14.implementado.zip`; user already independently compiled and verified Solidity 0.8.30 but found native file picker triggered PIN and rerouted to Home. Impl14.1 scopes `inactive` lifecycle exemption to native file dialogs only (2-minute maximum with hard timeout); hidden, paused, detached and ordinary focus loss still lock. Applies to artifact JSON and backup import/export pickers. No changes to keys, deployment journal, broadcast, Faucet, Flutter dependencies or Mainnet. Require local Flutter analyze/test and manual Windows picker acceptance before proceeding with explicitly approved Testnet deployment. See `docs/phase10_impl14_1_native_picker_focus.md` and `.agent/step10.14.1.md`.

---

# SCAVIUM Wallet Phase 10 — impl14 deterministic CREATE acceptance

Source of truth: complete user ZIP `scavium-wallet-10.impl13.1.implementado.zip` (575 entries). User reports impl13/13.1 verifiers 27/27 and 6/6 PASS plus 8/8 Python tests; Flutter impl13 analyze and 12/12 focused tests passed previously. Impl14 adds independent deterministic CREATE receipt-address checking and fixed-supply on-chain totalSupply matching before local confirmation and Faucet handoff. No new signing, broadcast, Faucet endpoint or key-storage change. Offline static verification only in assistant environment; Flutter and solc missing, Testnet live deployment not authorized. See `docs/phase10_impl14_deployment_acceptance.md` and `.agent/step10.14.0.md`. Never silently retry a signed or unresolved deployment; protect Windows DPAPI data.

---

# SCAVIUM Wallet Phase 10 — impl13.1 verification correction

Base: complete operator-provided `scavium-wallet-10.impl13.implementado.zip`.
`flutter analyze` clean, 12 Flutter tests and 3 Python tests passed;
`verify_phase10_impl13_contract.py` had a single FALSE NEGATIVE from Dart
line wrapping. Impl13.1 fixes only the structural checker, adds negative
regression tests and preserves all runtime code. See
`docs/phase10_impl13_1_handoff.md` and `.agent/step10.13.1.md`. Testnet CREATE,
trusted Solidity compilation and Windows DPAPI acceptance are still pending.

---

# SCAVIUM Wallet Phase 10 — impl13 deterministic deployment recovery

Base: full operator ZIP `scavium-wallet-10.impl12.1.implementado.zip`.
Owner-reported `flutter analyze` clean, Flutter contract tests 8/8 PASS, static impl12 20/20 and impl12.1 8/8 PASS. The **impl13** code adds a signed transaction hash before the only CREATE broadcast, safer read-only transaction+receipt verification, v1-read/v2-write journal and offline bytecode recompilation comparison. See `docs/phase10_impl13_deployment_recovery.md` and `.agent/step10.13.0.md`. Not yet compiled or accepted on Testnet. No live chain writes authorized. Do not downgrade v2 journals or erase Windows DPAPI storage. Next: focused local analyze/tests, trusted solc verification, Windows restart acceptance, then separately approved Testnet deployment.

---

# SCAVIUM Wallet Phase 10 — impl11 Windows bootstrap and wallet storage safety

**Base confirmed**: full operator ZIP `scavium-wallet-10.impl10.1.implementado.zip` (2026-12-08). Operator reported clean `flutter analyze` and Flutter tests **126/126 PASS** on impl10.1. This is not impl11 acceptance.

This cumulative follow-up implements a one-zone Flutter bootstrap; a Windows encrypted DPAPI snapshot before any secure-storage access; per-process serialization and fail-closed storage errors; missing/inconsistent Wallet records no longer reset local availability flags or redirect to wallet creation; no silent multiaccount downgrade and no redundant writes on healthy reads; a short-height scrollable Wallet entry; and tests/documentation. Details in `docs/phase10_impl11_windows_safety.md` and `docs/phase10_impl11_handoff.md`.

**Pending operator validation**: focused analyze/tests; repeated startup on Windows user session with existing **test-only** wallet, backup and recoverability verified first. Do not claim DPAPI root cause resolved; plugin Windows v3.1.2 remains pinned. Do not touch Faucet, real chains/funds, wallet seeds, MSIX production secrets, or delete/migrate the existing DPAPI file.

---

# SCAVIUM Wallet Phase 10 — impl10.1 corrective subiteration

Current base: full operator ZIP `scavium-wallet-10.impl10.zip` (2026-12-08), corrected by the **impl10.1 partial incremental**. The user reported three errors from `flutter analyze`; no tests were run on impl10 because analyze failed.

Fix: `TrackedContractRepository` now resolves optional Chain ID at runtime in `listFor`, `saveInspection`, and `remove`. Restored the previously omitted watchlist test and offline verifier. Validation here is static 29/29, not Flutter compilation. Next: operator `flutter analyze` plus focal tests (see `docs/phase10_impl10_1_handoff.md`).

Separate **not fixed** startup issues reported from impl8/impl9: Flutter zone mismatch at `bootstrap.dart`, onboarding RenderFlex overflow, and Windows DPAPI `CryptUnprotectData()` failure with an apparent deletion of the secure-storage file. The last is data-loss sensitive. Don't reset local wallet storage or infer race condition without diagnosis. Respect operator's request to defer fixing these in this correction.

---

# SCAVIUM Wallet Phase 10 — impl10 contract watchlist and owner workflow

Source of truth: full operator ZIP `scavium-wallet-10.impl9.zip`, delivered 2026-12-08. Operator reports `flutter analyze` and Flutter tests passed on that ZIP; counts/logs for this particular run were not attached. Do not infer live Testnet acceptance. Faucet reference is independently DEV Impl26 PhaseX 6558, untouched.

## Delivered source scope

- Strict on-chain read now records SHA-256 of observed runtime contract bytecode (does not reveal proxy implementation changes).
- Account + Chain ID scoped local ERC-20 contract watchlist, separate from the existing global token asset registry.
- `My Faucet resources → My contracts`: inspect, track, revisit, refresh with explicit acknowledgement when code/metadata differs, import after fresh matching re-inspection, remove local tracking only.
- Watchlist → register handoff to existing signed owner registration, always a NEW independent inspection before signing.
- Watchlist → current active Faucet claim catalog comparison → prepare an owner campaign draft; does not create campaign automatically or imply curation.
- Existing registration panel → save verified contract to watchlist without signing.
- Focused unit tests, static checks and SHA256 delivery documentation.

## Boundaries

Tracking **does not prove ownership**; Faucet remains the authority for signing, on-chain authorization, policies, publication, and moderation. No new Faucet routes, no admin permissions, no RPC writes, no token deployments or production operations. Local contract records are public chain metadata in SharedPreferences; no wallet secret or challenge is persisted. Portfolio token list remains legacy globally scoped, distinct from this account-specific watchlist.

## Acceptance

Run focused commands in `.agent/commands.md`; assistant runtime has no Flutter/Dart SDK. Source checks are not a Flutter build. Manual read-only Testnet acceptance can use a known existing ERC-20 to inspect/save/reinspect/import; external submission must be explicitly authorized. To enable deploy-from-Wallet next, a reproducible reviewed Solidity template and compiled artifact plus safe nonce/gas/receipt workflows are needed; do not generate or deploy unreviewed bytecode.

## Wallet Phase 10 impl16.1 — diagnóstico de campañas (Windows)

```powershell
flutter analyze
flutter test test/features/faucet/faucet_campaign_diagnostic_test.dart
flutter test test/features/faucet/faucet_owner_integration_test.dart
python tool/verify_phase10_impl16_1_contract.py
```

En Windows: My Faucet resources → My campaigns → Load my campaigns → (si falla) **Copy safe diagnostic**. No copiar la URL con la firma ni el challenge. Ver `docs/phase10_impl16_1_campaign_diagnostics.md`.


## Wallet Phase 10 impl16.3 - presupuesto preciso de campanas

```powershell
flutter analyze
flutter test test/features/faucet/faucet_campaign_exact_budget_test.dart test/features/faucet/faucet_owner_integration_test.dart
python tool/verify_phase10_impl16_3_contract.py
python tool/verify_phase10_impl16_2_contract.py
```

En Windows y sin realizar mutaciones: My Faucet resources -> My campaigns -> Load -> Edit `sctest1-pilot-1` -> confirmar campo Budget `2000000000000000000` -> Cancel edit. No pulsar Save, Enabled, transferir ni distribuir. Ver `docs/phase10_impl16_3_handoff.md`.


## Wallet Phase 10 impl17 — financiación de campañas / Faucet 6562

```powershell
flutter analyze
flutter test test/features/faucet/faucet_campaign_funding_test.dart test/features/faucet/campaign_funding_panel_test.dart
flutter test test/features/faucet/faucet_owner_integration_test.dart test/features/faucet/faucet_campaign_exact_budget_test.dart
python tool/verify_phase10_impl17_contract.py
```

**Nota histórica de impl17**: en TESTNET 6561 las consultas financieras estuvieron bloqueadas por defecto. **Desde impl17.1**, la consulta firmada está habilitada por defecto en una compilación normal; para un backend antiguo sin 6562, desactivarla con `--dart-define=FAUCET_FUNDING_API_6562_ENABLED=false`. La acreditación real permanece bloqueada (`FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED=false`). Ver `docs/phase10_impl17_funding_panel_handoff.md`.

## Phase 10 impl17.1 — flag de lectura opcional

En un backend con Faucet 6562.1 ya desplegado:

```powershell
flutter run -d windows
```

Compilación opcional contra un Faucet anterior a 6562:

```powershell
flutter run -d windows --dart-define=FAUCET_FUNDING_API_6562_ENABLED=false
```

No se habilitan depósitos reales por omisión. Pruebas focales:

```powershell
flutter analyze
flutter test test/features/faucet/campaign_funding_panel_test.dart test/features/faucet/faucet_campaign_funding_test.dart
python tool/verify_phase10_impl17_contract.py
python tool/verify_phase10_impl17_1_contract.py
```

## Phase 10 impl18 — exact funding preparation and acknowledgement

```powershell
flutter analyze
flutter test test/features/faucet/faucet_campaign_funding_test.dart test/features/faucet/campaign_funding_panel_test.dart test/features/faucet/campaign_funding_deposit_gate_test.dart test/features/faucet/faucet_owner_integration_test.dart test/features/faucet/faucet_campaign_exact_budget_test.dart
# Only the isolated mock test, never a live Wallet launch with this flag:
flutter test --dart-define=FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED=true test/features/faucet/campaign_funding_deposit_gate_test.dart
python tool/verify_phase10_impl18_contract.py --check-delivery
flutter run -d windows
```

In TESTNET 6563, My campaigns -> Funding details -> Refresh funding a few times. Verify exact budget, targets, zero attributed deposits and disabled campaign. Never send deposits, activate or claim without separate authorization. See `docs/phase10_impl18_funding_preparation_handoff.md`.


## Phase 10 impl19 — focused acceptance

```powershell
python tool/verify_phase10_impl19_contract.py --check-delivery
flutter analyze
flutter test test/features/faucet
# MOCKS ONLY; do not launch a live Wallet with this define:
flutter test --dart-define=FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED=true test/features/faucet/campaign_funding_deposit_gate_test.dart
flutter run -d windows
```

Inspect My campaigns and Funding details; signed refresh is manual, normal read-only default. Do not send funds, register deposits, activate or claim. Testnet write acceptance requires distinct authorization. Historical delivery verifiers must be run on their own historical snapshot, not against files legitimately changed in impl19.

## Phase 10 impl20 — Faucet 6564 / portable delivery

```powershell
python tool/verify_phase10_impl20_contract.py --check-delivery
python test/features/faucet/test_verify_delivery_manifest.py
flutter analyze
flutter test test/features/faucet
# Optional override test: mock only.
flutter test --dart-define=FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED=false test/features/faucet/campaign_funding_deposit_gate_test.dart
flutter run -d windows
```

Both funding flags default to true; they are optional overrides, not spending authorization.
`--dart-define=FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED=false` disables registration.
`--dart-define=FAUCET_FUNDING_API_6562_ENABLED=false` disables the funding API UI.
No automatic transfer, registration, activation or claim. For normal TESTNET acceptance see `docs/phase10_impl20_faucet_acceptance.md`. Do not click any mutation or use real deposit hashes without separate operator authorization.

Strict original delivery verification (on pristine extracted ZIP with all prior files present):
`python tool/verify_phase10_impl20_contract.py --check-delivery --strict`.
Local normalized checks must distinguish PASS EXACT and PASS EOL; both satisfy text content acceptance, neither changes files. For historical impl19 on the original snapshot only:
`python tool/verify_delivery_manifest.py docs/phase10_impl19_delivery_manifest.json`.
Do not rerun historic hash manifests against legitimate later source changes.

## Phase 10 impl21 candidate — local validation before acceptance

```powershell
python tool/verify_phase10_impl21_contract.py --check-delivery
python test/features/faucet/test_verify_delivery_manifest.py
flutter analyze
flutter test test/features/faucet
# MOCK RPC ONLY; the new code remains disabled in the normal application:
flutter test --dart-define=FAUCET_FUNDING_TRANSFER_ENABLED=true test/features/faucet/faucet_funding_transfer_test.dart
flutter run -d windows
```

The transfer opt-in is for isolated mock validation in this candidate. Do not
launch a live app with that opt-in or authorize any actual transaction/credit.
Normal Wallet still has the two existing default-true flags; use no defines.
Validate the newline correction and saved journal UI with read-only actions.
Original impl21 ZIP must pass `--check-delivery --strict`. Use normalized
verification on Windows and do not rehash historical manifests.

## Phase 10 impl21.1 — default-on guided TESTNET funding

```powershell
python tool/verify_phase10_impl21_1_contract.py --check-delivery
python test/features/faucet/test_verify_impl21_1_structure.py
python test/features/faucet/test_verify_delivery_manifest.py
flutter analyze
flutter test test/features/faucet
# Explicit OFF override, mocks only; verifies no RPC request on disabled path.
flutter test --dart-define=FAUCET_FUNDING_TRANSFER_ENABLED=false test/features/faucet/faucet_funding_transfer_test.dart test/features/faucet/faucet_policy_6564_integration_test.dart
```

Normal focused tests cover the default ON sender with mock RPC. For a
read-only visual check, use `flutter run -d windows` and prepare a quote.
Do not authorize/send, register, activate or claim without separate approval.
Optional override: `flutter run -d windows --dart-define=FAUCET_FUNDING_TRANSFER_ENABLED=false`.
No mandatory defines for the three funding features. Strict SHA256 checks
are for the original delivery; historical manifests remain immutable.

## Phase 10 impl21.2 — regression validation

```powershell
python tool/verify_phase10_impl21_2_contract.py --check-delivery
flutter analyze
flutter test test/features/faucet
flutter test --dart-define=FAUCET_FUNDING_TRANSFER_ENABLED=false test/features/faucet/campaign_funding_panel_test.dart test/features/faucet/faucet_funding_transfer_test.dart test/features/faucet/faucet_policy_6564_integration_test.dart
```

Both modes run the panel regression; transfer and claim tests use mocks.
Normal Wallet remains default-on; no real mutation is authorized.
Do not run prior delivery manifests on intentionally modified later files.

## Impl21.3 verification (mock tests only)
```powershell
python tool/verify_phase10_impl21_3_contract.py --check-delivery
flutter analyze
flutter test test/features/faucet
flutter test --dart-define=FAUCET_FUNDING_TRANSFER_ENABLED=false test/features/faucet/campaign_funding_panel_test.dart test/features/faucet/faucet_funding_transfer_test.dart test/features/faucet/faucet_policy_6564_integration_test.dart test/features/faucet/faucet_funding_reconciliation_test.dart
```

## Impl21.3.1
```powershell
python tool/verify_phase10_impl21_3_1_contract.py --check-delivery
flutter analyze
flutter test test/features/faucet
flutter test --dart-define=FAUCET_FUNDING_TRANSFER_ENABLED=false test/features/faucet/campaign_funding_panel_test.dart test/features/faucet/faucet_funding_transfer_test.dart test/features/faucet/faucet_policy_6564_integration_test.dart test/features/faucet/faucet_funding_reconciliation_test.dart
```
Do not apply historical delivery manifests to later modified files. The new
verifier checks the current delta and independently checks retained 21.3 files.

## Phase 10 impl22 — comprobaciones focalizadas

```powershell
python tool/verify_phase10_impl22_contract.py --check-delivery
python test/features/faucet/test_verify_delivery_manifest.py
flutter analyze
flutter test test/features/faucet
flutter test --dart-define=FAUCET_FUNDING_TRANSFER_ENABLED=false test/features/faucet/campaign_funding_panel_test.dart test/features/faucet/faucet_funding_transfer_test.dart test/features/faucet/faucet_policy_6564_integration_test.dart test/features/faucet/faucet_funding_reconciliation_test.dart
```

No se requiere Dart define nuevo. Compilar/ejecutar normalmente para preparar la prueba de lectura y revisión. No presionar Confirm claim sin autorización expresa; ver handoff impl22. Los tests utilizan mocks.

## Phase 10 impl23 — recovery 6568.1

```powershell
python tool/verify_phase10_impl23_contract.py --check-delivery
python test/features/faucet/test_verify_delivery_manifest.py
flutter analyze
flutter test test/features/faucet
flutter test --dart-define=FAUCET_FUNDING_TRANSFER_ENABLED=false test/features/faucet/campaign_funding_panel_test.dart test/features/faucet/faucet_funding_transfer_test.dart test/features/faucet/faucet_policy_6564_integration_test.dart test/features/faucet/faucet_funding_reconciliation_test.dart
```

All tests are mock-only. No new Dart define is required. Do not rerun historical delivery manifests against intentionally superseded files. The impl23 verifier retains the prior funding structural contract and checks all unchanged base files independently. Run Wallet normally, preserve secure storage and use `Recover saved claim (read-only)` for the historical claim. See handoff. Do not press `Confirm claim` or submit a second claim.

## Phase 10 impl24.1.1 — owner tabs runtime and Windows resizing regression

```powershell
python tool/verify_phase10_impl24_1_1_contract.py --check-delivery
python test/features/faucet/test_verify_impl24_1_1_contract.py
python test/features/faucet/test_verify_delivery_manifest.py
python test/features/faucet/test_verify_impl24_1_contract.py
flutter analyze
flutter test test/features/faucet/faucet_owner_responsive_test.dart test/features/faucet/faucet_owner_catalog_6569_test.dart test/features/faucet/faucet_owner_integration_test.dart
flutter test test/features/faucet/faucet_claim_admission_test.dart test/features/faucet/faucet_policy_6564_integration_test.dart
flutter test test/features/faucet
flutter test --dart-define=FAUCET_FUNDING_TRANSFER_ENABLED=false test/features/faucet/campaign_funding_panel_test.dart test/features/faucet/faucet_funding_transfer_test.dart test/features/faucet/faucet_policy_6564_integration_test.dart test/features/faucet/faucet_funding_reconciliation_test.dart
flutter run -d windows
```

Manually resize `My Faucet resources` on Windows and visit Register ERC-20,
My campaigns, My contracts and My tokens; check no TabController length/assert,
RenderFlex overflow or overlapping blocking controls. Do not send live owner
mutations to test layout. Earlier `--check-delivery` manifest versions represent
historical source and are superseded for the paths changed by impl24.1.1; the
new verifier checks all unchanged historical files. No Testnet financial action.


## Phase 10 impl26.2 Web

```powershell
python tool/verify_delivery_manifest.py docs/phase10_impl26_2_delivery_manifest.json
python tool/verify_phase10_impl26_contract.py
fvm flutter analyze
fvm flutter test test/web_acceptance_26_2_test.dart test/app_theme_tokens_test.dart test/app_error_boundary_test.dart test/features/faucet/faucet_claim_admission_test.dart
node tool/test_web_captcha_bridge_26_2.cjs
```

See dedicated Web acceptance runbook for isolated CAPTCHA host and release build. Do not replay pilot.

## Phase 10 impl26.2.1 — isolated bridge
- python tool/verify_delivery_manifest.py docs/phase10_impl26_2_1_delivery_manifest.json
- node --check deploy/captcha-bridge/bridge.js
- node tool/test_web_captcha_bridge_26_2.cjs
- node tool/test_web_captcha_bridge_26_2_1.cjs
- Deploy ONLY deploy/captcha-bridge/bridge.js to the isolated origin after hash verification; see docs/phase10_impl26_2_1_captcha_diagnostics.md. No Flutter rebuild or Faucet changes.

## Phase 10 impl26.2.2
- python tool/verify_delivery_manifest.py docs/phase10_impl26_2_2_delivery_manifest.json
- node --check deploy/captcha-bridge/bridge.js
- node tool/test_web_captcha_bridge_26_2.cjs
- node tool/test_web_captcha_bridge_26_2_1.cjs
- Deploy ONLY the isolated deploy/captcha-bridge/bridge.js after hash verification. No Flutter build, Nginx reload or Faucet changes.

## Phase 10 impl26.2.3
- python tool/verify_delivery_manifest.py docs/phase10_impl26_2_3_delivery_manifest.json
- python tool/verify_phase10_impl26_contract.py
- fvm flutter analyze
- fvm flutter test test/web_captcha_focus_26_2_3_test.dart test/web_acceptance_26_2_test.dart test/lock_return_and_focus_test.dart test/native_file_dialog_lifecycle_test.dart test/features/faucet/faucet_claim_admission_test.dart
- node tool/test_web_captcha_bridge_26_2.cjs
- node tool/test_web_captcha_bridge_26_2_1.cjs
- Build and deploy full Wallet Web bundle only with previous FAUCET defines; child bridge unchanged. No live claim until operator review.

## Phase 10 impl26.2.4
```powershell
python tool/verify_delivery_manifest.py docs/phase10_impl26_2_4_delivery_manifest.json
python tool/verify_phase10_impl26_contract.py
fvm flutter analyze
fvm flutter test test/features/faucet/faucet_asset_import_26_2_4_test.dart test/features/faucet/faucet_claim_admission_test.dart test/features/faucet/faucet_claim_recovery_test.dart test/features/faucet/faucet_claim_review_test.dart test/features/faucet/faucet_owner_catalog_6569_test.dart test/features/faucet/tracked_contract_repository_test.dart test/features/faucet/faucet_owner_responsive_test.dart test/features/faucet/owner_erc20_preflight_test.dart test/web_captcha_focus_26_2_3_test.dart test/web_acceptance_26_2_test.dart test/lock_return_and_focus_test.dart test/native_file_dialog_lifecycle_test.dart test/assets_exact_balance_6572_test.dart
node tool/test_web_captcha_bridge_26_2.cjs
node tool/test_web_captcha_bridge_26_2_1.cjs
fvm flutter build web --release --dart-define=FAUCET_BASE_URL=https://faucet.testnet.scavium.network --dart-define=FAUCET_ENABLE_WALLET_PROOF=true --dart-define=FAUCET_CHALLENGE_RETRY_ON_EXPIRED=true
```
See docs/phase10_impl26_2_4_asset_import.md for nonmutating acceptance. No repeat claim, deposit, activation, or new isolated bridge deployment. Browser-only test remains an explicit skip on VM.

## Phase 10 impl26.2.5
```powershell
python tool/verify_delivery_manifest.py docs/phase10_impl26_2_5_delivery_manifest.json
python tool/verify_phase10_impl26_contract.py
fvm flutter analyze
fvm flutter test test/exact_amount_26_2_5_test.dart test/send_token_review_26_2_5_test.dart test/assets_exact_balance_6572_test.dart test/portfolio_summary_test.dart test/asset_account_context_test.dart test/features/faucet/faucet_asset_import_26_2_4_test.dart test/features/faucet/faucet_claim_review_test.dart test/features/faucet/faucet_claim_admission_test.dart test/features/faucet/faucet_claim_recovery_test.dart test/features/faucet/faucet_policy_6564_integration_test.dart test/features/faucet/faucet_funding_reconciliation_test.dart test/features/faucet/campaign_funding_panel_test.dart test/features/faucet/funding_amount_dialog_test.dart test/features/faucet/faucet_owner_catalog_6569_test.dart test/features/faucet/faucet_owner_responsive_test.dart test/features/faucet/tracked_contract_repository_test.dart test/features/faucet/owner_erc20_preflight_test.dart test/features/contracts test/web_captcha_focus_26_2_3_test.dart test/web_acceptance_26_2_test.dart test/lock_return_and_focus_test.dart test/native_file_dialog_lifecycle_test.dart
python tool/test_web_release_26_2_5.py
node tool/test_web_bootstrap_26_2_5.cjs
node tool/test_web_captcha_bridge_26_2.cjs
node tool/test_web_captcha_bridge_26_2_1.cjs
fvm flutter build web --release --pwa-strategy=none --dart-define=FAUCET_BASE_URL=https://faucet.testnet.scavium.network --dart-define=FAUCET_ENABLE_WALLET_PROOF=true --dart-define=FAUCET_CHALLENGE_RETRY_ON_EXPIRED=true
python tool/prepare_web_release_26_2_5.py build/web
Get-Content build/web/wallet-release.txt
tar -czf scavium-wallet-impl26.2.5-testnet-web.tar.gz -C build/web .
Get-FileHash scavium-wallet-impl26.2.5-testnet-web.tar.gz -Algorithm SHA256
```
Only after inspecting existing Nginx configuration and applying effective no-store policy: upload prepared archive and deploy/wallet-web/deploy_testnet_26_2_5.sh to websites, then run script as root with archive path, SHA256 and wallet-release.txt value. Verify from external Windows PowerShell with curl.exe as in handoff. No browser data removal, no isolated bridge replacement, no live payments required.

## Phase 10 impl26.2.5.1 — prepare existing Web build
```powershell
python tool/verify_delivery_manifest.py docs/phase10_impl26_2_5_1_delivery_manifest.json
python tool/test_web_release_26_2_5.py
python tool/prepare_web_release_26_2_5.py build/web
Get-Content build/web/wallet-release.txt
tar -czf scavium-wallet-impl26.2.5.1-testnet-web.tar.gz -C build/web .
Get-FileHash scavium-wallet-impl26.2.5.1-testnet-web.tar.gz -Algorithm SHA256
```
Check exit code after each command, do not archive on preparation failure. Do not deploy the earlier unprepared TAR. Node tests internally PASS, optional on Windows if Node absent. No Flutter rebuild or Faucet changes required if retaining the successful 26.2.5 build. Server header preflight from 26.2.5 still required.

## Phase 10 impl26.2.6 — RC3 focal validation (Windows PowerShell)

Run from repository root after applying the incremental on 26.2.5.1. Stop after any nonzero exit; no whole-project test suite or real transaction. Use existing pinned FVM installation (Flutter 3.41.5 / Dart 3.11.3), no dependency upgrades.

~~~powershell
python tool/verify_delivery_manifest.py docs/phase10_impl26_2_6_delivery_manifest.json
python docs/faucet6572_contract/verify_contract_6572_fixtures.py
python tool/test_web_release_26_2_5.py
fvm flutter --version
fvm flutter analyze --no-pub
$focal = @(
  'test/features/faucet/faucet_owner_read_scope_26_2_6_test.dart',
  'test/features/faucet/faucet_wallet_proof_service_test.dart',
  'test/features/faucet/faucet_owner_catalog_6569_test.dart',
  'test/features/faucet/faucet_owner_integration_test.dart',
  'test/features/faucet/faucet_owner_responsive_test.dart',
  'test/features/faucet/faucet_campaign_diagnostic_test.dart',
  'test/features/faucet/faucet_intent_service_6572_test.dart',
  'test/features/faucet/faucet_intent_6572_test.dart',
  'test/features/faucet/faucet_intent_ui_6572_test.dart',
  'test/features/faucet/faucet_claim_admission_test.dart',
  'test/features/faucet/faucet_claim_review_test.dart',
  'test/features/faucet/faucet_repository_test.dart',
  'test/features/faucet/faucet_registration_reverify_6571_test.dart',
  'test/features/faucet/owner_erc20_preflight_test.dart',
  'test/features/faucet/faucet_campaign_funding_test.dart',
  'test/features/faucet/campaign_funding_panel_test.dart',
  'test/exact_amount_26_2_5_test.dart',
  'test/send_token_review_26_2_5_test.dart',
  'test/features/faucet/faucet_asset_import_26_2_4_test.dart',
  'test/assets_exact_balance_6572_test.dart',
  'test/web_acceptance_26_2_test.dart',
  'test/web_captcha_focus_26_2_3_test.dart'
)
fvm flutter test --no-pub --reporter expanded @focal
$security = @(
  'test/features/faucet/faucet_funding_transfer_test.dart',
  'test/features/faucet/faucet_funding_recovery_test.dart',
  'test/features/faucet/faucet_funding_reconciliation_test.dart',
  'test/features/faucet/campaign_funding_deposit_gate_test.dart',
  'test/features/faucet/faucet_claim_recovery_test.dart'
)
fvm flutter test --no-pub --reporter expanded @security
~~~

Browser-mock test on a local full Web SDK with Chrome installed (not live Testnet acceptance):
~~~powershell
fvm flutter test --no-pub --platform chrome --reporter expanded test/features/faucet/faucet_owner_read_scope_26_2_6_test.dart
~~~
Linux offline/mock deployment integration, optional on Windows; use a Linux machine or WSL with Python, bash and coreutils:
~~~bash
python3 -m unittest discover -s tool -p 'test_web_deploy_26_2_6.py' -v
bash -n deploy/wallet-web/deploy_testnet_26_2_5.sh
~~~
Node (optional if unavailable):
~~~powershell
node tool/test_web_bootstrap_26_2_5.cjs
node tool/test_web_captcha_bridge_26_2.cjs
node tool/test_web_captcha_bridge_26_2_1.cjs
~~~
No need to retest the earlier deployed release solely for LF. When ready to accept new Dart behavior, build 26.2.6 once and prepare it:
~~~powershell
fvm flutter build web --release --pwa-strategy=none --dart-define=FAUCET_BASE_URL=https://faucet.testnet.scavium.network --dart-define=FAUCET_ENABLE_WALLET_PROOF=true --dart-define=FAUCET_CHALLENGE_RETRY_ON_EXPIRED=true
python tool/prepare_web_release_26_2_5.py build/web
$marker = [System.IO.File]::ReadAllBytes((Resolve-Path 'build/web/wallet-release.txt'))
if ($marker.Length -ne 65 -or $marker[64] -ne 10 -or [System.Text.Encoding]::ASCII.GetString($marker) -cnotmatch '\A[a-f0-9]{64}\n\z') { throw 'Invalid release marker; do not archive' }
Get-Content build/web/wallet-release.txt
tar -czf scavium-wallet-impl26.2.6-testnet-web.tar.gz -C build/web .
Get-FileHash scavium-wallet-impl26.2.6-testnet-web.tar.gz -Algorithm SHA256
~~~
Check each command exit, especially build, preparation and tar. Upload the updated existing deployment script only in an authorized Wallet Web window; it emits a 26.2.6 release identifier; pass the actual tar hash and marker value as before. No Faucet changes, no Nginx changes if preflight passes, no storage cleanup. Follow the privacy-safe acceptance matrix in docs/phase10_impl26_2_6_rc3_acceptance.md.

## Phase 10 impl26.2.7 — Windows validation and historical Web deploy

Apply incremental to 26.2.6. Execute from repo root in PowerShell; stop on first failure. Same pinned FVM, same host, same deploy/helper script paths. No new Faucet deployment, no browser cleanup.

```powershell
python tool/verify_delivery_manifest.py docs/phase10_impl26_2_7_delivery_manifest.json
if ($LASTEXITCODE -ne 0) { throw "Manifest failed" }
python docs/faucet6572_contract/verify_contract_6572_fixtures.py
if ($LASTEXITCODE -ne 0) { throw "Contract fixtures failed" }
python tool/test_web_release_26_2_5.py
if ($LASTEXITCODE -ne 0) { throw "Release tests failed" }
fvm flutter analyze --no-pub
if ($LASTEXITCODE -ne 0) { throw "Analyze failed" }
fvm flutter test --no-pub --reporter expanded test/wallet_restore_pin_26_2_7_test.dart test/native_preview_26_2_7_test.dart
if ($LASTEXITCODE -ne 0) { throw "Focal tests failed" }
fvm flutter build web --release --pwa-strategy=none --dart-define=FAUCET_BASE_URL=https://faucet.testnet.scavium.network --dart-define=FAUCET_ENABLE_WALLET_PROOF=true --dart-define=FAUCET_CHALLENGE_RETRY_ON_EXPIRED=true
if ($LASTEXITCODE -ne 0) { throw "Build failed" }
python tool/prepare_web_release_26_2_5.py build/web
if ($LASTEXITCODE -ne 0) { throw "Prepare failed" }
$archive = 'scavium-wallet-impl26.2.7-testnet-web.tar.gz'
tar -czf $archive -C build/web .
if ($LASTEXITCODE -ne 0) { throw "TAR failed" }
$sha = (Get-FileHash $archive -Algorithm SHA256).Hash.ToLowerInvariant()
$release = (Get-Content build/web/wallet-release.txt -Raw).Trim()
$jsSha = (Get-FileHash build/web/main.dart.js -Algorithm SHA256).Hash.ToLowerInvariant()
scp $archive deploy/wallet-web/deploy_testnet_26_2_5.sh usuario@wallet.testnet.scavium.network:/home/usuario/
if ($LASTEXITCODE -ne 0) { throw "Transfer failed" }
ssh -t usuario@wallet.testnet.scavium.network "sudo bash /home/usuario/deploy_testnet_26_2_5.sh /home/usuario/$archive $sha $release"
if ($LASTEXITCODE -ne 0) { throw "Deployment failed" }
$actual = curl.exe -fsS https://wallet.testnet.scavium.network/wallet-release.txt
if ($LASTEXITCODE -ne 0 -or $actual -ne $release) { throw "Release mismatch" }
curl.exe -fsS "https://wallet.testnet.scavium.network/main.dart.js?release=$release" -o "$env:TEMP\scavium-wallet-main-26.2.7.js"
if ($LASTEXITCODE -ne 0) { throw "JS download failed" }
$served = (Get-FileHash "$env:TEMP\scavium-wallet-main-26.2.7.js" -Algorithm SHA256).Hash.ToLowerInvariant()
if ($served -ne $jsSha) { throw "JS mismatch" }
Write-Host "RELEASE: $release; main.dart.js SHA256: $served"
curl.exe -I https://wallet.testnet.scavium.network/wallet-release.txt
```

If deploy succeeds, normal tab reload only. In isolated Chrome profile holding restored A without PIN: Verify backup and set PIN; original backup and password, new PIN and confirmation, then normal unlock. Verify A address; load tokens, registrations, managed journal, campaigns. Preserve B and Desktop. Do not send funds or reverify. If registrations fail, return only controlled display diagnosis. Never share backup, credentials, signed URL or PIN.


## Phase 10 impl26.2.8 — RC3 consolidated validation and historical Web deploy

Apply the incremental to the complete operator 26.2.7 tree. Run this single block from the same repo root in PowerShell. Same historical deployment host, helper, backup and smoke. Stop on failure; no cleanup or Faucet changes.

```powershell
python tool/verify_delivery_manifest.py docs/phase10_impl26_2_8_delivery_manifest.json
if ($LASTEXITCODE -ne 0) { throw "Manifest failed" }
python docs/faucet6572_contract/verify_contract_6572_fixtures.py
if ($LASTEXITCODE -ne 0) { throw "Contract fixtures failed" }
python tool/test_web_release_26_2_5.py
if ($LASTEXITCODE -ne 0) { throw "Release tests failed" }
fvm flutter analyze --no-pub
if ($LASTEXITCODE -ne 0) { throw "Analyze failed" }
fvm flutter test --no-pub --reporter expanded test/wallet_navigation_26_2_8_test.dart test/wallet_restore_pin_26_2_7_test.dart test/native_preview_26_2_7_test.dart
if ($LASTEXITCODE -ne 0) { throw "Focal tests failed" }
fvm flutter build web --release --pwa-strategy=none --dart-define=FAUCET_BASE_URL=https://faucet.testnet.scavium.network --dart-define=FAUCET_ENABLE_WALLET_PROOF=true --dart-define=FAUCET_CHALLENGE_RETRY_ON_EXPIRED=true
if ($LASTEXITCODE -ne 0) { throw "Build failed" }
python tool/prepare_web_release_26_2_5.py build/web
if ($LASTEXITCODE -ne 0) { throw "Prepare failed" }
$archive = 'scavium-wallet-impl26.2.8-testnet-web.tar.gz'
tar -czf $archive -C build/web .
if ($LASTEXITCODE -ne 0) { throw "TAR failed" }
$sha = (Get-FileHash $archive -Algorithm SHA256).Hash.ToLowerInvariant()
$release = (Get-Content build/web/wallet-release.txt -Raw).Trim()
$jsSha = (Get-FileHash build/web/main.dart.js -Algorithm SHA256).Hash.ToLowerInvariant()
scp $archive deploy/wallet-web/deploy_testnet_26_2_5.sh usuario@wallet.testnet.scavium.network:/home/usuario/
if ($LASTEXITCODE -ne 0) { throw "Transfer failed" }
ssh -t usuario@wallet.testnet.scavium.network "sudo bash /home/usuario/deploy_testnet_26_2_5.sh /home/usuario/$archive $sha $release"
if ($LASTEXITCODE -ne 0) { throw "Deployment failed" }
$actual = curl.exe -fsS https://wallet.testnet.scavium.network/wallet-release.txt
if ($LASTEXITCODE -ne 0 -or $actual -ne $release) { throw "Release mismatch" }
curl.exe -fsS "https://wallet.testnet.scavium.network/main.dart.js?release=$release" -o "$env:TEMP\scavium-wallet-main-26.2.8.js"
if ($LASTEXITCODE -ne 0) { throw "JS download failed" }
$served = (Get-FileHash "$env:TEMP\scavium-wallet-main-26.2.8.js" -Algorithm SHA256).Hash.ToLowerInvariant()
if ($served -ne $jsSha) { throw "JS mismatch" }
Write-Host "RELEASE: $release; main.dart.js SHA256: $served"
curl.exe -I https://wallet.testnet.scavium.network/wallet-release.txt
```

Reload normally in existing Chrome A and B. A already has a verified new PIN from 26.2.7: enter it, do not restore again unless the application explicitly offers the missing-PIN flow. Verify owner address, tokens, registrations, campaigns and journal; normal lock/unlock and reload. B: verify its existing address and no owner resources of A. Review full native balance without confirming. See RC3 acceptance report.


## Phase 10 impl26.2.9 — RC3 consolidated validation and historical Web deploy

Apply the incremental to the complete operator 26.2.8 tree. Run this single block from the same repo root in PowerShell. Same historical deployment host, helper, backup and smoke. Stop on failure; no cleanup or Faucet changes.

```powershell
python tool/verify_delivery_manifest.py docs/phase10_impl26_2_9_delivery_manifest.json
if ($LASTEXITCODE -ne 0) { throw "Manifest failed" }
python docs/faucet6572_contract/verify_contract_6572_fixtures.py
if ($LASTEXITCODE -ne 0) { throw "Contract fixtures failed" }
python tool/test_web_release_26_2_5.py
if ($LASTEXITCODE -ne 0) { throw "Release tests failed" }
fvm flutter analyze --no-pub
if ($LASTEXITCODE -ne 0) { throw "Analyze failed" }
fvm flutter test --no-pub --reporter expanded test/features/faucet/tracked_contract_discovery_26_2_9_test.dart test/features/faucet/tracked_contract_repository_test.dart test/wallet_navigation_26_2_8_test.dart test/wallet_restore_pin_26_2_7_test.dart test/native_preview_26_2_7_test.dart
if ($LASTEXITCODE -ne 0) { throw "Focal tests failed" }
fvm flutter build web --release --pwa-strategy=none --dart-define=FAUCET_BASE_URL=https://faucet.testnet.scavium.network --dart-define=FAUCET_ENABLE_WALLET_PROOF=true --dart-define=FAUCET_CHALLENGE_RETRY_ON_EXPIRED=true
if ($LASTEXITCODE -ne 0) { throw "Build failed" }
python tool/prepare_web_release_26_2_5.py build/web
if ($LASTEXITCODE -ne 0) { throw "Prepare failed" }
$archive = 'scavium-wallet-impl26.2.9-testnet-web.tar.gz'
tar -czf $archive -C build/web .
if ($LASTEXITCODE -ne 0) { throw "TAR failed" }
$sha = (Get-FileHash $archive -Algorithm SHA256).Hash.ToLowerInvariant()
$release = (Get-Content build/web/wallet-release.txt -Raw).Trim()
$jsSha = (Get-FileHash build/web/main.dart.js -Algorithm SHA256).Hash.ToLowerInvariant()
Write-Host "ARCHIVE SHA256: $sha; RELEASE HASH: $release; MAIN.DART.JS: $jsSha"
scp $archive deploy/wallet-web/deploy_testnet_26_2_5.sh usuario@wallet.testnet.scavium.network:/home/usuario/
if ($LASTEXITCODE -ne 0) { throw "Transfer failed" }
ssh -t usuario@wallet.testnet.scavium.network "sudo bash /home/usuario/deploy_testnet_26_2_5.sh /home/usuario/$archive $sha $release"
if ($LASTEXITCODE -ne 0) { throw "Deployment failed" }
$actual = curl.exe -fsS https://wallet.testnet.scavium.network/wallet-release.txt
if ($LASTEXITCODE -ne 0 -or $actual -ne $release) { throw "Release mismatch" }
curl.exe -fsS "https://wallet.testnet.scavium.network/main.dart.js?release=$release" -o "$env:TEMP\scavium-wallet-main-26.2.9.js"
if ($LASTEXITCODE -ne 0) { throw "JS download failed" }
$served = (Get-FileHash "$env:TEMP\scavium-wallet-main-26.2.9.js" -Algorithm SHA256).Hash.ToLowerInvariant()
if ($served -ne $jsSha) { throw "JS mismatch" }
Write-Host "RELEASE: $release; main.dart.js SHA256: $served"
curl.exe -I https://wallet.testnet.scavium.network/wallet-release.txt
```

Reload existing Chrome A and B normally; no backup restore, Faucet restart or economic operation. A: My contracts > Check my Faucet publications > inspect and explicitly save one or both verified records, reload and verify persistence; load managed journal. B: check publications (no A records); review full SCV balance without confirming. See RC3 acceptance report.


## Phase 10 impl26.3 — RC4 first cut: exact transfer review

Apply only to the complete 26.2.9 source. Run as one block from repository root; failure aborts all subsequent statements within the block. No Faucet restart or storage cleanup.

```powershell
& {
  python tool/verify_delivery_manifest.py docs/phase10_impl26_3_delivery_manifest.json
  if ($LASTEXITCODE -ne 0) { throw "Manifest failed" }
  python docs/faucet6572_contract/verify_contract_6572_fixtures.py
  if ($LASTEXITCODE -ne 0) { throw "Contract fixtures failed" }
  python tool/test_web_release_26_2_5.py
  if ($LASTEXITCODE -ne 0) { throw "Release tests failed" }
  python tool/test_web_deploy_26_2_6.py
  if ($LASTEXITCODE -ne 0) { throw "Deploy tests failed" }
  fvm flutter analyze --no-pub
  if ($LASTEXITCODE -ne 0) { throw "Analyze failed" }
  fvm flutter test --no-pub --reporter expanded test/wallet_transfer_rc4_26_3_test.dart test/send_token_review_26_2_5_test.dart test/features/faucet/faucet_funding_transfer_test.dart test/features/faucet/tracked_contract_discovery_26_2_9_test.dart test/exact_amount_26_2_5_test.dart test/native_preview_26_2_7_test.dart test/assets_exact_balance_6572_test.dart test/wallet_navigation_26_2_8_test.dart test/features/faucet/faucet_intent_ui_6572_test.dart test/features/faucet/faucet_intent_6572_test.dart test/features/faucet/faucet_owner_read_scope_26_2_6_test.dart
  if ($LASTEXITCODE -ne 0) { throw "Focal tests failed" }
  fvm flutter build web --release --pwa-strategy=none --dart-define=FAUCET_BASE_URL=https://faucet.testnet.scavium.network --dart-define=FAUCET_ENABLE_WALLET_PROOF=true --dart-define=FAUCET_CHALLENGE_RETRY_ON_EXPIRED=true
  if ($LASTEXITCODE -ne 0) { throw "Build failed" }
  python tool/prepare_web_release_26_2_5.py build/web
  if ($LASTEXITCODE -ne 0) { throw "Prepare failed" }
  $archive = 'scavium-wallet-impl26.3-testnet-web.tar.gz'
  tar -czf $archive -C build/web .
  if ($LASTEXITCODE -ne 0) { throw "TAR failed" }
  $sha = (Get-FileHash $archive -Algorithm SHA256).Hash.ToLowerInvariant()
  $release = (Get-Content build/web/wallet-release.txt -Raw).Trim()
  $jsSha = (Get-FileHash build/web/main.dart.js -Algorithm SHA256).Hash.ToLowerInvariant()
  Write-Host "ARCHIVE SHA256: $sha; RELEASE HASH: $release; MAIN.DART.JS: $jsSha"
  scp $archive deploy/wallet-web/deploy_testnet_26_2_5.sh usuario@wallet.testnet.scavium.network:/home/usuario/
  if ($LASTEXITCODE -ne 0) { throw "Transfer failed" }
  ssh -t usuario@wallet.testnet.scavium.network "sudo bash /home/usuario/deploy_testnet_26_2_5.sh /home/usuario/$archive $sha $release"
  if ($LASTEXITCODE -ne 0) { throw "Deployment failed" }
  $actual = curl.exe -fsS https://wallet.testnet.scavium.network/wallet-release.txt
  if ($LASTEXITCODE -ne 0 -or $actual -ne $release) { throw "Release mismatch" }
  curl.exe -fsS "https://wallet.testnet.scavium.network/main.dart.js?release=$release" -o "$env:TEMP\scavium-wallet-main-26.3.js"
  if ($LASTEXITCODE -ne 0) { throw "JS download failed" }
  $served = (Get-FileHash "$env:TEMP\scavium-wallet-main-26.3.js" -Algorithm SHA256).Hash.ToLowerInvariant()
  if ($served -ne $jsSha) { throw "JS mismatch" }
  Write-Host "RELEASE: $release; main.dart.js SHA256: $served"
  curl.exe -I https://wallet.testnet.scavium.network/wallet-release.txt
  if ($LASTEXITCODE -ne 0) { throw "Headers failed" }
  Write-Host "DEPLOYMENT VERIFICATION: PASS"
}
```

Reload A/B without resetting storage. A: load managed journal (local-only explanation), check publications before any registration; no mutation. B: copy full SCV balance, paste in Send SCV to A and review; must reject commission-inclusive insufficiency. MAX native and ERC-20: review then cancel, verify exact amounts, fee and total. No real send in this acceptance step. Actual broadcast acceptance is a separate RC4 gate. See docs/phase10_impl26_3_rc4_transfer_review.md.

## Phase 10 impl26.3.1 — RC4 acceptance only; no redeploy
Apply to complete 26.3. No app code or deployed artifact changes.

```powershell
& {
    python tool/verify_delivery_manifest.py docs/phase10_impl26_3_1_delivery_manifest.json
    if ($LASTEXITCODE -ne 0) { throw "Manifest failed" }
    python tool/test_rc4_transfers_26_3_1.py
    if ($LASTEXITCODE -ne 0) { throw "Receipt verifier mock tests failed" }
    fvm flutter analyze --no-pub
    if ($LASTEXITCODE -ne 0) { throw "Analyze failed" }
    fvm flutter test --no-pub --reporter expanded
    if ($LASTEXITCODE -ne 0) { throw "Integral tests failed" }
}
```

Perform the two small controlled TESTNET transfers in the acceptance doc. Do not send twice. After confirmations:
```powershell
& {
    $nativeHash = Read-Host "Desktop A to B 0.0001 SCV transaction hash"
    $tokenHash = Read-Host "Web B to A 0.123 SCTEST1 transaction hash"
    python tool/verify_rc4_transfers_26_3_1.py --native $nativeHash --erc20 $tokenHash
    if ($LASTEXITCODE -ne 0) { throw "Receipt verification not PASS: do not resend" }
}
```

Browser-only test (complete Flutter Web SDK and Chrome): fvm flutter test --no-pub --platform chrome test/web_acceptance_26_2_test.dart

Linux release build (in Linux environment, prerequisites installed and real keyring available):
```bash
fvm flutter build linux --release --dart-define=FAUCET_BASE_URL=https://faucet.testnet.scavium.network --dart-define=FAUCET_ENABLE_WALLET_PROOF=true --dart-define=FAUCET_CHALLENGE_RETRY_ON_EXPIRED=true
```
Android release build (existing configured SDK and controlled signing credentials):
```powershell
fvm flutter build apk --release --dart-define=FAUCET_BASE_URL=https://faucet.testnet.scavium.network --dart-define=FAUCET_ENABLE_WALLET_PROOF=true --dart-define=FAUCET_CHALLENGE_RETRY_ON_EXPIRED=true
```
Do not distribute unsigned artifacts or disclose signing files. Install/run complete Linux bundle and APK on appropriate real platforms; see acceptance matrix. No transactions on additional platforms required in this pass.

## Phase 10 impl26.3.2 — remaining RC4 acceptance; no redeploy or new sends

Apply incremental over complete 26.3.1. From repo root (Windows PowerShell):
```powershell
python tool/verify_delivery_manifest.py docs/phase10_impl26_3_2_delivery_manifest.json
if ($LASTEXITCODE -ne 0) { throw "Manifest failed" }
```
If already run, return the existing receipt verifier output. Otherwise retrieve the two existing Testnet hashes from Activity/Explorer (do not repeat transfers):
```powershell
& {
  $nativeHash = Read-Host "Existing Desktop A to B SCV transaction hash"
  $tokenHash = Read-Host "Existing Web B to A SCTEST1 transaction hash"
  python tool/verify_rc4_transfers_26_3_1.py --native $nativeHash --erc20 $tokenHash
  if ($LASTEXITCODE -ne 0) { throw "Receipt verification not PASS: do not resend" }
}
```
If actual amounts or directions differ from the prescribed pair report existing details without sending more. Send only public hashes/output, never credentials.

Chrome targeted test (Linux or Windows with full pinned SDK and Chrome):
```bash
fvm flutter test --no-pub --platform chrome --reporter expanded test/web_acceptance_26_2_test.dart
```
No need to rerun VM suite or build/deploy Web, or redo Linux runtime merely for screenshots.

Android (use existing configured SDK and controlled release signing):
```powershell
& {
  fvm flutter doctor -v
  if ($LASTEXITCODE -ne 0) { throw "Doctor failed" }
  fvm flutter build apk --release --dart-define=FAUCET_BASE_URL=https://faucet.testnet.scavium.network --dart-define=FAUCET_ENABLE_WALLET_PROOF=true --dart-define=FAUCET_CHALLENGE_RETRY_ON_EXPIRED=true
  if ($LASTEXITCODE -ne 0) { throw "APK build failed" }
  Get-FileHash build/app/outputs/flutter-apk/app-release.apk -Algorithm SHA256
  adb devices
  if ($LASTEXITCODE -ne 0) { throw "ADB unavailable" }
}
```
Doctor output may report missing optional platforms; Android SDK/toolchain must be ready before attempting build. Existing Linux doctor reports missing SDK 36 and licenses. On the controlled Android device install/update using the same signing identity; stop if signature mismatch, do not uninstall or erase data. Check launch, existing wallet unlock or new dedicated test profile, correct chain, Home/Assets, MAX review/cancel if funded, local journal and lock/reopen. No additional transfer/claim/owner mutation. Return build output and operator PASS/FAIL/BLOCKED (no sensitive details, no screenshots required). Report if Android needs explicit deferral rather than weakening storage/signing. iOS deferred.

## Phase 10 impl26.3.3 — RC4 functional closure; no rebuild/redeploy

Apply documentation-only delta on full 26.3.2. Validate:
```powershell
python tool/verify_delivery_manifest.py docs/phase10_impl26_3_3_delivery_manifest.json
if ($LASTEXITCODE -ne 0) { throw "Manifest failed" }
```

No repeated economic operations, platform smoke or full suite required. Android release and device accepted. Chrome regression blocked, not PASS; do not rerun without bounded supervision. For optional later diagnosis, run only the browser-specific test:
```powershell
fvm flutter test --no-pub --platform chrome --reporter expanded --plain-name "browser screenshot guard never calls native platform" --timeout 1m test/web_acceptance_26_2_test.dart
```
The test timeout does not guarantee a compiler/browser startup timeout. If no useful progress after 3 minutes, cancel with Ctrl+C; record last console lines and phase if identifiable. Do not terminate unrelated Chrome processes or clear browser profiles. Not required for functional closure. For any later receipt audit use existing public hashes and unchanged verifier (26.3.1); never resend. Formal unconditional acceptance requires PASS or explicit operator acceptance of both residual evidence limitations. See closure note. No Mainnet acceptance.

## Phase 10 impl26.4 — release tooling validation only
RC4 closed with operator-authorized exceptions. Apply delta over full 26.3.3. From repo root (PowerShell):
```powershell
& {
  python tool/verify_delivery_manifest.py docs/phase10_impl26_4_delivery_manifest.json
  if ($LASTEXITCODE -ne 0) { throw "Manifest failed" }
  python tool/test_release_assets_26_4.py
  if ($LASTEXITCODE -ne 0) { throw "Release asset tests failed" }
  fvm dart tool/test_build_private_26_4.dart
  if ($LASTEXITCODE -ne 0) { throw "Signing log boundary tests failed" }
  fvm flutter analyze --no-pub
  if ($LASTEXITCODE -ne 0) { throw "Analyze failed" }
  fvm flutter test --no-pub --reporter expanded test/build_tool_version_test.dart
  if ($LASTEXITCODE -ne 0) { throw "Focused test failed" }
}
```
Linux, if accepted real bundle remains available (Python >= 3.11):
```bash
python3 tool/test_package_linux_26_4.py
python3 tool/package_linux_26_4.py --bundle build/linux/x64/release/bundle --output /tmp/scavium-wallet-0.2.3+2-linux-x64.tar.gz
sha256sum /tmp/scavium-wallet-0.2.3+2-linux-x64.tar.gz
```
Do not overwrite existing artifact; choose another path if it exists. Extract and smoke only when convenient; keep existing secure storage. No requirement to rebuild if accepted bundle already exists. For Android/MSIX candidate acceptance, use existing signing credentials and manual GitHub workflow branch dispatch only after operator agrees; no tag/public release, no store publication. The workflow retains verified flat candidate artifact set; verify downloaded files with python tool/release_assets_26_4.py verify --directory <directory> --version 0.2.3+2, and independently verify actual signatures. No mandatory fresh Web deploy or RC4 transfer/test repetition.

## Phase 10 impl26.4.1 — repair and candidate acceptance

Apply 26.4.1 over the complete operator 26.4 ZIP. Validate the NEW manifest only; historical 26.4 remains immutable. Do not autoformat before manifest check. PowerShell:
```powershell
& {
  python tool/verify_delivery_manifest.py docs/phase10_impl26_4_1_delivery_manifest.json
  if ($LASTEXITCODE -ne 0) { throw "Manifest failed" }
  python tool/test_release_assets_26_4.py
  if ($LASTEXITCODE -ne 0) { throw "Release tests failed" }
  python tool/test_package_linux_26_4.py
  if ($LASTEXITCODE -ne 0) { throw "Linux packaging tests failed" }
  fvm dart tool/test_build_private_26_4.dart
  if ($LASTEXITCODE -ne 0) { throw "Private command tests failed" }
  fvm dart tool/test_artifact_binding_26_4_1.dart
  if ($LASTEXITCODE -ne 0) { throw "Artifact binding tests failed" }
  fvm flutter analyze --no-pub
  if ($LASTEXITCODE -ne 0) { throw "Analyze failed" }
  fvm flutter test --no-pub --reporter expanded test/build_tool_version_test.dart
  if ($LASTEXITCODE -ne 0) { throw "Focused tests failed" }
}
```
Only after local PASS and operator authorization, run existing GitHub Release workflow via manual dispatch from the intended branch, not a tag. Save the verified candidate artifact directory and verify using `python tool/release_assets_26_4.py verify --directory <directory> --version 0.2.3+2`. Old schema 1 reports are insufficient and must not be rehashed to masquerade as schema 2. Verify platform signatures and trust separately. See the candidate acta in docs/phase10_impl26_4_1_candidate_acceptance.md. Do not publish, create tags, or repeat RC4 transfers. 

## Phase 10 impl26.4.2 — Windows CI stabilization

Apply incremental over complete consolidated 26.4.1, main 6a03504. New manifest only; historical records remain unchanged. From repo root (PowerShell):
```powershell
& {
  python tool/verify_delivery_manifest.py docs/phase10_impl26_4_2_delivery_manifest.json
  if ($LASTEXITCODE -ne 0) { throw "Manifest failed" }
  python tool/test_release_workflow_26_4_2.py
  if ($LASTEXITCODE -ne 0) { throw "Workflow regression failed" }
  python tool/test_release_assets_26_4.py
  if ($LASTEXITCODE -ne 0) { throw "Release asset regression failed" }
}
```
After verifying changes, commit the incremental on main and push main only (no tag), then manually dispatch Release on main. Require successful Windows toolchain preflight (VS17.x), Android APK/AAB, Windows MSIX, final flat assembly and candidate upload. The tag-specific checks/publication must be skipped on branch dispatch. Use artifacts from the same new run; do not mix the previous Android artifact with the new Windows build. Follow 26.4.1 candidate SHA256/signature verification and Linux packaging acceptance. No repeat RC4 transfers or app build locally solely for this CI fix. See docs/phase10_impl26_4_2_windows_ci.md.

## Phase 10 impl26.4.3 — documentary closure
Apply only over verified 26.4.2. From repository root:
```powershell
python tool/verify_delivery_manifest.py docs/phase10_impl26_4_3_delivery_manifest.json
if ($LASTEXITCODE -ne 0) { throw "Manifest failed" }
```
New manifest only. No rebuild, redeploy, tag, public release or repeated transfers required for this closure. Retain the candidate archive/manifest and evidence. See docs/phase10_impl26_4_3_closure.md. Public distribution trust remains a separate gate; no bypass of MSIX trust policy. Linux CI/DEB proposed as 26.5, not a blocker.

## Phase 10 impl26.5 — Linux distribution follow-up
Apply over operator 26.4.3. PowerShell from repo root:
```powershell
& {
  python tool/verify_delivery_manifest.py docs/phase10_impl26_5_delivery_manifest.json
  if ($LASTEXITCODE -ne 0) { throw "Manifest failed" }
  python tool/test_release_assets_26_4.py
  if ($LASTEXITCODE -ne 0) { throw "Legacy tests failed" }
  python tool/test_release_assets_26_5.py
  if ($LASTEXITCODE -ne 0) { throw "Release matrix failed" }
  python tool/test_release_workflow_26_4_2.py
  if ($LASTEXITCODE -ne 0) { throw "Workflow regression failed" }
  python tool/test_release_workflow_26_5.py
  if ($LASTEXITCODE -ne 0) { throw "Linux workflow failed" }
}
```
Ubuntu amd64 (Python >= 3.11, cc and dpkg-deb available):
```bash
python3 tool/test_package_linux_26_4.py
python3 tool/test_linux_distribution_26_5.py
```
Manual GitHub Release branch dispatch on main only after operator authorization. Download the same run's final candidate and verify using tool/release_assets_26_5.py (schema 3); older schema-2 candidate remains on 26.4 verifier. See docs/phase10_impl26_5_linux_distribution.md for clean Ubuntu smoke and expected results. No public release, no tag, no economic operation.

## Phase 10 impl26.5.1 — documentary distribution closure
Apply over verified 26.5, validate new manifest only:
```powershell
python tool/verify_delivery_manifest.py docs/phase10_impl26_5_1_delivery_manifest.json
if ($LASTEXITCODE -ne 0) { throw "Manifest failed" }
```
No rebuild, tag, publication or repeated wallet operations required. Preserve accepted candidate archive, manifest, sums and evidence. See docs/phase10_impl26_5_1_distribution_closure.md.


## Coordinación documental 26.5.2 — entrada vigente
Leer obligatoriamente `docs/scavium_coordination_register.md` antes de seleccionar cualquier tarea. Registro revisión 1 compartido Wallet 26.5.2 / Faucet 6575; los procedimientos y restricciones de seguridad históricos se conservan. En caso de estados históricos incompatibles prevalece evidencia más reciente únicamente en el alcance acreditado; nunca convertir diferidos en PASS. IDs permanentes, etapas, dependencias, criterios de retorno y protocolo de continuidad allí definidos. No reabrir Phase 10, no repetir SCPROV1/SCTEST1, no tags/deploy/publicación/operaciones económicas por este corte. Verificar el incremental documental con `python -B tool/verify_delivery_26_5_2.py`. Antes de modificar runtime identificar ID y autorización, actualizar estado con evidencia y reconciliar contraparte antes de acta conjunta. Las tareas anteriores son historia, no nuevas órdenes de ejecución.


## Entrada vigente — corte 26.5.3: puerta de salida TESTNET
Leer `docs/scavium_coordination_register.md` (revisión 2 idéntica en ambos repos) y `docs/scavium_testnet_community_gate.md` (runbook/acta F-11). Prioridad acordada punto 4 externo TESTNET; punto 5 preparación Mainnet durante piloto autorizado. Formato de entrega coordinada: un ZIP con dos raíces sólo cuando corresponde, validación independiente. No reabrir Phase 10, no repetir SCPROV1/SCTEST1, no tags/publicación/deploy ni acciones económicas sin autorización. Verificar con `python -B tool/verify_delivery_26_5_3.py`; estados históricos no son órdenes actuales. No declarar PASS de tareas diferidas o no ejecutadas.
## Corte vigente 26.5.4 — verificación documental

```bash
python3 -B tool/verify_delivery_26_5_4.py
```

Windows: usar python en lugar de python3. Leer acta común 6579; no repetir integrales ni publicar.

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
