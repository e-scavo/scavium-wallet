#!/usr/bin/env python3
"""Focused offline regression for impl13.1 (verifier-only correction)."""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from tool.verify_phase10_impl13_contract import checks, has_signed_journal_ack  # noqa: E402

actual = (ROOT / 'lib/features/contracts/application/contract_deployment_coordinator.dart').read_text(encoding='utf-8')
callback = (
    "onSignedTransactionReady: (signedHash) => journal.transition("
    "id: record.id, state: 'signed', txHash: signedHash)"
)
results = {
    'historical-impl13-checks': len(checks) == 27 and all(checks.values()),
    'dart-formatted-callback': has_signed_journal_ack(actual),
    'single-line-callback': has_signed_journal_ack(callback),
    'rejects-wrong-state': not has_signed_journal_ack(callback.replace("'signed'", "'unknown'")),
    'rejects-wrong-hash': not has_signed_journal_ack(callback.replace('txHash: signedHash', 'txHash: record.txHash')),
    'rejects-nonjournal-callback': not has_signed_journal_ack(callback.replace('journal.transition', 'log.info')),
}
for name, passed in results.items():
    print(('PASS' if passed else 'FAIL') + ': ' + name)
print(f'impl13.1 checks: {sum(results.values())}/{len(results)} PASS')
sys.exit(0 if all(results.values()) else 1)
