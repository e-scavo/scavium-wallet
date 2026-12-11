#!/usr/bin/env python3
"""Read-only structural and delivery verification of Wallet Phase10 impl22."""
import argparse
import subprocess
import sys
from pathlib import Path
from verify_delivery_manifest import verify

ROOT = Path(__file__).resolve().parents[1]
P = ROOT / 'lib/features/faucet'

def source(path):
    return (P / path).read_text(encoding='utf-8')

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--check-delivery', action='store_true')
    parser.add_argument('--strict', action='store_true')
    args = parser.parse_args()
    prior = subprocess.run([sys.executable, '-B', str(ROOT / 'tool/verify_phase10_impl21_3_1_contract.py')]).returncode
    policy = source('domain/faucet_claim_admission.dart')
    model = source('domain/faucet_models.dart')
    client = source('data/faucet_client.dart')
    journal = source('data/faucet_claim_journal.dart')
    repo = source('application/faucet_repository.dart')
    screen = source('presentation/faucet_screen.dart')
    tests = (ROOT / 'test/features/faucet/faucet_claim_admission_test.dart').read_text(encoding='utf-8')
    checks = [
        ('prior structural contracts', prior == 0),
        ('strict capability and chain', all(x in policy for x in ("raw['version'] == '6567'", "raw['signed_api_enabled'] is bool", "raw['signed_api_requires_wallet_proof'] == true", "raw['browser_requests_must_use_captcha'] == true", "raw['platform_attested'] == false", 'chainId != expectedChain || !known || !proofEnabled'))),
        ('native mode only and Web CAPTCHA', '!isWeb && signedAvailable' in policy and 'if (!isWeb || captchaToken.trim().isEmpty)' in policy and 'kIsWeb' in client),
        ('explicit mode without CAPTCHA', "'admission_mode': admissionMode" in model and "admissionMode == 'wallet_proof'" in model and 'admissionMode: admissionMode' in model),
        ('proof and recheck before POST', repo.count('await _requireSignedAdmission()') >= 2 and repo.index('proofService.createProof') < repo.rindex('await _requireSignedAdmission()') < repo.index('return await client.submitClaim')),
        ('no signed auto retry or legacy sender', "request.admissionMode != 'wallet_proof'" in repo and 'Signed admission cannot use the legacy sender' in repo),
        ('durable barrier before POST', 'await storage.writeAndVerify' in journal and 'await storage.read(storageKey) != encoded' in journal and repo.index('journal!.reserve(') < repo.index('onPostStarted: ()')),
        ('recovery key and exact scope', 'pending?.key ?? FaucetClaimReview.newRequestKey()' in screen and 'pending.matches(intent)' in screen and 'digest == other.digest' in journal and '!previousUncertainty' in repo),
        ('no automatic claim on modal review', screen.index('showDialog<bool>') < screen.index('.read(faucetClaimControllerProvider.notifier)') and 'confirmed != true' in screen),
        ('safe response diagnostics and retry-after', 'Copy safe claim diagnostic' in screen and '_safeRequestId' in client and 'retry_after_seconds' in client and 'last_acknowledged' in journal),
        ('mock regressions', all(x in tests for x in ('native screen hides CAPTCHA', 'policy revoked after signing', 'uncertainty survives remount', 'challenge 429', 'malformed accepted identity', 'proof rejected once'))),
    ]
    for name, ok in checks:
        print(f"{'PASS' if ok else 'FAIL'}: {name}")
    print(f'impl22 static checks: {sum(ok for _, ok in checks)}/{len(checks)}')
    failures = int(not all(ok for _, ok in checks))
    if args.check_delivery:
        print('--- incremental delivery ---')
        failures |= verify(ROOT, ROOT / 'docs/phase10_impl22_delivery_manifest.json', args.strict)
        print('--- retained financial and historical contracts ---')
        failures |= verify(ROOT, ROOT / 'docs/phase10_impl22_retained_manifest.json', args.strict)
    return int(bool(failures))

if __name__ == '__main__':
    raise SystemExit(main())
