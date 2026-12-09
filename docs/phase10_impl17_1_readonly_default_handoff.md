# SCAVIUM Wallet Phase 10 — impl17.1 (optional funding read-only flag)

## Baseline and intent

Apply this **partial, cumulative** patch on top of the full Wallet impl17.
Faucet DEV implementation 26 cut 6562.1 is the read-only contract reference;
Faucet TESTNET was still 6561 at the time of this patch. Wallet and Faucet
repositories are independent.

## Behavior

- `FAUCET_FUNDING_API_6562_ENABLED` is now **optional**, defaults to `true`
  (`bool.fromEnvironment`).
- Normal startup uses `flutter run -d windows` or a normal production build.
  The user sees the **Refresh funding** signed read-only action.
- To target a Faucet that does **not** have 6562 funding endpoints, set
  `--dart-define=FAUCET_FUNDING_API_6562_ENABLED=false` explicitly. This
  disables only the funding read-only action.
- Expanding a panel never requests a challenge or network funding snapshot
  on its own. The user must press Refresh funding; a new one-use proof is
  signed for the consultation.
- A 404 or unavailable endpoint is not considered proof of deletion, nor is
  missing data displayed as zero funding.
- `FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED` is still **false by default**.
  No automatic transfer, signed deposit accreditation, campaign enabling or
  claim changes are introduced.

## Safety and verification

The patch changes only a compile-time default and UI/testing documentation.
No RPC, Faucet service, contract or wallet secret logic changes. The previous
funding API request/response and owner proof paths are unmodified. Tests cover
default active read-only action and absence of enabled deposit registration.
Faucet 6562 must actually be deployed and migrations 112/113 verified before
real signed funding acceptance is attempted.

### Focused checks on Windows

```powershell
flutter analyze
flutter test test/features/faucet/campaign_funding_panel_test.dart test/features/faucet/faucet_campaign_funding_test.dart
flutter test test/features/faucet/faucet_owner_integration_test.dart
python tool/verify_phase10_impl17_contract.py
python tool/verify_phase10_impl17_1_contract.py
```

## Operational status

This patch does not deploy Faucet 6562.1 and does not authorize depositing ERC20
or native SCV, enabling `sctest1-pilot-1`, or running a real claim. Actual
acceptance remains pending independent server deployment and Windows tests.
