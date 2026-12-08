# SCAVIUM Wallet — Phase 10 impl10.1 correction and incident follow-up

## Exact base and scope

- **Base**: complete operator-provided `scavium-wallet-10.impl10.zip` (SHA256 `f31a4352431687d141bd456cce76fb94369260fd147be2725f8ad1e2289a4900`).
- **Reason**: `flutter analyze` reported three `const_eval_property_access` errors in `lib/features/faucet/data/tracked_contract_repository.dart` at lines 63, 79 and 105.
- **Fix**: replace optional `int chainId = AppConfig.current.chainId` with `int? chainId` and resolve `chainId ?? AppConfig.current.chainId` at call time in `listFor`, `saveInspection`, and `remove`. No chain identifier is hard-coded into the repository. Explicit chain IDs still override the default.
- **Delivery repair**: the operator's full ZIP has 519 files. Applying the previously delivered impl10 partial ZIP to impl9 would have yielded 522 files. The absent files are the watchlist test, the static verifier and a historical `.log`. This increment restores the test and verifier; it does not restore the historical `.log` because no runtime behavior depends on it. Other files may have been reformatted by local tooling; they are not replaced in this patch.
- **Security and interface**: no edits to private-key handling, secure storage, bootstrap, Faucet backend, EVM contracts, token transfer or live network state. The MSIX development certificate remains untouched, per agreement.

## Validation performed here

- Original full impl10 ZIP CRC: PASS.
- 29/29 **source-level** structural checks using `python tool/verify_phase10_impl10_contract.py`: PASS.
- Checked that the three problematic optional defaults no longer exist and all three operations resolve their default at runtime.
- The full base and patch were compared file-by-file, with patch contents verified against a SHA256 manifest.
- **Not performed**: `flutter analyze`, compilation, widget/unit tests or Windows runtime tests. The Flutter/Dart SDK is not installed in the authoring environment.

## Operator's next commands (PowerShell, from Wallet root)

```powershell
flutter analyze
flutter test test/features/faucet/tracked_contract_repository_test.dart
flutter test test/features/faucet/owner_erc20_preflight_test.dart
flutter test test/features/faucet/faucet_owner_integration_test.dart
python tool/verify_phase10_impl10_contract.py
```

Full test suite deferred. Do not mark the corrected code accepted until `flutter analyze` is clean and the focused tests pass.

## Windows startup/storage incidents — separate, pending investigation

The operator reported **on impl8/impl9**, not specifically caused by impl10:

1. `Zone mismatch`: `WidgetsFlutterBinding.ensureInitialized()` executes outside a `runZonedGuarded` whose inner callback calls `runApp` (`lib/app/bootstrap.dart`). This is consistent with the Flutter assertion. Requires a separate app-bootstrap correction and focused startup check; not altered here.
2. `RenderFlex overflowed by 25 pixels` at `lib/features/onboarding/presentation/wallet_entry_screen.dart`. Requires a responsive layout fix, deferred by operator.
3. `CryptUnprotectData()` failed for `flutter_secure_storage.dat` in the Windows roaming user profile; the plugin logs **“Delete corrupt file”**. This indicates the encrypted storage could not be decrypted under the current Windows DPAPI context. It is not proof of a race condition. Possible explanations to investigate include a changed user profile, DPAPI/key context, migration, tampering/corruption or package behavior. This symptom is **data-loss sensitive**, and it may explain a Wallet appearing empty on restart.

**Until investigated**: do not delete, reset, overwrite or repeatedly retry the original secure-storage file as a debugging technique; make an offline backup of the affected app-data folder before further experiments, preserve recovery phrases securely, and avoid using the unstable installation for funded wallets. Do not send seed phrases, private keys or decrypted secrets in logs. No Windows storage data was accessed or changed in this implementation.

## Next step

Treat impl10.1 as a corrective subiteration, **not** a new functional milestone (impl11). After the operator's local validation, resume the larger owner workflow / reviewed ERC-20 deployment and coordinate public provisional listing independently in Faucet 6559+.
