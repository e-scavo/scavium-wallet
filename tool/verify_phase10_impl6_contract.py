#!/usr/bin/env python3
"""Offline, focused static cross-contract check (NOT Flutter compilation or E2E).

Usage: python3 tool/verify_phase10_impl6_contract.py [--faucet-root ../scavium-netgen]
"""
from pathlib import Path
import argparse
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
checks = []

def check(label, condition):
    checks.append((label, bool(condition)))
    print(('PASS' if condition else 'FAIL') + ': ' + label)

def text(path):
    return (ROOT / path).read_text(encoding='utf-8')

p = argparse.ArgumentParser()
p.add_argument('--faucet-root', type=Path)
args = p.parse_args()

client = text('lib/features/faucet/data/faucet_client.dart')
repo = text('lib/features/faucet/application/faucet_owner_repository.dart')
models = text('lib/features/faucet/domain/faucet_owner_models.dart')
ui = text('lib/features/faucet/presentation/faucet_owner_screen.dart')
router = text('lib/app/router/app_router.dart')
route_names = text('lib/app/router/route_names.dart')
claim = text('lib/features/faucet/application/faucet_repository.dart')

for route in ['/api/v1/wallet/tokens/register', '/api/v1/wallet/campaigns',
              '/api/v1/wallet/campaigns/$id/disable']:
    check('wallet client route '+route, route in client)
for field in ['owner_address', 'wallet_challenge_id', 'wallet_signature',
              'token_id', 'amount_wei', 'daily_budget_wei', 'budget_wei',
              'expected_updated_at', 'request_key']:
    check('wallet wire field '+field, "'"+field+"'" in models or "'"+field+"'" in client)
check('no admin auth in new owner client', '/api/v1/admin' not in client and '/api/v1/admin' not in repo)
check('no legacy owner fallback', 'claimLegacy' not in repo and 'submitClaim(' not in repo)
check('fresh proof call in repository', repo.count('proofService.createProof(') >= 5)
check('no owner mutation auto-retry', 'retry' not in repo.lower())
check('sensitive GET client errors sanitized', "throw const FaucetNetworkError('Faucet network error')" in client)
check('no precision-unsafe big.Int conversion', 'value is String && validOwnerWei(value)' in models)
check('owner route wired into protected route table', 'RouteNames.faucetOwner' in router and "faucetOwner = '/faucet/owner'" in route_names)
check('Dashboard owner quick action', 'RouteNames.faucetOwner' in text('lib/features/home/presentation/home_screen.dart'))
check('existing claim proof preserved', 'FaucetClaimResponse' in claim and '_claimWithProof' in claim)
check('operator review message', ('subject to Faucet approval' in ui or
                                  'may hold registrations' in ui) and
      'does not guarantee public distribution or curation' in ui)
check('owner registration tests present', 'repo.registerToken(' in text('test/features/faucet/faucet_owner_integration_test.dart'))

if args.faucet_root:
    handler_path = args.faucet_root / 'cmd/scavium-faucet/internal/httpapi/handler.go'
    domain_path = args.faucet_root / 'cmd/scavium-faucet/internal/domain/models.go'
    admin_path = args.faucet_root / 'cmd/scavium-faucet/internal/admin/admin.go'
    if not all(p.is_file() for p in (handler_path, domain_path, admin_path)):
        print('ERROR: expected Faucet source files missing', file=sys.stderr)
        sys.exit(2)
    handler = handler_path.read_text(encoding='utf-8')
    domain = domain_path.read_text(encoding='utf-8')
    admin = admin_path.read_text(encoding='utf-8')
    for route in ['"/api/v1/wallet/tokens/register"', '"/api/v1/wallet/campaigns"',
                  '"/api/v1/wallet/campaigns/"']:
        check('Faucet 6558 serves '+route, route in handler)
    for name in ['handleWalletTokenRegistration(', 'handleWalletOwnerCampaigns(',
                 'handleWalletOwnerCampaignDispatch(']:
        check('Faucet handler '+name, ('func '+name) in handler)
    for wire in ['owner_address', 'wallet_challenge_id', 'wallet_signature',
                 'expected_updated_at', 'request_key', 'daily_budget_wei']:
        check('Faucet Go JSON tag '+wire, 'json:"'+wire in handler or 'json:"'+wire in admin)
    check('Go Campaign domain has no explicit JSON field tags',
          bool(re.search(r'type Campaign struct\s*\{[^}]*ID\s+string\s*\n', domain)))
    check('Faucet enforces owner signature', 'verifyWalletOwnerProof(' in handler)
else:
    print('INFO: independent Faucet cross-source checks skipped (supply --faucet-root)')

passed = sum(success for _, success in checks)
print(f'VERDICT: {passed}/{len(checks)} static checks PASS')
sys.exit(0 if passed == len(checks) else 1)
