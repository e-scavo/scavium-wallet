#!/usr/bin/env python3
"""Offline verification of the impl14.2 checker-only correction."""

from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from tool.verify_phase10_impl14_1_contract import verify as verify14_1  # noqa: E402


def main():
    previous_ok = verify14_1() == 0
    suite = unittest.defaultTestLoader.discover(
        str(ROOT / 'test/features/contracts'),
        pattern='test_verify_impl14_1_picker_structure.py',
    )
    tested = unittest.TextTestRunner(verbosity=1).run(suite)
    tests_ok = tested.wasSuccessful() and tested.testsRun == 10
    documents_ok = all((ROOT / f).is_file() for f in (
        'docs/phase10_impl14_2_handoff.md',
        '.agent/step10.14.2.md',
        'docs/phase10_impl14_2_manifest.sha256',
    ))
    checks = {
        'impl14.1-verifier-15-of-15': previous_ok,
        'formatter-and-negative-regressions-10-of-10': tests_ok,
        'handoff-and-manifest': documents_ok,
    }
    for name, result in checks.items():
        print(f'{"PASS" if result else "FAIL"}: {name}')
    print(f'impl14.2 checks: {sum(checks.values())}/{len(checks)} PASS')
    return 0 if all(checks.values()) else 1


if __name__ == '__main__':
    sys.exit(main())
