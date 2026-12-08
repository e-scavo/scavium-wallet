#!/usr/bin/env python3
"""Focused structural guardrails for Wallet Phase 10 impl16.
Not a substitute for Dart analyzer, widget tests or remote acceptance.
"""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8')

journal = read('lib/features/faucet/data/owner_registration_journal.dart')
model = read('lib/features/faucet/domain/owner_registration_record.dart')
flow = read('lib/features/faucet/application/owner_registration_recorder.dart')
ui = read('lib/features/faucet/presentation/faucet_owner_screen.dart')
history = read('lib/features/faucet/presentation/owner_registration_history_panel.dart')
tests = read('test/features/faucet/owner_registration_journal_test.dart')
keys = read('lib/core/constants/storage_keys.dart')
docs = read('docs/phase10_impl16_handoff.md')

checks = {
    'journal-has-own-key': 'ownerRegistrationJournalJson' in keys and 'owner_registration_journal_v1' in keys,
    'journal-versioned': "'version': 1" in journal and "json['version'] != 1" in journal,
    'journal-account-chain-scoped': 'r.chainId == chain' in journal and 'r.ownerAddress == account.toLowerCase()' in journal,
    'journal-no-secret-fields': "'wallet_signature'" not in model and "'private_key'" not in model,
    'journal-serialize-mutations': 'Future<T> _serial<T>' in journal and '_serial(() async' in journal,
    'journal-fails-closed': 'throw const FormatException' in journal and 'jsonDecode(raw)' in journal,
    'journal-readback': 'journal write was not verified' in journal,
    'journal-before-network': bool(re.search(r'await journal\.start\(attempt\);[\s\S]*?final response = await send\(', flow)),
    'journal-ack-after-response': bool(re.search(r'final response = await send\([\s\S]*?await journal\.acknowledge', flow)),
    'journal-response-failure-explicit': 'OwnerRegistrationReceiptWriteFailure' in flow,
    'no-auto-replay': 'send(request, inspection)' in flow and flow.count('await send(') == 1,
    'preflight-before-journal': flow.index('inspection.matchesMetadata') < flow.index('await journal.start'),
    'duplicate-request-explicit-confirmation': 'Previous registration attempt' in ui and 'Submit again' in ui,
    'ui-uses-recorder': 'ownerRegistrationRecorderProvider' in ui,
    'ui-local-history-visible': 'OwnerRegistrationHistoryPanel(' in ui,
    'ui-secret-proof-never-stored': 'wallet_signature' not in history and 'private_key' not in history,
    'history-not-live-authority': 'not a live administrative status' in history,
    'history-public-catalog-only': '.listTokens()' in history and 'isInPublicCatalog(' in history,
    'history-unknown-is-not-rejection': 'uncertain outcome' in history,
    'history-no-network-mutation': 'submitClaim(' not in history and 'registerOwnerToken(' not in history,
    'test-timeout-unknown': 'ambiguous HTTP failure preserves unresolved attempt' in tests,
    'test-ack-failure': 'backend replied but journal acknowledgement failed' in tests,
    'test-corruption': 'corrupt journal fails closed' in tests,
    'test-other-chain': 'scopes account/chain' in tests,
    'test-no-write-on-bad-preflight': 'stale or different-chain inspection' in tests,
    'documentation': 'SCTEST1' in docs and 'Faucet' in docs,
}
for label, passed in checks.items():
    print(('PASS' if passed else 'FAIL') + ': ' + label)
print(f'impl16 static checks: {sum(checks.values())}/{len(checks)} PASS')
raise SystemExit(0 if all(checks.values()) else 1)
