#!/usr/bin/env python3
"""Wallet Phase 10 impl24.1: exact cumulative integrity and historical audit."""
import argparse
import copy
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CURRENT = ROOT / "docs/phase10_impl24_delivery_manifest.json"
HISTORY = ROOT / "docs/phase10_impl24_1_manifest_history.json"
DELIVERY = ROOT / "docs/phase10_impl24_1_delivery_manifest.json"

CLAIM_TEST = "test/features/faucet/faucet_claim_admission_test.dart"
POLICY_TEST = "test/features/faucet/faucet_policy_6564_integration_test.dart"
CANONICAL_SOURCE = (
    "3fd75fa557d36ae189dd2752f63b136f2f56b82b239bdcb3cd7bfba339c1da94"
)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def eol(data):
    return data.replace(b"\r\n", b"\n").replace(b"\r", b"\n")


def valid_path(rel):
    return (isinstance(rel, str) and rel and not rel.startswith("/")
            and "\\" not in rel and ".." not in Path(rel).parts)


def verify_row(row):
    rel = row["path"]
    if not valid_path(rel):
        return False, "INVALID PATH", rel
    file = ROOT / rel
    if not file.is_file():
        return False, "MISSING", rel
    data = file.read_bytes()
    if sha(data) == row["sha256"]:
        return True, "EXACT", rel
    if row["text"] and sha(eol(data)) == row["normalized_sha256"]:
        return True, "EOL", rel
    return False, "DIFFERENT", rel


def historical_audit():
    current_bytes = CURRENT.read_bytes()
    current = json.loads(current_bytes)
    history = json.loads(HISTORY.read_text(encoding="utf-8"))
    issues = []
    if sha(current_bytes) != history["reconciled_manifest_sha256"]:
        issues.append("effective impl24 manifest digest changed")
    if history["operator_impl24_complete_zip_sha256"] != CANONICAL_SOURCE:
        issues.append("unexpected operator base")
    changes = history["updated_rows"]
    if len(changes) != 14:
        issues.append("expected exactly 14 auditable row changes")
    by_path = {}
    for entry in changes:
        path = entry["path"]
        if path in by_path or not valid_path(path):
            issues.append("duplicate/invalid override path: " + str(path))
        by_path[path] = entry
    expected_names = {
        CLAIM_TEST, POLICY_TEST,
        ".agent/current.md", ".agent/commands.md",
        "lib/features/faucet/application/faucet_owner_catalog_repository.dart",
        "lib/features/faucet/data/faucet_client.dart",
        "lib/features/faucet/domain/faucet_owner_mutation.dart",
        "lib/features/faucet/presentation/faucet_my_tokens_panel.dart",
        "lib/features/faucet/presentation/faucet_owner_campaign_tools.dart",
        "lib/features/faucet/presentation/faucet_owner_mutation_status_panel.dart",
        "lib/features/faucet/presentation/faucet_owner_screen.dart",
        "lib/features/faucet/presentation/faucet_public_catalog_panel.dart",
        "lib/features/faucet/presentation/faucet_screen.dart",
        "test/features/faucet/faucet_owner_catalog_6569_test.dart",
    }
    if set(by_path) != expected_names:
        issues.append("unexpected current-manifest reconciliation paths")
    restored = copy.deepcopy(current)
    seen = set()
    for section in ("delta", "retained"):
        for row in restored[section]:
            item = by_path.get(row["path"])
            if item is None:
                continue
            seen.add(row["path"])
            if item["section"] != section:
                issues.append("wrong section: " + row["path"])
            if (row["sha256"] != item["reconciled_sha256"] or
                    row["normalized_sha256"] != item["reconciled_normalized_sha256"]):
                issues.append("effective checksum mismatch: " + row["path"])
            row["sha256"] = item["previous_sha256"]
            row["normalized_sha256"] = item["previous_normalized_sha256"]
    if seen != set(by_path):
        issues.append("reconciliation row absent from manifest")
    restored_bytes = (json.dumps(restored, ensure_ascii=False, indent=2) + "\n").encode()
    if sha(restored_bytes) != history["original_manifest_sha256"]:
        issues.append("original manifest cannot be reconstructed")
    return issues


def structural_checks():
    claim = (ROOT / CLAIM_TEST).read_text(encoding="utf-8")
    policy = (ROOT / POLICY_TEST).read_text(encoding="utf-8")
    return [
        ("claim test scrolls until lazy Campaign ID is mounted",
         "final campaign = find.widgetWithText(TextField, 'Campaign ID');" in claim and
         "await tester.scrollUntilVisible(\n        campaign," in claim and
         "scrollable: find.byType(Scrollable).first" in claim),
        ("disabled-campaign test scrolls until lazy form is mounted",
         "final input = find.widgetWithText(TextField, 'Campaign ID');" in policy and
         "await tester.scrollUntilVisible(\n        input," in policy and
         "scrollable: find.byType(Scrollable).first" in policy),
        ("signed claim invariants retained",
         all(s in claim for s in ["expect(h.challenges, 0)", "expect(h.keys, isEmpty)",
                                  "expect(h.keys.length, 1)",
                                  "expect(h.payloads.single['admission_mode'], 'wallet_proof')"])),
        ("disabled campaign and read-only invariants retained",
         all(s in policy for s in ["expect(req.method, 'GET')", "expect(pairGets, 1)",
                                   "expect(find.textContaining('campaign_disabled'), findsOneWidget)",
                                   "onPressed, isNull"])),
        ("historical manifest reconstructs without rewriting original history",
         not historical_audit()),
    ]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check-delivery", action="store_true")
    args = parser.parse_args()
    checks = structural_checks()
    ok = True
    for name, result in checks:
        print(("PASS" if result else "FAIL") + ": " + name)
        ok = ok and result
    print(f"impl24.1 checks: {sum(good for _, good in checks)}/{len(checks)}")
    if args.check_delivery:
        manifest = json.loads(DELIVERY.read_text(encoding="utf-8"))
        if manifest.get("source_zip_sha256") != CANONICAL_SOURCE:
            print("FAIL: source ZIP SHA256 differs")
            ok = False
        sets = {}
        for label in ("delta", "retained"):
            rows = manifest[label]
            paths = [row["path"] for row in rows]
            if len(paths) != len(set(paths)):
                print("FAIL: duplicate manifest paths in " + label)
                ok = False
            exact = eol_count = fail = 0
            for row in rows:
                passed, mode, path = verify_row(row)
                exact += bool(passed and mode == "EXACT")
                eol_count += bool(passed and mode == "EOL")
                fail += not passed
                if label == "delta" or not passed:
                    print(f'{"PASS" if passed else "FAIL"} {mode}: {path}')
            print(f"{label}: exact={exact} EOL={eol_count} failed={fail} total={len(rows)}")
            ok = ok and fail == 0
            sets[label] = set(paths)
        if sets["delta"] & sets["retained"]:
            print("FAIL: delta and retained overlap")
            ok = False
        if set(manifest["delta_path_names"]) != sets["delta"]:
            print("FAIL: unexpected incremental path inventory")
            ok = False
        if manifest.get("missing_or_removed_files") != []:
            print("FAIL: removed or missing files")
            ok = False
    if not ok:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
