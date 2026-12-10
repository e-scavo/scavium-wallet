#!/usr/bin/env python3
"""Structural and exact/EOL integrity checks for applied impl21.3.1."""
import argparse
import subprocess
import sys
from pathlib import Path
from verify_delivery_manifest import verify

ROOT = Path(__file__).resolve().parents[1]
P = ROOT / 'lib/features/faucet/data'


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--check-delivery', action='store_true')
    parser.add_argument('--strict', action='store_true')
    args = parser.parse_args()
    prior = subprocess.run([
        sys.executable, '-B', str(ROOT / 'tool/verify_phase10_impl21_3_contract.py')
    ], check=False).returncode
    checks = [('prior structural contract', prior == 0)]
    for name in ('faucet_funding_recovery_journal.dart',
                 'faucet_funding_transfer_journal.dart'):
        src = (P / name).read_text(encoding='utf-8')
        checks.append((name + ' active queue release', all(t in src for t in (
            'static Future<void>? _tail;', '(_tail ?? Future<void>.value()).then(',
            'identical(_tail, tail)', 'onError: (Object _, StackTrace _) => release()',
            '_tail = tail;', 'return result;'))))
    tests = (ROOT / 'test/features/faucet/faucet_funding_reconciliation_test.dart').read_text(encoding='utf-8')
    panel = (ROOT / 'test/features/faucet/campaign_funding_panel_test.dart').read_text(encoding='utf-8')
    checks += [
        ('cross-instance serialization regression', all(t in tests for t in (
            'journal queues retain cross-instance exclusion after failure',
            'Future.wait([', 'expect(results, [true, false])',
            'expect(attempts, [true, false])'))),
        ('refresh test provides journal mock',
         'FaucetFundingTransferJournal(MemoryTransferStorage())' in panel),
    ]
    for name, passed in checks:
        print(f"{'PASS' if passed else 'FAIL'}: {name}")
    count = sum(passed for _, passed in checks)
    print(f'impl21.3.1 static checks: {count}/{len(checks)}')
    failures = int(count != len(checks))
    if args.check_delivery:
        print('--- incremental delivery ---')
        failures |= verify(ROOT, ROOT / 'docs/phase10_impl21_3_1_delivery_manifest.json', args.strict)
        print('--- retained impl21.3 files ---')
        failures |= verify(ROOT, ROOT / 'docs/phase10_impl21_3_1_retained_manifest.json', args.strict)
    return int(bool(failures))


if __name__ == '__main__':
    raise SystemExit(main())
