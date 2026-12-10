# SCAVIUM Wallet — Phase 10 impl21.1

## Scope and base

Base `scavium-wallet-impl21.implementado.zip`:
`0adde44c510965e9a2de0eecf638ba39b22634915096e8d7f3329bcac2c822b0`.
Operator evidence: 140/140 focused tests, 17/17 sender opt-in mock tests,
Flutter Analyze clean, Python 8/8, newline display accepted. The six
format-different Dart files are inherited from the operator's accepted
snapshot, not re-created from the original candidate. The historical
manifest and verifier are preserved; this cut has its own manifest.

## Build switches

- `FAUCET_FUNDING_API_6562_ENABLED=true` by default.
- `FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED=true` by default.
- `FAUCET_FUNDING_TRANSFER_ENABLED=true` by default (new in 21.1).
- Each switch is optional and may be explicitly set false.
- Guided broadcast remains restricted to Testnet chain 1987374788.
- Default availability is not a spending authorization. Real transfer,
  registration, activation and claim each need separate approval.

This change does not alter sender signing, policy/shortfall refresh,
nonce/account checks, RPC write, journal persistence, deposit handling or
claim handling. The UI message for the false override no longer calls the
restriction "pending acceptance".

## Acceptance (Windows)

```powershell
python tool/verify_phase10_impl21_1_contract.py --check-delivery
python test/features/faucet/test_verify_impl21_1_structure.py
python test/features/faucet/test_verify_delivery_manifest.py
flutter analyze
flutter test test/features/faucet
flutter test --dart-define=FAUCET_FUNDING_TRANSFER_ENABLED=false test/features/faucet/faucet_funding_transfer_test.dart test/features/faucet/faucet_policy_6564_integration_test.dart
```

The default test run exercises mock sender writes; the explicit false
override verifies the disabled RPC path. New widget assertions check the
review button without tapping it. No real RPC writes are required.
Expected focused default count: 141, subject to actual execution.

Normal `flutter run -d windows` needs no flag. On a valid current Testnet
funding quote the review button should be enabled. Do not click Authorize
and send once, register a deposit, activate a campaign or claim until
separately approved. An expired quote or mismatched policy must not send.

## Validation boundary

The official SDK fragments failed SHA256/size checks in this session.
Dart Format, Dart/Flutter Analyze and Flutter tests on impl21.1 remain
unexecuted here. No alternative SDK or partial extraction was used.
No changes to Faucet or real funds were made.
