#!/usr/bin/env python3
"""Focused static invariants plus portable impl20 delivery verification."""
import argparse
from pathlib import Path
from verify_delivery_manifest import verify

ROOT = Path(__file__).resolve().parents[1]
P = "lib/features/faucet/"
M = ROOT / "docs/phase10_impl20_delivery_manifest.json"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check-delivery", action="store_true")
    parser.add_argument("--strict", action="store_true")
    args = parser.parse_args()
    checks = [
        ("strict policy identity", P+"domain/faucet_policy_6564.dart", ["min_canonical_confirmations", "freshAt", "requireScope", "sameInstruction", "recipientFor"]),
        ("exact expiry POST", P+"domain/faucet_campaign_funding.dart", ["policy_revision", "policy_expires_at", "expiresAtRaw", "validatePolicyFreshness"]),
        ("signed funding and public pair", P+"data/faucet_client.dart", ["/api/v1/campaigns/compatibility", "campaignCompatibility", "getOwnerCampaignFunding"]),
        ("disabled claims blocked", P+"presentation/faucet_screen.dart", ["Check public campaign compatibility", "publicEligibleNow", "requireEligible", "beforePost", "_clearCompatibility"]),
        ("no reviewed replay", P+"application/faucet_repository.dart", ["beforePost == null", "await beforePost()", "onPostStarted"]),
        ("policy and canonical observation", P+"application/faucet_funding_recovery_service.dart", ["campaignFunding", "policy.requireScope", "minConfirmations", "recipientFor", "observeFaucetFundingTransfer"]),
        ("consent and current policy", P+"presentation/campaign_funding_panel.dart", ["_acknowledgeConfirmed", "_policyReady", "sameInstruction", "latest.request", "funding_policy_stale"]),
        ("optional registration flag", P+"presentation/campaign_funding_panel.dart", ["'FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED',", "defaultValue: true", "Deposit registration disabled by optional build override"]),
        ("separate quote not send", "lib/features/blockchain/data/scavium_rpc_service.dart", ["quoteFaucetFunding", "Wrong chain for funding quote", "Insufficient native balance or invalid gas quote"]),
        ("portable EOL verification", "tool/verify_delivery_manifest.py", ["normalized_sha256", "kind != \"text\"", "--strict", "PASS "]),
    ]
    count = 0
    for label, path, needles in checks:
        try:
            src = (ROOT/path).read_text(encoding="utf-8")
            ok = all(n in src for n in needles)
        except (OSError, UnicodeError):
            ok = False
        count += ok
        print(f"{'PASS' if ok else 'FAIL'}: {label}")
    print(f"impl20 structural checks: {count}/{len(checks)}")
    delivery = verify(ROOT, M, args.strict) if args.check_delivery else 0
    return int(count != len(checks) or delivery)


if __name__ == "__main__":
    raise SystemExit(main())
