#!/usr/bin/env python3
"""Strict regression checks for Wallet Phase 10 impl17.1 read-only default."""
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
def read(path):
    return (ROOT / path).read_text(encoding="utf-8")

ui = read("lib/features/faucet/presentation/campaign_funding_panel.dart")
widget = read("test/features/faucet/campaign_funding_panel_test.dart")
handoff = read("docs/phase10_impl17_1_readonly_default_handoff.md")
commands = read(".agent/commands.md")
current = read(".agent/current.md")
v17 = read("tool/verify_phase10_impl17_contract.py")

checks = {
    "optional-flag-default-true": re.search(
        r"fundingApi6562Deployed\s*=\s*bool\.fromEnvironment\(\s*"
        r"'FAUCET_FUNDING_API_6562_ENABLED',\s*defaultValue:\s*true,",
        ui,
    ) is not None,
    "deposit-register-default-false": re.search(
        r"fundingDepositRegistrationAuthorized\s*=\s*bool\.fromEnvironment\(\s*"
        r"'FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED',\s*defaultValue:\s*false,",
        ui,
    ) is not None,
    "read-only-explicit-click": "onPressed: _busy ? null : _refresh" in ui
        and "if (_busy || !fundingApi6562Deployed) return;" in ui,
    "no-init-fetch": "initState(" not in ui and "didChangeDependencies(" not in ui,
    "no-auto-mutation": "sendRawTransaction(" not in ui
        and "transferTokens(" not in ui and "sendEther(" not in ui,
    "deposit-still-double-guarded":
        "!fundingApi6562Deployed ||" in ui and
        "!fundingDepositRegistrationAuthorized" in ui,
    "old-hardcoded-deployment-banner-removed":
        "TESTNET is still on 6561" not in ui
        and "PENDING DEPLOYMENT" not in ui,
    "manual-disable-explained": (
        "FAUCET_FUNDING_API_6562_ENABLED=false" in handoff
        and "FAUCET_FUNDING_API_6562_ENABLED=false" in commands
        and "FAUCET_FUNDING_API_6562_ENABLED=false" in current
    ),
    "widget-default-on": (
        "fundingApi6562Deployed, isTrue" in widget
        and "find.text('Refresh funding'), findsOneWidget" in widget
    ),
    "widget-post-default-off": (
        "fundingDepositRegistrationAuthorized, isFalse" in widget
        and "expect(register.onPressed, isNull)" in widget
    ),
    "legacy-verifier-updated": (
        '"read-only-gate-default-on"' in v17
        and '"widgets-gated": "fundingApi6562Deployed, isTrue"' in v17
    ),
    "doc-retains-backend-deploy-prerequisite":
        "migrations 112/113 verified" in handoff
        and "No automatic transfer" in handoff,
}

for key, ok in checks.items():
    print(("PASS" if ok else "FAIL") + ": " + key)
if not all(checks.values()):
    print(f"impl17.1 checks: {sum(checks.values())}/{len(checks)} PASS")
    sys.exit(1)
print(f"impl17.1 checks: {len(checks)}/{len(checks)} PASS")
