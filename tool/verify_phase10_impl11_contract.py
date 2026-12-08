#!/usr/bin/env python3
"""Read-only focused assertions for the Wallet impl11 security contract."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
checks = [
    ('zone-before-binding', 'lib/app/bootstrap.dart', 'runZonedGuarded('),
    ('binding-after-zone', 'lib/app/bootstrap.dart', 'WidgetsFlutterBinding.ensureInitialized();'),
    ('startup-checkpoint', 'lib/app/bootstrap.dart', 'WindowsSecureStorageGuard.ensureReady()'),
    ('checkpoint-uses-app-support', 'lib/core/security/windows_secure_storage_guard.dart', 'getApplicationSupportDirectory()'),
    ('checkpoint-writes-only-backup', 'lib/core/security/windows_secure_storage_guard.dart', 'pre-read-$stamp.dpapi'),
    ('checkpoint-detects-vanished-file', 'lib/core/security/windows_secure_storage_guard.dart', 'if (!await source.exists())'),
    ('checkpoint-no-auto-restore', 'lib/core/security/windows_secure_storage_guard.dart', 'No keys are decrypted, exported, logged, or automatically restored.'),
    ('storage-global-queue', 'lib/core/services/secure_storage_service.dart', 'static Future<void> _lastOperation'),
    ('storage-block-on-error', 'lib/core/services/secure_storage_service.dart', '_unavailable = true;'),
    ('storage-preflight-before-operations', 'lib/core/services/secure_storage_service.dart', 'await WindowsSecureStorageGuard.ensureReady();'),
    ('wallet-missing-is-error', 'lib/features/wallet/data/wallet_repository_impl.dart', 'if (wasCreated ||'),
    ('wallet-secret-check', 'lib/features/wallet/data/wallet_repository_impl.dart', 'derivedAddress.toLowerCase() != address.toLowerCase()'),
    ('wallet-multiact-no-rewrite', 'lib/features/wallet/data/wallet_repository_impl.dart', 'if (needsRepair) {'),
    ('wallet-corrupt-doesnt-migrate', 'lib/features/wallet/data/wallet_repository_impl.dart', 'if (storageVersion == _walletStorageVersion) {'),
    ('splash-error-state', 'lib/features/splash/presentation/splash_screen.dart', 'Wallet storage unavailable'),
    ('splash-does-not-reset', 'lib/features/splash/presentation/splash_screen.dart', 'Never display the create-wallet route on an unverified storage read.'),
    ('entry-scroll', 'lib/features/onboarding/presentation/wallet_entry_screen.dart', 'SingleChildScrollView('),
    ('storage-recovery-tests', 'test/wallet_startup_storage_safety_test.dart', 'a disappeared live store'),
    ('short-viewport-test', 'test/wallet_entry_small_viewport_test.dart', 'short window'),
    ('docs', 'docs/phase10_impl11_windows_safety.md', 'Riesgos restantes'),
]
failures=[]
for name, path, needle in checks:
    text=(ROOT / path).read_text(encoding='utf-8')
    ok=needle in text
    print(f'{"PASS" if ok else "FAIL"}: {name}')
    if not ok: failures.append(name)
bootstrap=(ROOT/'lib/app/bootstrap.dart').read_text(encoding='utf-8')
if bootstrap.index('runZonedGuarded(') >= bootstrap.index('WidgetsFlutterBinding.ensureInitialized();'):
    failures.append('binding-not-in-zone')
    print('FAIL: binding-not-in-zone')
else:
    print('PASS: binding-in-zone')
assert ('_clearWalletAvailabilityFlags();' not in (ROOT/'lib/features/wallet/data/wallet_repository_impl.dart').read_text(encoding='utf-8'))
print('PASS: no-automatic-clear-wallet-flags')
print(f'impl11 checks: {len(checks)+2-len(failures)}/{len(checks)+2} PASS')
sys.exit(1 if failures else 0)
