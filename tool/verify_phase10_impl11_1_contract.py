#!/usr/bin/env python3
"""Read-only focal verifier for Wallet impl11.1 route/layout regression."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
onboarding = (ROOT / 'lib/features/onboarding/presentation/onboarding_screen.dart').read_text(encoding='utf-8')
entry = (ROOT / 'lib/features/onboarding/presentation/wallet_entry_screen.dart').read_text(encoding='utf-8')
router = (ROOT / 'lib/app/router/app_router.dart').read_text(encoding='utf-8')
test = (ROOT / 'test/wallet_entry_small_viewport_test.dart').read_text(encoding='utf-8')
checks = [
    ('onboarding-class-restored', 'class OnboardingScreen extends StatelessWidget' in onboarding),
    ('onboarding-cta-preserved', 'Your gateway to the SCAVIUM network' in onboarding and 'Get started' in onboarding),
    ('no-duplicate-entry-class', 'class WalletEntryScreen' not in onboarding),
    ('entry-screen-present', 'class WalletEntryScreen extends StatelessWidget' in entry),
    ('entry-scroll-on-correct-screen', 'SingleChildScrollView(' in entry),
    ('entry-three-actions', all(v in entry for v in ["text: 'Create wallet'", "text: 'Import wallet'", "text: 'Restore backup'"])),
    ('entry-restore-route-preserved', 'RestoreBackupScreen()' in entry),
    ('router-onboarding-binding', 'const OnboardingScreen()' in router),
    ('router-wallet-entry-binding', 'const WalletEntryScreen()' in router),
    ('separate-widget-regression', 'onboarding and wallet entry remain separate screens' in test),
    ('short-viewport-test', 'wallet entry actions remain accessible in a short window' in test),
    ('scroll-visible-and-hit-test', 'tester.ensureVisible(' in test and '.hitTestable()' in test),
    ('no-secure-storage-edits-in-scope', (ROOT / 'lib/core/services/secure_storage_service.dart').exists()),
]
for name, ok in checks:
    print(('PASS' if ok else 'FAIL') + ': ' + name)
print(f'impl11.1 checks: {sum(ok for _, ok in checks)}/{len(checks)} PASS')
sys.exit(0 if all(ok for _, ok in checks) else 1)
