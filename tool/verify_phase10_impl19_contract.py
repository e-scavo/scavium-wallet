#!/usr/bin/env python3
"""Verify impl19 file identity and focused source invariants. No network."""
import argparse
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
P = "lib/features/faucet/"
M = ROOT / "docs/phase10_impl19_delivery_manifest.json"

def source(path):
    return (ROOT / path).read_text(encoding="utf-8")

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check-delivery", action="store_true")
    args = parser.parse_args()
    checks = [
        ("explicit intent", P+"domain/faucet_claim_review.dart", ["selection == null", "legacyNativeClaimSelection", "matches.length != 1", "campaign.isEmpty", "sameIntent"]),
        ("no implicit screen fallback", P+"presentation/faucet_screen.dart", ["Review Faucet claim", "assertContext", "_freshReview", "assertCurrent", "assertResponse", "ERC-20 claims require wallet proof"]),
        ("no reviewed retry", P+"application/faucet_repository.dart", ["assertCurrent == null", "onPostStarted", "faucetClaimUncertainKeyProvider"]),
        ("existing public API", P+"data/faucet_client.dart", ["claimChainId", "defaultClaimTokenId", "Idempotency-Key"]),
        ("read-only canonical verification", P+"domain/faucet_funding_recovery.dart", ["verifiedDestination: false", "canonicalBlock", "receipt.status != true", "Expected exactly one token Transfer event"]),
        ("journal replay gate", P+"data/faucet_funding_recovery_journal.dart", ["submittedUnknown", "submissionBlocked", "sameScope", "readyForRegistration", "write not verified"]),
        ("production recovery read-only", P+"application/faucet_funding_recovery_service.dart", ["ReadOnlyFaucetFundingRecoveryService", "observeFaucetFundingTransfer", "claimChainId"]),
        ("finance double gate", P+"presentation/campaign_funding_panel.dart", ["fundingDepositRegistrationAuthorized", "readyForRegistration == true", "Do not transfer", "Advanced ledger", "Load recovery journal"]),
        ("explicit campaign detail", P+"presentation/faucet_owner_screen.dart", ["New campaign", "Load my campaigns", "_showForm"]),
        ("independent handoff", "docs/phase10_impl19_faucet_handoff.md", ["not an implemented API", "Wrong owner", "No changes to Faucet"]),
    ]
    failed = []
    for label, path, needles in checks:
        try:
            content = source(path)
            ok = all(n in content for n in needles)
        except (OSError, UnicodeError):
            ok = False
        print(("PASS" if ok else "FAIL")+": "+label)
        if not ok:
            failed.append(label)
    print(f"impl19 structural checks: {len(checks)-len(failed)}/{len(checks)}")
    if args.check_delivery:
        manifest = json.loads(M.read_text(encoding="utf-8"))
        entries = manifest["files"]
        seen = set()
        bad = []
        for e in entries:
            path = e["path"]
            p = (ROOT / path).resolve()
            try:
                assert p.is_relative_to(ROOT) and path not in seen and p != M
                assert e["action"] in ("added", "modified")
                data = p.read_bytes()
                data.decode("utf-8")
                assert b"\r" not in data
                assert len(data) == e["size"]
                assert hashlib.sha256(data).hexdigest() == e["sha256"]
            except (AssertionError, OSError, UnicodeError):
                bad.append(path)
                print("FAIL: "+path)
            seen.add(path)
        print(f"impl19 delivery files: {len(entries)-len(bad)}/{len(entries)}")
        failed.extend(bad)
    return int(bool(failed))

if __name__ == "__main__":
    raise SystemExit(main())
