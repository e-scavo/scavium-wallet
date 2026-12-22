## Corte 26.5.13 — 22/12/2026
Sólo documentación coordinada con 6588. Copiar raíz scavium-wallet.
```powershell
python -B tool/verify_delivery_26_5_13.py
```
No recompilar, ni publicar, ni crear tag por este corte. F-14 cotejo criptográfico antes/después, F-16 capturador RPC de sólo lectura, J-02 cotejo de identidad y originales; no aceptación real. F-15 conserva frontera local 6587. Piloto TESTNET y Phase10 sin reapertura.

---

## Corte 26.5.12 — 22/12/2026
Sólo documentación coordinada con 6587. Copiar raíz scavium-wallet.
```powershell
python -B tool/verify_delivery_26_5_12.py
```
No recompilar, ni publicar, ni crear tag por este corte. F-15: frontera local efectiva integrada en el sender productivo; no aceptación distribuida. F-14, F-16 y J-02 conservan pendientes reales. Piloto TESTNET 6584 y Phase10 sin reapertura.

---

## Corte 6586 / 26.5.11 — 21/12/2026
Bases completas y sellos previos PASS. Punto 5: F-14 consumo local de prueba dual, F-16 ventana QBFT, F-15 witness fencing local, J-02 cotejo bytes originales. No certificación real, sin cambios productivos, sin publicar ni integrales. Ver docs/scavium_mainnet_readiness_6586.md y docs/scavium_mainnet_evidence_6586.md. X.5 82/18 histórico, Phase10 cerrada.

## Corte 6585 / 26.5.10 — 21/12/2026
Operador sellos previos PASS. Continuar punto 5: workspace privado, reto dual de custodia y verificación QBFT condicionada a anchor independiente. F-14/F-16/J-02 pendientes de evidencia real; F-15 bloqueado por segundo host. Phase10 cerrada, v0.2.4 TESTNET publicada, próximo tag sólo por operador; no cambiar release.yml ni repetir integrales. Ver docs/scavium_mainnet_readiness_6585.md y docs/scavium_mainnet_evidence_6585.md. X.5 82/18 histórico, Mainnet 0/4 gates certificados.

## Corte 6584 / 26.5.9 — 21/12/2026
Punto 4, publicación TESTNET v0.2.4 verificada por captura; piloto autorizado, limitaciones conservadas. Punto 5 preparación Mainnet: intake offline F-14/15/16/J-02. Wallet sincroniza version y msix_version desde tag en CI, sin modificar pubspec local ni tags. Consultar docs/scavium_testnet_rc_evidence_6584.md y docs/scavium_mainnet_readiness_6584.md; registro r8 en docs/. X.5 82/18 histórico, Phase10 100% alcance cerrado. No repetir integrales, no activar Mainnet, no crear tag por esta entrega.

Priorizar F-14 y F-16 preparación técnica; F-15 requiere segundo host. No nueva publicación en este corte.

# Entrada vigente — 26.5.8

## Corte 6583 / Wallet 26.5.8 — avance hacia piloto TESTNET

Leer primero docs/scavium_testnet_rc_evidence_6583.md y registro r7 (en docs/). F-09 y comprobación independiente candidato CI diferidas por operador, no PASS. Propuesta de acceso restringido Web TESTNET, ya aceptada históricamente; no abrir acceso externo hasta decisión expresa y confirmar identidad actual, respaldo, ventana/cupos, soporte y ausencia de P0/P1. Instaladores y publicación de tags quedan fuera de ese primer alcance provisional. F-11: NO APROBADA todavía; autorización del canal y preflight operativo pendientes. J-09 restaura únicamente snapshot offline mediante ensayos focales. X.5 82/18 histórico; Wallet Phase10 100% alcance cerrado. No modificación runtime, versión, workflow ni tags.

Verificar: python -B tool/verify_delivery_26_5_8.py. Historial posterior a esta entrada no es instrucción activa.

---

# Entrada vigente — 26.5.7

CI manual 50689521924 PASS, publicación omitida. Ver docs/scavium_testnet_rc_evidence_6582.md, registro r6, verificador del ZIP tool/verify_community_candidate_26_5_7.py. F-11 no aprobada, J-09 operativo y smoke candidato pendientes; no cambio workflow, firma ni runtime; Phase10 cerrada.
Verificar: python -B tool/verify_delivery_26_5_7.py.

---

# Entrada vigente — 26.5.6

Leer primero `docs/scavium_testnet_rc_evidence_6581.md` y registro r5. Prioridad: corregir validadores CI, ejecutar manual sin tag; F-11 no aprobada, J-09 pendiente. No ejecutar integrales, no reabrir Phase10. Historial de prompts a continuación, no órdenes activas.

## Corte vigente 26.5.5

Leer registro r4 y `docs/scavium_testnet_rc_evidence_6580.md`. Validar con `python -B tool/verify_delivery_26_5_5.py` (Linux python3). F-11 no aprobada; no tag ni integrales ahora.

Workflow manual sólo candidato; publicación automática por push nuevo tag autorizado con comprobación de firmas e integridad y descarga del borrador. Ver acta 6580.

# Entrada vigente — 26.5.4 (post cierre Phase10)

Leer `docs/scavium_testnet_rc_evidence_6579.md`, registro común r3 y gate. Próximos F-01 edición metadata, F-07 admin read-only y W-16/17/J-09. No repetir F-02..06 ni rehacer builds por documentación. F-11 no aprobada. Verificar con `python -B tool/verify_delivery_26_5_4.py`.

---

## Histórico — corte anterior

# Entrada vigente — 26.5.3 (post cierre Phase10)

## Entrada vigente — corte 26.5.3: puerta de salida TESTNET
Leer `docs/scavium_coordination_register.md` (revisión 2 idéntica en ambos repos) y `docs/scavium_testnet_community_gate.md` (runbook/acta F-11). Prioridad acordada punto 4 externo TESTNET; punto 5 preparación Mainnet durante piloto autorizado. Formato de entrega coordinada: un ZIP con dos raíces sólo cuando corresponde, validación independiente. No reabrir Phase 10, no repetir SCPROV1/SCTEST1, no tags/publicación/deploy ni acciones económicas sin autorización. Verificar con `python -B tool/verify_delivery_26_5_3.py`; estados históricos no son órdenes actuales. No declarar PASS de tareas diferidas o no ejecutadas.

---

## Historial — no ejecutar como tarea activa

# Phase 10 impl26.2 - Web remediation

See `.agent/step10.26.2.md` and `docs/phase10_impl26_2_web_acceptance.md`. Faucet 6574 unchanged. Isolated CAPTCHA host requires operator setup.

---

# Phase 10 impl26.1 - transversal

See `.agent/step10.26.1.md` and `docs/phase10_impl26_1_transversal_acceptance.md`. Verify with `python tool/verify_phase10_impl26_1_contract.py --check-delivery`. No economic replay.

---

# SCAVIUM Wallet Phase 10 - impl26 (2026-12-15)

Base: accepted operator impl25.1. Frozen Faucet 6572 r2; economic lifecycle integration, pending operator local acceptance. See `.agent/step10.26.0.md` and `docs/phase10_impl26_handoff.md`. No live mutations or repeated SCPROV1 registration/reverify. Faucet 6572 deployment accepted; combined DEV corrective 6572.1 pending.

---

# SCAVIUM Wallet Phase 10 — impl25 pending registration recovery (2026-12-14)

Base: full operator ZIP `scavium-wallet-impl24.1.1.implementado.zip`, SHA256 `a9c1601026dc853229625b130351a981855c6089e94704e6303368371db0af1a`. Faucet 6571 is DEV accepted but not TESTNET deployed at handoff. New explicit signed `reverify` only on pending *internal registration ID* after authenticated GET and per-owner encrypted durable intent, with read-only recovery and no replay. Route-scoped challenge 20s and registration/reverify 40s; all other timeouts unchanged. Original wallet registration journal and financial operations untouched. See `.agent/step10.25.0.md`, `docs/phase10_impl25_audit.md` and `docs/phase10_impl25_handoff.md`. Do not authorize live TESTNET reverify yet. Flutter analyze/tests require operator Windows execution; local SDK offline archive failed integrity/decompression.

---

# SCAVIUM Wallet Phase 10 — impl24.1 corrective (2026-12-12)

Canonical operator-applied source: `scavium-wallet-impl24.implementado.zip` (SHA256 `3fd75fa557d36ae189dd2752f63b136f2f56b82b239bdcb3cd7bfba339c1da94`).
Scope: **only** the two Flutter widget-test regressions caused by the new public catalog card, plus manifest reconciliation of operator-applied Dart formatting. There is no production Dart or backend change and no live TESTNET interaction.
Read `.agent/step10.24.1.md`, `docs/phase10_impl24_1_audit.md`, `docs/phase10_impl24_1_handoff.md`. Do not advance to impl25 until local Windows focused tests pass.

---

# SCAVIUM Wallet Phase 10 — impl24 candidate (2026-12-12)

Base: complete operator-applied impl23. Faucet 6569.2 catalog/owner API and confirmed TESTNET provisional policy. Scope: public token/campaign discovery, owner token and registration listing, metadata, invitations, allowlists, claim history, exact pending owner-mutation journal. Windows Desktop only; non-Windows and UI polish deferred. No live write or additional claim authorized. Verify on Windows with `tool/verify_phase10_impl24_contract.py`, `flutter analyze` and focused tests before acceptance. See `.agent/step10.24.0.md`, `docs/phase10_impl24_handoff.md`, `docs/phase10_impl24_audit.md`. This cut is NOT yet runtime-accepted.

---

# SCAVIUM Wallet Phase 10 — impl20 (2026-12-10)

Base: operator ZIP impl19, SHA256 `c614ea32399f34f43aa092528dab9c1f351ad5f2fb86130fbf0d71a49396a301`. Acceptance of impl19: 105/105 focused Flutter, mock deposit 1/1, 10/10 structural, 22/22 normalized delivery (15 exact, 7 EOL only). Faucet DEV 6564.1 and TESTNET functional binary 6564 as operator-reported. Impl20 integrates actual 6564 owner deposit policy and public campaign compatibility, read-only separate funding quotes, policy-bound deposit recovery and registration, optional default-on feature flag, and portable delivery verification. No on-chain funding broadcast in this cut; no live mutation authorized. See `.agent/step10.20.0.md`, `docs/phase10_impl20_handoff.md`, and `docs/phase10_impl20_audit.md`. Accept read-only TESTNET API results from Wallet before any separate operation authorization. Phase 10 remains open.

---

# SCAVIUM Wallet Phase 10 - impl16.3 (2026-12-09)

Base: ZIP completo impl16.2. Aceptacion real: SCTEST1 desplegado/aprobado/publicado; primera campana owner `sctest1-pilot-1` creada en Faucet TESTNET 6561 con HTTP 201 y consultada con HTTP 200, disabled. JSON administrativo devuelve `BudgetWei` numerico exacto 2000000000000000000, pero Wallet lo dejaba vacio en Edit por parser string-only. impl16.3 permite entero JSON exacto en VM Windows/Desktop y string decimal en cualquier plataforma, sin convertir double. Web sigue fail-closed para numeros > 2^53-1. No modifica Faucet, no actualiza la campana real. Ver `.agent/step10.16.3.md` y `docs/phase10_impl16_3_handoff.md`.

---

# SCAVIUM Wallet Phase 10 - impl16.2 (2026-12-08)

Base completa impl16.1 del operador. Correctivo de verificador Python por `dart format`; cero cambios al runtime Dart. Nueva evidencia real: GET /api/v1/wallet/campaigns alterna lista vacia y 503 `wallet_proof_unavailable`; diagnosticar interfaz/verificacion/consumo de challenge en Faucet con request IDs del handoff, sin reenviar pruebas ni modificar backend desde este chat. Ver `.agent/step10.16.2.md` y `docs/phase10_impl16_2_handoff.md`.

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


## Phase 10 impl17 — campaña financiera Faucet 6562.1

Se implementó panel financiero owner-scoped para campañas, parseo BigInt exacto, consulta GET firmada con nuevo challenge por operación, registro POST de depósitos confirmados preparado pero no habilitado, y UI que distingue crédito real, lógico, pendiente, consumido, global y disponible. Base Wallet impl16.3; Faucet DEV Impl26 6562.1 solo como referencia (TESTNET sigue 6561). Para habilitar consultas firmadas **después** del despliegue 6562, flag `FAUCET_FUNDING_API_6562_ENABLED=true`; no habilitar registro de depósitos, transferencias, activación ni claims hasta nueva autorización. Ver `docs/phase10_impl17_funding_panel_handoff.md` y `.agent/step10.17.0.md`.

## 2026-12-09 — Phase10 impl17.1 (read-only default)

After supervised Faucet 6562 deployment, a normal Wallet build must show the
signed funding **Refresh funding** action without any mandatory compile define.
`FAUCET_FUNDING_API_6562_ENABLED` is optional, default **true**. For a backend
that still runs Faucet 6561, explicitly build with
`--dart-define=FAUCET_FUNDING_API_6562_ENABLED=false` to hide the read-only
action. Merely opening the panel NEVER performs a signed request: only pressing
Refresh funding obtains a fresh one-use challenge. All funding deposits,
transfers, activation and claims stay disabled/not part of this acceptance.
`FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED` stays default **false**.

No Faucet source modifications. No live operations performed. Consult
`.agent/step10.17.1.md` and `docs/phase10_impl17_1_readonly_default_handoff.md`.

## Phase 10 impl18 — full-budget funding preparation (2026-12-09)

Base Wallet impl17.1, Faucet DEV 6563.1, TESTNET binary 6563 operator-confirmed. Offline v1.0 continuity between chats accepted: clean official initialization, original SHA256 checks, isolated Dart/Flutter analyses exit 0. impl18 shows exact cumulative-credit targets based on live quote and handles a committed POST 201 with missing post-commit snapshot without fake balances or replay. Default read on / real deposits off; no transfer, activation or claim. See `.agent/step10.18.0.md` and `docs/phase10_impl18_funding_preparation_handoff.md`. Pending real 6563 read and negative owner acceptance, then separately approved funding and distribution. On integrity discrepancy recheck large resources reasonably before replacement; never bypass SHA256 or use partial SDK.


## Phase 10 impl19 — safe claims and guided funding

Base: operator impl18 (restored documentation), Faucet DEV 6563.1 / TESTNET 6563 (operator evidence, not revalidated live). Explicit asset selection and reviewed claims; no implicit native fallback. Compact campaign list and finance detail, exact targets, owner balance reads, canonical deposit observation and persistent local recovery journal. No trusted destination/confirmation policy is supplied by 6563, so production transfer and registration remain locked even with the registration flag. No live operations. See `.agent/step10.19.0.md`, `docs/phase10_impl19_handoff.md`, `docs/phase10_impl19_audit.md` and `docs/phase10_impl19_faucet_handoff.md`.

## Phase 10 impl20 acceptance / impl21 candidate — guided funding

Operator Windows impl20: 26/26 delivery (19 exact + 7 EOL), 10/10
structural checks, 8/8 Python, Flutter Analyze clean and 123/123 focused
tests. TESTNET 6564: signed funding policy and separate ERC20/SCV quotes
accepted operationally; public SCTEST1/sctest1-pilot-1 compatibility
displayed campaign_disabled and disabled Review Faucet claim. The final
compatibility GET server-log correlation remains outstanding. No funds moved.
The exact operator impl20 ZIP is the new base.

impl21 adds a separately reviewed direct ERC20/SCV transfer candidate with
persistent signed hash before one broadcast, policy/shortfall checks before
and after signing, single RPC write gate and recovery linkage to the existing
deposit journal. It corrects literal escaped newline display. Transfer
broadcast defaults OFF in this candidate; no real opt-in authorized.
Both existing funding flags remain default true. The supplied SDK fragments
failed their size/hash checks in this session, so Dart/Flutter validation of
the new implementation is still required. Do not treat this as a closed
financial milestone or authorize TESTNET writes. See `.agent/step10.21.0.md`
and `docs/phase10_impl21_handoff.md`.

## Phase 10 impl21 acceptance / impl21.1 — optional default-on sender

Operator Windows impl21: Flutter Analyze clean, 140/140 focused tests,
17/17 sender tests with explicit true (mocks only), 8/8 Python EOL tests.
Presentation newline correction accepted; historical static check 13/14
and manifest 11/17 due to six Dart-format differences, previously audited.
Source of truth: operator `scavium-wallet-impl21.implementado.zip`,
SHA256 `0adde44c510965e9a2de0eecf638ba39b22634915096e8d7f3329bcac2c822b0`.
Preserve original impl21 manifest and historical verifier unchanged.

impl21.1 enables `FAUCET_FUNDING_TRANSFER_ENABLED` by default, with optional
false override. The existing funding read and deposit registration flags
remain true by default. No changes to the transaction signing, RPC, policy
validation, journal, deposit or claim logic. Testnet-only scope retained.
Separate operator approval remains required for each real transfer, credit,
activation and claim. None is authorized by this source change.

Use `.agent/step10.21.1.md`, `docs/phase10_impl21_1_handoff.md` and the new
verifier for this cut. The pinned SDK resources are incomplete here;
Dart/Flutter checks on this subiteration remain pending local validation.

## Phase 10 impl21.2 — funding panel regression correction

Operator impl21.1: structural 15/15, delivery 12/12 (9 exact, 3 EOL),
Python 5/5 + 8/8, Flutter Analyze clean, Faucet focused 140 passed and one
failed. Explicit transfer OFF: 23/23. The failure is an obsolete assertion
of the OFF-only presentation in campaign_funding_panel_test.dart, not a
reported sender failure. Base: `scavium-wallet-impl21.1.implementado.zip`
SHA256 `70761f95e20289265c8a74ca60e8aab12037c8cdef68d2c0a5df5d5fa93aa728`.

impl21.2 changes only that Dart test, plus delivery verification and
documentation. Both flag modes assert correct presentation, manual refresh,
no unverified quote, no send or registration without evidence, and zero
automatic HTTP requests/signatures on opening the panel. No production Dart
changes; all three flags retain default true. No real transfer, credit,
activation or claim authorized. See `.agent/step10.21.2.md` and
`docs/phase10_impl21_2_handoff.md`.

## Impl21.3 candidate
Exact-hash reconciliation (proposed Faucet 6566) implemented in candidate code. Base is accepted impl21.2. Pending SDK/runtime validation and definitive backend contract; no real funding operations. See `docs/phase10_impl21_3_handoff.md`.

## Impl21.3.1 — local regression correction
Applied base `scavium-wallet-impl21.3.implementado.zip`, SHA256 `3d464d9b9e4365c4d161910e16cce6aa845617fce61eb607058c6e8eebbf8b1f`.
Two reproduced failures: financial refresh test lacked a mock transfer journal,
and retained completed journal queue Futures crossed Flutter test async zones.
Both journal queues now release only their own completed tail; global in-process
serialization and active-hash exclusion remain. Explicit concurrent regression
test covers success, rejection, and subsequent reads. Operator's missing-comma
and mounted fixes retained. No financial API, sender, storage schema or
dependency changes. See `.agent/step10.21.3.1.md`. Faucet 6566 contract and
operational acceptance remain pending.

## Phase 10 impl22 — admission 6567
Base Wallet impl21.3.1 aceptada (161 tests focales, 48 override OFF). Según evidencia operativa del operador, Faucet 6566 completó financiación ERC-20 y SCV, conciliación y activación; primer claim quedó bloqueado por CAPTCHA. Faucet 6567 operativo con `captcha_or_wallet_proof` según handoff del operador. Nuevo cliente interpreta capacidad estricta, conserva CAPTCHA tradicional en Web y firma nativa sin CAPTCHA si permitido. Nuevo journal de intención/clave persistente; no altera los journals financieros. Aceptación real del primer reclamo ERC-20 pendiente de autorización independiente. Ver `.agent/step10.22.0.md`, `docs/phase10_impl22_audit.md`, `docs/phase10_impl22_handoff.md`.

## Phase 10 impl23 — claim recovery 6568.1

Authoritative applied base: `scavium-wallet-impl22.implementado.zip`, SHA256 `61f6b59df5dbe9403014d55e3ca6a3012b96d33e5baa4bdf4f0e9e57b40044d2`. Backend source: `scavium-netgen-phaseX.impl26.iter6568.1.implementado.zip`, SHA256 `f520812bec3cd9b33ca32578958076c43097a2754eae18707ceac1e8682d5acb`.

The first historical ERC20 payment was verified on-chain in R01/R02 by the operator. Faucet 6568.1 was deployed; historical financial reconciliation is not yet accepted. This cut replaces same-key POST recovery with GET by claim ID or original key and context. Journal v2 reads v1, verifies old digest on migration and retains nonterminal states, IDs, correlation and history. No production network calls during development. Real acceptance is strictly a read-only recovery of the original claim; no second claim, deposit, retransmission, activation or repair from Wallet. See `.agent/step10.23.0.md`, `docs/phase10_impl23_handoff.md` and `docs/phase10_impl23_audit.md`.

## Phase 10 impl24.1.1 — Windows owner tabs runtime regression

Base: operator-applied `scavium-wallet-impl24.1.implementado.zip` (SHA256
`0b09647b0da2bb73887860deb5d3cec705b29dfcff61d6df1746799f15d2bed8`).
The operator reported repeated Flutter runtime assertions: `TabController.length=3`
while the owner TabBar and TabBarView contain four entries, especially during
Windows resizing. This is a new impl24 regression, **not** an operator build
problem. The fix derives the controller length from the same immutable tab
labels used by TabBar, clamps restored indices, and bounds the scrollable owner
header so the tab content remains usable in shorter windows. No wallet mutation,
network, financial or storage logic changed.

The new widget test reproduces the failure before the fix and tests four tabs
across wide/narrow/short windows, with zero mocked network requests. Flutter
analysis and focal regressions ran using the SHA256-verified offline SDK.
Full Linux Faucet suite did not conclude in this environment, so Windows
runtime acceptance remains mandatory. See `.agent/step10.24.1.1.md`,
`docs/phase10_impl24_1_1_audit.md` and `docs/phase10_impl24_1_1_handoff.md`.
Do not continue live owner operations while debug assertions remain.

## Phase 10 impl26.2.1 — isolated bridge diagnostics
Wallet 26.2 build/deployment and isolated HTTPS origin accepted operationally by operator. Both hostnames saved; public sitekey matches. CAPTCHA still closes in 1–2 seconds. Narrow diagnostic delta only, no economic or policy change; see .agent/step10.26.2.1.md and docs/phase10_impl26_2_1_captcha_diagnostics.md.

## Phase 10 impl26.2.2 — Turnstile readiness remediation
Operator 26.2.1 browser diagnostics reproduced provider-ready-failed twice after script loaded. Correct vendor readiness handshake using documented named onload callback. No new economic acceptance or network policy changes. See .agent/step10.26.2.2.md and docs/phase10_impl26_2_2_captcha_readiness.md.

## Phase 10 impl26.2.3 — CAPTCHA focus return
Provider initialization reaches rendered on isolated 26.2.2; ordinary interaction still results in Wallet lock/cancellation. Correct bounded local focus handoff in parent and Flutter lifecycle guard only. Exact browser ordering and live completion remain pending. No Faucet changes. See .agent/step10.26.2.3.md and docs/phase10_impl26_2_3_captcha_focus.md.

## Phase 10 impl26.2.4 — public Faucet asset convenience
Operator Web 26.2.3 acceptance: real Turnstile success without DevTools, expected lock behavior on tab/screenshot transition, SCTEST1 confirmed payment reconciled R01/R02, cooldown, non-owner resource separation. Desktop owner funding and managed journal match prior 6573 evidence, SCPROV1 remains resume_required. 26.2.4 reuses local ERC-20 import across catalog, selected token, confirmed result and tracked contracts; exact display/owner() hints/copy. Offline focal validation 103 PASS / 1 browser-only skip, analyze clean. Faucet 6574 and CAPTCHA/security unchanged. No repeated financial operations. See .agent/step10.26.2.4.md and docs/phase10_impl26_2_4_asset_import.md; operator platform acceptance remains pending.

## Phase 10 impl26.2.5 — exact amounts and storage-preserving Web deployment
26.2.4 deployed with public SHA256 match and functional public import of SCTEST1/SCPROV1 in Web, owner separation, disabled/exhausted campaign protection. Desktop→Web 0.0123456789 SCV observed exact received; native confirmation previously truncated six decimals and displayed 0 fee. 26.2.5 adds full visible precision, subdued redundant zeroes, exact balance validation and ERC-20 review. Versioned Web entrypoints, legacy worker retirement (no storage cleanup, no forced reload), explicit no-store server policy and staged deploy with rollback. See .agent/step10.26.2.5.md and docs/phase10_impl26_2_5_stabilization.md. No live economic operations authorized; Faucet 6574 and CAPTCHA bridge bytes unchanged.

## Phase 10 impl26.2.5.1
Operator reported 26.2.5 manifest 29/29, contract PASS, analyzer clean, 110 focused tests passed / 1 skipped, Python PASS, Web build succeeded; Node absent on Windows. Post-build preparation rejected SDK's empty Wasm dry-run descriptor. Fix only preparation and its regression tests, no application rebuild needed. Do not deploy the unprepared archive. See .agent/step10.26.2.5.1.md.

## Phase 10 impl26.2.6 — RC3 owner isolation, exact amounts and portable Web deployment

Source of truth: complete operator Wallet 26.2.5.1 ZIP (SHA256 99c6ffaa102918e06190c29a6ac40607793e5bbba53e0dea83b43a4c562a4a72), Faucet 6574 unchanged (SHA256 69222ab71abd8561416ead050501cb98f9b4917ad872ead18801f7fa42a24e58). Owner contract 6572 r2 frozen. Operator deployment 26.2.5.1 and Web account persistence are historical PASS. 26.2.6 verifies the actual signing credential/address and context across awaits, rejects mismatched owner/campaign/managed chain from signed reads, hides owner resources while locked, completes exact whole/zero presentation and repairs LF release markers/diagnostic preflight. Offline focused VM/widget and deployment sandbox tests pass; actual owner Web, native review cancellation, Linux Desktop and Android acceptance remain operator gates. No live economic operation, no data reset, no Faucet deployment. See .agent/step10.26.2.6.md and docs/phase10_impl26_2_6_rc3_acceptance.md.

## Phase 10 impl26.2.7 — RC3 restore and fee preflight
Operator 26.2.6 ZIP SHA256 7d82b68787f68e066f56067073d9a587b6c70d5a01a0570c5b8ee1aef3858cc1. Wallet Web 26.2.6 deployed and external release/JS matched. Desktop A / Web B exact native and ERC-20 reviews observed; B retained three assets, no owner tokens/campaigns/registrations, A four campaigns and two owner tokens. Operator observed real 1.123 SCTEST1 transfer; no replay. Full balance SCV estimate exposed raw Besu error; missing restored PIN blocked owner Web. 26.2.7 corrects these Wallet failures, separates list and journal read diagnostics, preserves contract/backends. Live owner registration failure remains unclassified until real response evidence. See .agent/step10.26.2.7.md and docs/phase10_impl26_2_7_rc3_recovery.md.

## Phase 10 impl26.2.8 — RC3 verified Wallet navigation after PIN recovery
Authoritative applied 26.2.7 ZIP SHA256 5753a2f3a7175e5f4822ab4fec78c1bb1f89923b392df4c9fd0f1749b0d21e3b. Operator Web 26.2.7 deploy and external hash PASS; Chrome A matching backup recovery accepted new local PIN but post-unlock incorrectly displayed setup, then second restore was refused. Chrome B normal unlock and expected address/balance observed. Verify secure profile before navigating; repair only non-sensitive flags; correct PIN cannot unlock absent/unreadable profile; stale setup cannot replace existing wallet. Matching backup recovery persists both flags before PIN; no change to backup format, configured PIN, economic contract or Faucet. See .agent/step10.26.2.8.md and docs/phase10_impl26_2_8_rc3_navigation.md. Real owner Web registration remains unverified; RC3 not fully accepted.

## Phase 10 impl26.2.9 — RC3 owner contract discovery
Applied 26.2.8 ZIP SHA256 4ceea0ff204f05608def6915da574563cac66e16dce4c5fe1d14b3ccc752caab. Operator deployment and served hashes PASS; Web A recovered address, two owner tokens, two approved registrations, four campaigns; B address and assets preserved. My contracts local watchlist independent of signed Faucet results; now display both independently and permit explicit read-only RPC inspection and non-destructive local save. No changes to Faucet 6574, proof contract, backup/PIN, CAPTCHA or economic logic. Focal regression 67 PASS, final discovery 6 PASS, analyze clean. See .agent/step10.26.2.9.md and docs/phase10_impl26_2_9_rc3_contract_discovery.md. RC3 real discovery, journal, full-balance B and platform gates remain; no repeat of previously accepted transfers or registrations.


## Phase 10 impl26.3 — RC4 exact transfer review

Base 26.2.9 SHA256 921c16fc7fe178616a312d2900ba36aa97d1f88c7f84e333cb71d8c5896993e1. RC3 functional acceptance recorded from operator evidence; full-balance UX/negative and platform/integral gates carried into RC4. Shared exact native/ERC20 review and MAX, copy amounts, fresh revalidation before signing, single raw submission and uncertain hash, explicit local journal and signed catalog gating. No backend, PIN/backup or frozen 6572 r2 changes. Real RC4 approval remains pending. See .agent/step10.26.3.md and docs/phase10_impl26_3_rc4_transfer_review.md.


## Phase 10 impl26.3.1 — RC4 acceptance checkpoint

Complete operator 26.3 ZIP SHA256 4e2c010bd2de224079561f430f1d2b0805b1472b9ba1f27421d94eb32ee07c12. Real Web deploy/JS hashes verified by operator, Desktop copy and MAX review, Web A journal and catalog evidenced. Integral VM regression 486 PASS (1 Web-only skip), analysis clean. No app code or deployed artifact changes. Read-only dual RPC verifier for controlled TESTNET transfer pair. Remaining: Web B boundary, actual receipts, browser-only skip and Linux/Android runtime, formal RC4 acceptance. iOS deferred. See docs/phase10_impl26_3_1_rc4_acceptance.md.

## Phase 10 impl26.3.2 — RC4 acceptance consolidation

Authoritative 26.3.1 ZIP SHA256 5edc2bedac58820ab3c4400a481e14bc552f8f77654d16e676eb68c47523ad53; 6/6 exact, 12 receipt verifier mock tests PASS, fixtures PASS. Web operator confirms native/ERC20 MAX, exact gas/fee, full-balance rejection and real sends; Linux full runtime operator PASS, screenshots show onboarding/unlock/Home/Send. Actual receipt verifier transcript remains missing. Android release/device smoke and targeted Chrome test remain pending; iOS deferred. Documentation-only cut; no Web/Linux redeployment or repeat transfers. See docs/phase10_impl26_3_2_rc4_acceptance.md.

## Phase 10 impl26.3.3 — RC4 functional closure checkpoint

Authoritative 26.3.2 ZIP SHA256 9fd5896cc6205b50b7409cd95419e29340b7bb154163b25c23071a3a090f0386; manifest 4/4 (2 exact, 2 EOL). Operator final Android release APK 64.0 MB built successfully and installed/runtime accepted; Windows, Web, Linux previously accepted. Real native/ERC20 transfers confirmed functionally by operator. Chrome targeted test hung >30 minutes; no independent receipt verifier output. Functional RC4 complete; formal unconditional acceptance conditional on explicit deferral or residual evidence. No application, Gradle, deploy or Faucet changes. See docs/phase10_impl26_3_3_rc4_closure.md.

## Phase 10 impl26.4 — RC4 formally closed with accepted exceptions

Operator 26.3.3 SHA256 0e73cd3c366995ac7f1c79b088177c1a8feae2f23ee5e26778b657d3285c3458; 4/4 EXACT. Explicit deferral of browser-only blocked test and absent dual-RPC wallet receipt evidence accepted. RC4 CLOSED; iOS remains deferred. 26.4 release preparation implements pinned SDK, flat manifest/checksums, private MSIX build commands and local Linux packaging. No runtime, backend, chain or version change, no publication. Actual signed artifact acceptance and final distribution acta pending. See docs/phase10_impl26_4_release_readiness.md. Functional scope 100%; release-readiness gate count 4/5 = 80%, fifth partial; historical Faucet X.5 82% unchanged.

## Phase 10 impl26.4.1 — candidate report binding and delivery repair

Authoritative operator 26.4 uploaded ZIP SHA256 759343770e7fe5d4f3831bf8c3891bab969311d1bac1dfb745bea5faec49a048. Historical manifest 12/14 PASS, two Dart formatting differences independently compared against delivered bytes (no logic change); later commands were not executed. Keep historical manifest immutable. Bind actual staged APK/AAB/MSIX bytes to build reports with streamed SHA256 and exact length; sanitized reports and manifest schema 2 checked at assembly and verification. No workflow YAML, version, runtime, signing key or Faucet changes in this cut. RC4 closed with exceptions; candidate acceptance remains open. See docs/phase10_impl26_4_1_candidate_acceptance.md and .agent/step10.26.4.1.md.

## Phase 10 impl26.4.2 — Windows CI runner compatibility

Authoritative consolidated operator 26.4.1 ZIP SHA256 d6bb0480513c0e8d594a4c8497290ef67b5991dd3b03b8fd9d9ec111d6d9b6ce, operator main 6a03504. 26.4.1 manifest independently reproduced 9 EXACT + 2 EOL. GitHub run 50504510821 Android APK/AAB build/report/upload PASS; Windows C2338/STL1011 at VS18/MSVC14.52 local_auth_windows 1.0.11, before MSIX; final joint candidate not produced. Pin Windows runner windows-2022 and fail early before restoring certificate if newest discovered compatible C++/CMake installation is not VS17.x. Leave action references, signing, Flutter, lockfile, app, version, tag/manual semantics unchanged. Node20 metadata warnings reviewed and deferred migration; no runtime downgrade. See docs/phase10_impl26_4_2_windows_ci.md. No GitHub run or tag initiated here; candidate and signatures/target trust/Linux distribution acceptance remain pending. RC4 remains closed, functional 100%, 4/5 accepted release gates (80%).

## Phase 10 impl26.4.3 — CLOSED WITH EXCEPTIONS (controlled TESTNET)
Operator run 50507545628, commit c935f8b7ca2a10807c31420ef9a4ca4c7a1afb8d: Android/Windows build and flat candidate integrity PASS, downloaded ZIP matches; APK/AAB signatures and original Android certificate match. MSIX self-issued signer and timestamp present, SignTool trust FAIL, accepted expressly by operator attestation, not independent PFX/trust PASS. Linux packaging/8 tests/extraction/permissions PASS, headless launch cannot open display, prior runtime and operator launch confirmation accepted. Scoped 5/5 milestones = 100% with exceptions; no unconditional public release or Mainnet claim. See docs/phase10_impl26_4_3_closure.md for exact evidence and follow-up. Proposed 26.5 Linux CI/DEB nonblocking. No runtime, signing, tag, version or release changes.

## Phase 10 impl26.5 — complementary Linux distribution
Applied operator 26.4.3 ZIP SHA256 66911c07bc0fe8c0bc28ded810b76e57b20c8387195c8b72c8ef8d5aa10bd9f0; manifest 5 EXACT + 1 EOL. New Ubuntu 24.04 amd64 CI build, portable/DEB packer with validated extraction and per-file report hashes, schema 3 exact 12-file candidate; preserve prior schema 2 and Android/Windows signing jobs. Phase 10 remains closed with exceptions; new Linux CI/package acceptance pending. No new tag/version or publication. See docs/phase10_impl26_5_linux_distribution.md.

## Phase 10 impl26.5.1 — complementary distribution CLOSED
Operator 26.5 13/13 EXACT, 53/53 focused tests; manual CI run 50526299410 all five jobs PASS, candidate verified (12 files, 11 checksum entries), correct download ZIP SHA256 matches. Operator DEB install ok and portable extraction, both graphical Unlock screens in WSL; reported menu/sha checklist PASS. Mesa/EGL messages nonblocking for observed launch. 26.5 scoped acceptance 100%; Phase 10 remains closed with earlier exceptions. Native clean-host lifecycle and public signature/trust acceptance remain separate; no runtime/build/workflow change. See docs/phase10_impl26_5_1_distribution_closure.md.


## Coordinación documental 26.5.2 — entrada vigente
Leer obligatoriamente `docs/scavium_coordination_register.md` antes de seleccionar cualquier tarea. Registro revisión 1 compartido Wallet 26.5.2 / Faucet 6575; los procedimientos y restricciones de seguridad históricos se conservan. En caso de estados históricos incompatibles prevalece evidencia más reciente únicamente en el alcance acreditado; nunca convertir diferidos en PASS. IDs permanentes, etapas, dependencias, criterios de retorno y protocolo de continuidad allí definidos. No reabrir Phase 10, no repetir SCPROV1/SCTEST1, no tags/deploy/publicación/operaciones económicas por este corte. Verificar el incremental documental con `python -B tool/verify_delivery_26_5_2.py`. Antes de modificar runtime identificar ID y autorización, actualizar estado con evidencia y reconciliar contraparte antes de acta conjunta. Las tareas anteriores son historia, no nuevas órdenes de ejecución.
