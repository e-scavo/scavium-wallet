#!/usr/bin/env python3
"""Read-only structural guards and delivery integrity; not a substitute for tests."""
import argparse
import subprocess
import sys
from pathlib import Path
from verify_delivery_manifest import verify

ROOT = Path(__file__).resolve().parents[1]
P = ROOT / 'lib/features/faucet'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check-delivery', action='store_true')
    parser.add_argument('--strict', action='store_true')
    args = parser.parse_args()
    prior = subprocess.run([sys.executable, '-B', str(ROOT / 'tool/verify_phase10_impl21_3_1_contract.py')]).returncode
    def read(path):
        return (P / path).read_text(encoding='utf-8')
    policy = read('domain/faucet_claim_admission.dart')
    model = read('domain/faucet_models.dart')
    client = read('data/faucet_client.dart')
    journal = read('data/faucet_claim_journal.dart')
    repo = read('application/faucet_repository.dart')
    scope = read('domain/faucet_claim_recovery.dart')
    screen = read('presentation/faucet_screen.dart')
    dialog = read('presentation/faucet_legacy_claim_recovery_dialog.dart')
    get = client.split('Future<FaucetClaimResponse> recoverClaim(', 1)[1].split('Future<', 1)[0]
    recovery = repo.split('Future<FaucetClaimResponse> recoverExisting(', 1)[1]
    tests = '\n'.join((ROOT / 'test/features/faucet' / name).read_text(encoding='utf-8') for name in ('faucet_claim_admission_test.dart', 'faucet_claim_recovery_test.dart'))
    checks = [
        ('retained funding and campaign structural contracts', prior == 0),
        ('strict 6567 admission and native/Web split', all(x in policy for x in ("raw['version'] == '6567'", "raw['signed_api_enabled'] is bool", "raw['signed_api_requires_wallet_proof'] == true", "raw['browser_requests_must_use_captcha'] == true", "raw['platform_attested'] == false", 'chainId != expectedChain || !known || !proofEnabled', '!isWeb && signedAvailable', 'if (!isWeb || captchaToken.trim().isEmpty)')) and 'kIsWeb' in client),
        ('signed admission and proof before POST', "'admission_mode': admissionMode" in model and 'Signed admission cannot use the legacy sender' in repo and repo.count('await _requireSignedAdmission()') >= 2 and repo.index('proofService.createProof') < repo.rindex('await _requireSignedAdmission()') < repo.index('return await client.submitClaim')),
        ('new claim requires reviewed durable intent; replay forbidden', 'if (recover ||' in repo and 'intent.requireRequest(request)' in repo and repo.index('await journal.requireNewIntent(intent)') < repo.index('await journal.reserve(intent, recover: false)') < repo.index('onPostStarted: ()') and 'Recovery must be read-only.' in journal and 'await storage.writeAndVerify' in journal),
        ('exact GET by ID or original scoped key', all(x in get for x in ("http.Request('GET', uri)", "_uri('/api/v1/claim/$claimId')", "_uri('/api/v1/claim-result')", "'address': scope.address", "'token_id': scope.tokenId", "'campaign_id': scope.campaignId", "'Idempotency-Key': key", "'X-Claim-Invitation-Code': scope.invitation!", 'claimId != null', '..followRedirects = false')) and not any(x in get for x in ('submitClaim(', '_postJson(', 'createChallenge('))),
        ('lookup independent of admission and signing', all(x in recovery for x in ('client.claimChainId()', 'original.requireCurrent', 'assertCurrent()', 'claimId: saved.claimId', 'key: saved.key', 'journal.reconcile')) and not any(x in recovery for x in ('.claim(', 'proofService', 'claimAdmission', 'submitClaim('))),
        ('strict amount, recipient, token, campaign, ID and hash', all(x in scope for x in ('response.amountWei != amountWei', 'response.walletAddress.toLowerCase()', 'response.tokenId != tokenId', 'response.tokenType != tokenType', "(response.campaignId ?? '') != campaignId", 'knownId', 'knownHash', "{'sent', 'confirmed'}")) and "body['amount_wei'] is! String" in get),
        ('v1 migration verified and v2 scope persisted', all(x in journal for x in ("'faucet_claim_intent_v1'", 'withScope(', '_digestVerified', 'scope_digest', 'request_ids', 'last_acknowledged', 'history', 'await storage.read(storageKey) != encoded', 'contains(data[\'version\'])')) and 'Verify saved context and look up result' in dialog),
        ('503 committed durable ID', 'claim_committed' in client and 'recovery_required' in client and 'claim_committed' in journal and 'recordFailure(intent, error!' in repo),
        ('nonterminal/uncertain operations stay protected', "status == 'confirmed' || status == 'rejected'" in scope and 'terminalRecoveryClaim' in journal and 'A saved claim key cannot be submitted again.' in journal and 'if (await _read() != null' in journal),
        ('user consent and separate read-only UI', 'confirmed != true' in screen and 'showDialog<bool>' in screen and 'Recover saved claim (read-only)' in screen and 'Last saved Faucet result' in screen and 'Confirm same-key recovery' not in screen and 'Copy safe claim diagnostic' in screen),
        ('financial acceptance explicitly separate', "'financial_reconciliation_verified': false" in journal and 'Financial reconciliation' in screen),
        ('mock regression coverage present', all(x in tests for x in ('uncertainty survives remount', 'legacy pending migration verifies digest', 'failed migration storage blocks GET', 'read-only reconcile serialized', 'archived key cannot create a new POST', 'recovery works without selection or eligible admission', 'timeout and network failures never retry'))),
    ]
    for name, ok in checks:
        print(f"{'PASS' if ok else 'FAIL'}: {name}")
    print(f'impl23 static checks: {sum(ok for _, ok in checks)}/{len(checks)}')
    failures = int(not all(ok for _, ok in checks))
    if args.check_delivery:
        print('--- incremental delivery ---')
        failures |= verify(ROOT, ROOT / 'docs/phase10_impl23_delivery_manifest.json', args.strict)
        print('--- retained baseline ---')
        failures |= verify(ROOT, ROOT / 'docs/phase10_impl23_retained_manifest.json', args.strict)
    return int(bool(failures))


if __name__ == '__main__':
    raise SystemExit(main())
