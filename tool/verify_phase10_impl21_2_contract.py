#!/usr/bin/env python3
"""Check inherited safeguards and the mode-aware panel regression."""
import argparse
import subprocess
import sys
from pathlib import Path

from verify_delivery_manifest import verify

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check-delivery", action="store_true")
    parser.add_argument("--strict", action="store_true")
    args = parser.parse_args()
    prior = subprocess.run(
        [sys.executable, "-B", str(ROOT / "tool/verify_phase10_impl21_1_contract.py")],
        check=False,
    ).returncode
    panel_test = (
        ROOT / "test/features/faucet/campaign_funding_panel_test.dart"
    ).read_text(encoding="utf-8")
    checks = [
        ("prior structural contract", prior == 0),
        ("both funding messages",
         "faucetFundingTransferEnabled ? findsOneWidget : findsNothing" in panel_test
         and "faucetFundingTransferEnabled ? findsNothing : findsOneWidget" in panel_test),
        ("no automatic HTTP or signing",
         "expect(requests, 0)" in panel_test and "expect(signer.signs, 0)" in panel_test),
        ("no unverified quote or send",
         "expect(quote.onPressed, isNull)" in panel_test
         and "expect(find.text('Review and send funding transfer'), findsNothing)" in panel_test),
    ]
    for name, passed in checks:
        print(f"{'PASS' if passed else 'FAIL'}: {name}")
    count = sum(passed for _, passed in checks)
    print(f"impl21.2 static checks: {count}/{len(checks)}")
    delivery = verify(
        ROOT, ROOT / "docs/phase10_impl21_2_delivery_manifest.json", args.strict
    ) if args.check_delivery else 0
    return int(count != len(checks) or delivery)


if __name__ == "__main__":
    raise SystemExit(main())
