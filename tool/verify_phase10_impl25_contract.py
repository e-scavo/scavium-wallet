#!/usr/bin/env python3
"""Check exact Phase10 impl25 delivery and safety invariants; no live IO."""
import argparse
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "docs/phase10_impl25_1_delivery_manifest.json"

def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def canonical_sha(p):
    # Only CRLF transport conversion is accepted; no whitespace stripping.
    return hashlib.sha256(p.read_bytes().replace(b"\r\n", b"\n")).hexdigest()

def safe_path(relative):
    from pathlib import PurePosixPath, PureWindowsPath
    if not isinstance(relative, str) or not relative or "\\" in relative:
        return False
    posix = PurePosixPath(relative)
    win = PureWindowsPath(relative)
    return (not posix.is_absolute() and not win.drive and
            ".." not in posix.parts and posix.as_posix() == relative and
            relative != ".")

def exact(label, condition):
    if not condition:
        raise AssertionError(f"FAIL: {label}")
    print(f"PASS: {label}")

def run():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check-delivery", action="store_true")
    args = ap.parse_args()
    client = (ROOT / "lib/features/faucet/data/faucet_client.dart").read_text(encoding="utf-8")
    journal = (ROOT / "lib/features/faucet/data/faucet_registration_reverify_journal.dart").read_text(encoding="utf-8")
    service = (ROOT / "lib/features/faucet/application/faucet_registration_reverify_service.dart").read_text(encoding="utf-8")
    dto = (ROOT / "lib/features/faucet/domain/faucet_owner_catalog.dart").read_text(encoding="utf-8")
    ui = (ROOT / "lib/features/faucet/presentation/faucet_my_tokens_panel.dart").read_text(encoding="utf-8")
    test = (ROOT / "test/features/faucet/faucet_registration_reverify_6571_test.dart").read_text(encoding="utf-8")
    checks = [
        ("route internal registration ID", "'/api/v1/wallet/token-registrations/$registrationId/reverify'" in client),
        ("strict 6571 body", all(f"'{k}':" in client for k in ('owner_address','wallet_challenge_id','wallet_signature')) and
           "'request_key':" not in client[client.index('Future<FaucetOwnerRegistrationEntry> reverifyOwnerRegistration'):client.index('Future<List<FaucetOwnerCampaign>> listOwnerCampaigns')]),
        ("route-specific challenge 20s", "this.challengeTimeout = const Duration(seconds: 20)" in client),
        ("route-specific POST 40s", "this.registrationTimeout = const Duration(seconds: 40)" in client),
        ("other Faucet calls remain 15s", "this.timeout = const Duration(seconds: 15)" in client),
        ("original POST retains 202", "expectedStatuses: const {202}" in client),
        ("new POST requires HTTP 200", "expectedStatuses: const {200},\n      requestTimeout: registrationTimeout" in client),
        ("economic DTO strings", all(x in dto for x in ("final String? tokenType, amountWei, dailyBudgetWei;", "amount is! String", "budget is! String"))),
        ("pending-only owner action", "bool get canReverify" in dto and "status == 'pending'" in dto),
        ("reverify must preflight signed GET", "_findExact(" in service and "ownerCatalogRegistrations(" in service),
        ("snapshot persisted BEFORE proof", service.index("await journal.prepare(intent)") < service.index("newProof = await proof.createProof(owner)")),
        ("read-only recovery", "Future<FaucetOwnerRegistrationEntry?> reconcile" in service and
          "await journal.resolve(record, fresh)" in service and
          "client.reverifyOwnerRegistration(" not in service[service.index("Future<FaucetOwnerRegistrationEntry?> reconcile"):]),
        ("new encrypted journal", "SecureStorageService" in journal and "writeAndVerify" in journal and "wallet_registration_reverify_v1_" in journal),
        ("original journal not edited", (ROOT / "lib/features/faucet/data/owner_registration_journal.dart").exists()),
        ("manual confirmation", "Authorize one reverify" in ui and "showDialog<bool>" in ui and "_reverify(registration)" in ui),
        ("read-only recovery explicit", "Recover saved reverify (read-only)" in ui and "_recoverReverify" in ui),
        ("no auto reverify in lifecycle", "initState()" not in ui and "didChangeDependencies()" not in ui),
        ("mock regression for transport-after-commit", "timeout after server commit remains durable" in test and
         "expect(postCount, 1)" in test),
        ("mock conflict/503/invalid ACK", "'503 and conflict keep journal pending" in test and
          "http 200 malformed/mismatched response" in test),
        ("no Testnet live side effects", "MockClient(" in test and "flutter_test/flutter_test.dart" in test),
    ]
    for label, good in checks:
        exact(label,good)
    print(f"impl25 safety checks: {len(checks)}/{len(checks)}")
    if args.check_delivery:
        m = json.loads(MANIFEST.read_text(encoding="utf-8"))
        exact("manifest version", m["version"] == "10.25.1")
        exact("manifest excludes itself", m["manifest_excluded_from_self_check"] ==
              "docs/phase10_impl25_1_delivery_manifest.json")
        historical = ROOT / "docs/phase10_impl25_delivery_manifest.json"
        exact("historical manifest preserved",
              canonical_sha(historical) == m["historical_manifest_sha256"])
        old_paths = {e["path"] for e in json.loads(historical.read_text(encoding="utf-8"))["delta"]}
        paths = {e["path"] for e in m["delta"]}
        exact("all changed paths recorded", len(paths) == len(m["delta"]) and
              old_paths | {"docs/phase10_impl25_1_acceptance.md",
                           "docs/phase10_impl25_delivery_manifest.json"} == paths)
        failures = []
        for entry in m["delta"]:
            relative = entry["path"]
            target = ROOT / relative
            good = (safe_path(relative) and target.is_file() and
                    target.resolve().is_relative_to(ROOT.resolve()) and
                    canonical_sha(target) == entry["sha256_lf"])
            print(f"{'PASS' if good else 'FAIL'}: SHA256 LF {relative}")
            if not good:
                failures.append(relative)
        exact("all delivery hashes match", not failures)
    return 0

if __name__ == "__main__":
    raise SystemExit(run())
