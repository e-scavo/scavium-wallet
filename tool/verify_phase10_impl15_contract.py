#!/usr/bin/env python3
"""Focused structural checks for Wallet Phase 10 impl15; no Flutter claim."""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]

def read(path):
    return (ROOT / path).read_text(encoding='utf-8')

lifecycle = read('lib/core/security/app_lifecycle_guard.dart')
policy = read('lib/core/security/transient_focus_policy.dart')
router = read('lib/app/router/app_router.dart')
lock = read('lib/features/lock/presentation/lock_screen.dart')
ret = read('lib/app/router/lock_return_destination.dart')
tabs = read('lib/features/faucet/presentation/faucet_owner_screen.dart')
repo = read('lib/features/faucet/data/tracked_contract_repository.dart')
tracker = read('lib/features/contracts/application/confirmed_deployment_tracker.dart')
ui = read('lib/features/contracts/presentation/contract_deploy_screen.dart')
tests = read('test/features/contracts/confirmed_deployment_tracker_test.dart')
focustests = read('test/lock_return_and_focus_test.dart')

checks = {
    'confirmed-only': 'record.isConfirmed' in tracker and 'record.isForAccount' in tracker,
    'reverify-create-address-and-supply': 'ContractDeploymentAcceptance.matches' in tracker and 'observedTotalSupply: supply' in tracker,
    'onchain-reinspection': 'final observation = await inspect(contract);' in tracker,
    'no-automatic-broadcast': all(x not in tracker for x in ('sendRawTransaction(', 'sendTransaction(', 'broadcast(', 'deploy(')),
    'account-network-scoped-watch': 'chainId: record.chainId' in tracker and 'account: record.account' in tracker,
    'non-destructive-save': 'saveIfAbsent' in repo and 'return false;' in repo and 'records.add(record)' in repo,
    'watchlist-corruption-fails-closed': 'final records = await _loadAll();' in repo,
    'auto-sync-on-confirmation': re.search(r'if\s*\(checked\.isConfirmed\)\s*\{\s*await _trackConfirmed\(checked\)', ui) is not None,
    'manual-historical-recovery': "child: const Text('Save to My contracts')" in ui,
    'no-automatic-re-add-removed': 'for (final record in rows.where' not in ui,
    'route-return-allowlist': '_returnable' in ret and 'RouteNames.faucetOwner' in ret,
    'no-sensitive-route-resume': 'RouteNames.send,' not in ret and 'RouteNames.signing,' not in ret,
    'router-remembers-on-lock': 'remember(current)' in router,
    'router-returns-on-unlock': '.take()' in router,
    'no-home-forced-by-unlock': 'context.go(RouteNames.home)' not in lock,
    'owner-tab-session-memory': 'faucetOwnerTabIndexProvider' in tabs and '_tabs!.addListener(_remember)' in tabs,
    'screenshot-grace-only-safe-routes': 'RouteNames.faucetOwner' in policy and 'RouteNames.signing' not in policy,
    'windows-platform-restriction': 'TargetPlatform.windows' in lifecycle and '!kIsWeb' in lifecycle,
    'picker-precedence': lifecycle.index('permitsInactiveFocusLoss') < lifecycle.index('if (_permitsGrace'),
    'grace-cancellable-on-resume': re.search(r'state == AppLifecycleState.resumed\).*?_cancelGrace', lifecycle, re.S) is not None,
    'hidden-always-locks': re.search(r'state == AppLifecycleState.hidden.*?\.lock\(\);', lifecycle, re.S) is not None,
    'guard-disposed': '_guard!.dispose();' in read('lib/app/app.dart'),
    'tests-cover-watchlist-corruption': 'corrupt local tracking never gets overwritten' in tests,
    'tests-cover-focus-and-sensitive': 'short screenshot focus loss' in focustests and 'sensitive views lock' in focustests,
    'handoff': (ROOT / 'docs/phase10_impl15_handoff.md').exists(),
}
for label, result in checks.items():
    print(('PASS' if result else 'FAIL') + ': ' + label)
print(f'impl15 structural checks: {sum(checks.values())}/{len(checks)} PASS')
sys.exit(0 if all(checks.values()) else 1)
