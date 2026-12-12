#!/usr/bin/env python3
"""Phase 10 impl24.1.1: runtime tab regression and exact cumulative delivery.

The manifest excludes itself; every other baseline source file is protected.
"""

import argparse
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST_PATH = ROOT / "docs/phase10_impl24_1_1_delivery_manifest.json"
BASE_SHA = "0b09647b0da2bb73887860deb5d3cec705b29dfcff61d6df1746799f15d2bed8"
BASE_COUNT = 749
MODIFIED = frozenset({
    ".agent/commands.md",
    ".agent/current.md",
    "lib/features/faucet/presentation/faucet_owner_screen.dart",
})
ADDED = frozenset({
    ".agent/step10.24.1.1.md",
    "docs/phase10_impl24_1_1_audit.md",
    "docs/phase10_impl24_1_1_handoff.md",
    "docs/phase10_impl24_1_1_delivery_manifest.json",
    "test/features/faucet/faucet_owner_responsive_test.dart",
    "test/features/faucet/test_verify_impl24_1_1_contract.py",
    "tool/verify_phase10_impl24_1_1_contract.py",
})
SELF = "docs/phase10_impl24_1_1_delivery_manifest.json"


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def canonical_eol(data: bytes) -> bytes:
    return data.replace(b"\r\n", b"\n").replace(b"\r", b"\n")


def safe_path(path: str) -> bool:
    return (isinstance(path, str) and path and "\\" not in path
            and not path.startswith("/") and ".." not in Path(path).parts
            and Path(path).as_posix() == path)


def row_state(row, read_bytes=None):
    rel = row.get("path")
    if not safe_path(rel):
        return False, "INVALID PATH", rel
    if read_bytes is None:
        read_bytes = lambda p: (ROOT / p).read_bytes()
    try:
        data = read_bytes(rel)
    except (OSError, KeyError):
        return False, "MISSING", rel
    if digest(data) == row.get("sha256"):
        return True, "EXACT", rel
    if row.get("text") and digest(canonical_eol(data)) == row.get("normalized_sha256"):
        return True, "EOL", rel
    return False, "DIFFERENT", rel


def structural_checks():
    source = (ROOT / "lib/features/faucet/presentation/faucet_owner_screen.dart").read_text(encoding="utf-8")
    widget_test = (ROOT / "test/features/faucet/faucet_owner_responsive_test.dart").read_text(encoding="utf-8")
    labels = source.split("const _ownerTabs = <Tab>[", 1)[-1].split("];", 1)[0]
    return [
        ("single owner tab label source has four entries",
         "const _ownerTabs = <Tab>[" in source and labels.count("Tab(text:") == 4),
        ("controller derives length from tab labels",
         "length: _ownerTabs.length" in source and "length: 3," not in source),
        ("tab bar references same immutable tab list",
         "tabs: _ownerTabs" in source),
        ("four tab body widgets retained",
         all(tag in source for tag in ["_RegisterTokenPanel(", "_OwnerCampaignPanel(",
                                        "TrackedContractsPanel(", "FaucetMyTokensPanel("])),
        ("session tab index range guarded",
         "_ownerTabs.length - 1" in source and "tab < _ownerTabs.length" in source),
        ("short owner header scrollable while tab body remains Expanded",
         "LayoutBuilder(" in source and "SingleChildScrollView(" in source and
         "constraints.maxHeight * 0.28" in source and "Expanded(" in source),
        ("actual Flutter regression covers four tabs and window resizing",
         all(term in widget_test for term in ["(1280, 900)", "(920, 640)",
            "(650, 430)", "(460, 310)", "[0, 1, 2, 3]", "takeException()"])),
        ("mock resize regression rejects network calls and signing",
         "expect(requests, 0)" in widget_test and "Resizing must not sign" in widget_test),
    ]


def validate_manifest(manifest, read_bytes=None, verbose=False):
    errors = []
    if manifest.get("version") != "10.24.1.1" or manifest.get("source_zip_sha256") != BASE_SHA:
        errors.append("source identity mismatch")
    if manifest.get("source_file_count") != BASE_COUNT:
        errors.append("source file count mismatch")
    if manifest.get("manifest_excluded_from_self_check") != SELF:
        errors.append("invalid manifest self exclusion")
    if set(manifest.get("modified_from_source", {})) != MODIFIED:
        errors.append("unexpected baseline modifications")
    if set(manifest.get("delta_path_names", [])) != ((MODIFIED | ADDED) - {SELF}):
        errors.append("unexpected delta inventory")
    if manifest.get("missing_or_removed_files") != []:
        errors.append("unexpected removed files")
    sections = {}
    for group in ("delta", "retained"):
        rows = manifest.get(group)
        if not isinstance(rows, list):
            errors.append("missing or malformed " + group)
            continue
        paths = [row.get("path") for row in rows]
        if len(set(paths)) != len(paths):
            errors.append("duplicate paths in " + group)
        exact = eol = failed = 0
        for row in rows:
            ok, mode, path = row_state(row, read_bytes)
            exact += bool(ok and mode == "EXACT")
            eol += bool(ok and mode == "EOL")
            failed += not ok
            if verbose and (group == "delta" or not ok):
                print(f'{"PASS" if ok else "FAIL"} {mode}: {path}')
        if verbose:
            print(f"{group}: exact={exact} EOL={eol} failed={failed} total={len(rows)}")
        if failed:
            errors.append(group + " contains invalid file checksums")
        sections[group] = set(paths)
    if sections.get("delta") != ((MODIFIED | ADDED) - {SELF}):
        errors.append("unexpected delta paths")
    if SELF in sections.get("retained", set()):
        errors.append("self manifest listed in retained")
    if sections.get("delta", set()) & sections.get("retained", set()):
        errors.append("overlapping inventories")
    if len(sections.get("retained", set())) != BASE_COUNT - len(MODIFIED):
        errors.append("incomplete protected baseline")
    source_original = manifest.get("modified_from_source", {})
    for path in MODIFIED:
        if not isinstance(source_original.get(path), str) or len(source_original[path]) != 64:
            errors.append("missing original SHA256: " + path)
    # The prior version's delivery/history files stay under unchanged retained hashes.
    for rel in ("docs/phase10_impl24_1_delivery_manifest.json",
                "docs/phase10_impl24_1_manifest_history.json",
                "docs/phase10_impl24_delivery_manifest.json"):
        if rel not in sections.get("retained", set()):
            errors.append("missing historical audit file: " + rel)
    return errors


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check-delivery", action="store_true")
    args = parser.parse_args()
    checks = structural_checks()
    for title, ok in checks:
        print(("PASS" if ok else "FAIL") + ": " + title)
    print(f"impl24.1.1 structural: {sum(ok for _, ok in checks)}/{len(checks)}")
    errors = [] if all(ok for _, ok in checks) else ["failed structural checks"]
    if args.check_delivery:
        manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
        errors.extend(validate_manifest(manifest, verbose=True))
    for error in errors:
        print("FAIL: " + error)
    if errors:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
