# Validation Commands — SCAVIUM Wallet

## IMPORTANT

All commands are executed manually by the user.

The agent MUST NOT execute any commands.

---

## Analyze

```bash
fvm flutter analyze
```

---

## Scoped Test

```bash
fvm flutter test test/settings_screen_test.dart test/theme_mode_selector_test.dart test/theme_mode_preference_test.dart
```

---

## Optional Format

```bash
dart format lib/features/settings/presentation/settings_screen.dart lib/features/settings/presentation/widgets/settings_section_card.dart lib/features/settings/presentation/widgets/theme_mode_selector.dart lib/app/theme/theme_mode_preference.dart test/settings_screen_test.dart test/theme_mode_selector_test.dart test/theme_mode_preference_test.dart
```

---

## Full Test (only at phase closure)

```bash
fvm flutter test
```

---

## Fallback

```bash
fvm flutter test test/settings_screen_test.dart
fvm flutter test test/theme_mode_selector_test.dart
fvm flutter test test/theme_mode_preference_test.dart
```

---

## Git — Accumulative Phase Branch

```bash
git checkout main
git pull
git checkout -b phase-9.6-settings-about-ux-alignment

git status
git add <modified-files>
git commit -m "Phase 9.6 settings and about UX alignment"

git checkout main
git pull
git merge phase-9.6-settings-about-ux-alignment
git branch -d phase-9.6-settings-about-ux-alignment
```

---

## Phase 10 impl6 — Owner Faucet focused validation (manual)

```bash
flutter analyze
flutter test test/features/faucet/faucet_owner_integration_test.dart
flutter test test/features/faucet/ test/app_route_category_test.dart
python3 tool/verify_phase10_impl6_contract.py --faucet-root ../scavium-netgen
```

The full test suite is deferred unless agreed. No Testnet writes, deployments or administrative operations are authorized by these commands. The old Phase 9 examples above remain historical and are not the current work target; read `.agent/current.md`.


---

## Phase 10 impl8 — Focused validation, manual operator commands

```bash
flutter analyze
flutter test test/app_theme_tokens_test.dart
flutter test test/features/faucet/faucet_owner_integration_test.dart
flutter test test/features/faucet/ test/app_route_category_test.dart
```

No general suite or Testnet write is requested by this incremental.

---

## Phase 10 impl9 — Focused manual validation

```powershell
flutter analyze
flutter test test/features/faucet/owner_erc20_preflight_test.dart
flutter test test/features/faucet/faucet_owner_integration_test.dart
flutter test test/features/faucet/ test/app_route_category_test.dart
python tool/verify_phase10_impl9_contract.py
```

Optional `--faucet-root ../scavium-netgen` for an independent read-only cross-contract check. The legacy Phase 9 examples above are historical; this section is the current focused target. Avoid a full suite or Testnet write unless separately agreed.

---

## Phase 10 impl10 — Contract watchlist and Faucet handoff (operator)

```powershell
flutter analyze
flutter test test/features/faucet/tracked_contract_repository_test.dart
flutter test test/features/faucet/owner_erc20_preflight_test.dart
flutter test test/features/faucet/faucet_owner_integration_test.dart
flutter test test/app_route_category_test.dart
python tool/verify_phase10_impl10_contract.py
```

These are focused validation commands only. Do not execute live registrations,
contract deploys, token transfers or campaigns without separate authorization.
The tracked-contract watchlist performs only RPC reads and local writes.

---

## Phase 10 impl11 — Windows startup/secure-storage (focused, manual)

```powershell
flutter analyze
flutter test test/wallet_startup_storage_safety_test.dart
flutter test test/wallet_entry_small_viewport_test.dart
flutter test test/accounts_screen_test.dart test/backup_recovery_warning_test.dart
python tool/verify_phase10_impl11_contract.py
```

No reset, DPAPI file deletion, live funds, remote Faucet writes, or full suite required.

## Phase 10 impl11.1 — Correctivo de rutas y viewport (focal)

```powershell
flutter analyze
flutter test test/wallet_entry_small_viewport_test.dart
flutter test test/wallet_startup_storage_safety_test.dart
flutter test test/app_route_category_test.dart
python tool/verify_phase10_impl11_contract.py
python tool/verify_phase10_impl11_1_contract.py
```

La prueba completa sigue diferida. No borrar ni recrear almacenamiento seguro por errores del frontend.

---

## Phase 10 impl13 — Targeted validation (operator only)

```powershell
flutter analyze
flutter test test/features/contracts/contract_deployment_repository_test.dart test/features/contracts/contract_deployment_intent_test.dart test/features/contracts/erc20_deployment_artifact_test.dart
python -m unittest discover -s test/features/contracts -p "test_*.py" -v
python tool/verify_phase10_impl12_contract.py
python tool/verify_phase10_impl12_1_contract.py
python tool/verify_phase10_impl13_contract.py
```

Optional: with trusted `solc` 0.8.30, verify the reproducible artifact as documented in `docs/phase10_impl13_deployment_recovery.md`. No Testnet transaction, account reset, or broad dependency upgrade is part of these commands.


---

## Phase 10 impl13.1 — Verifier-only correction (focused)

```powershell
python tool/verify_phase10_impl13_contract.py
python tool/verify_phase10_impl13_1_contract.py
python -m unittest discover -s test/features/contracts -p "test_*.py" -v
```

Flutter code was not changed; existing successful `flutter analyze` and
focused Flutter tests on impl13 remain applicable. No chain writes.

---

## Phase 10 impl14 — CREATE receipt and fixed-supply acceptance (focused)

```powershell
flutter analyze
flutter test test/features/contracts/contract_deployment_acceptance_test.dart test/features/contracts/contract_deployment_intent_test.dart test/features/contracts/contract_deployment_repository_test.dart
flutter test test/features/contracts/erc20_deployment_artifact_test.dart
python tool/verify_phase10_impl12_contract.py
python tool/verify_phase10_impl12_1_contract.py
python tool/verify_phase10_impl13_contract.py
python tool/verify_phase10_impl13_1_contract.py
python tool/verify_phase10_impl14_contract.py
python -m unittest discover -s test/features/contracts -p "test_*.py" -v
```

All commands are read-only/offline. Do not send a real Testnet CREATE or register a token without separate explicit authorization. A completed `flutter analyze` and focus tests do not prove a trusted solc compilation or Windows persistence acceptance.
