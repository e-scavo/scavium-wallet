#!/usr/bin/env python3
"""Check that every impl15 manifest file exists in a Wallet tree or complete ZIP.

This is a completeness check, NOT a hash/content check: `dart format` can
legitimately change files after an incremental has been applied. Do not treat
this as a substitute for Flutter tests or the historical static verifiers.
"""

import argparse
from pathlib import Path
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "docs" / "phase10_impl15_manifest.sha256"


def expected_paths():
    paths = []
    for number, line in enumerate(MANIFEST.read_text(encoding="utf-8").splitlines(), 1):
        value = line.strip()
        if not value or value.startswith("#"):
            continue
        parts = value.split(maxsplit=1)
        if len(parts) != 2 or len(parts[0]) != 64:
            raise ValueError(f"Manifest line {number}: invalid SHA256 entry")
        rel = parts[1].lstrip("*").replace("\\", "/")
        path = Path(rel)
        if path.is_absolute() or ".." in path.parts or not path.parts:
            raise ValueError(f"Manifest line {number}: unsafe path")
        paths.append(path.as_posix())
    if not paths or len(paths) != len(set(paths)):
        raise ValueError("Manifest empty or includes duplicate paths")
    return paths


def check_local(paths):
    missing = [p for p in paths if not (ROOT / p).is_file()]
    return missing


def check_zip(paths, zip_path):
    with zipfile.ZipFile(zip_path) as archive:
        damaged = archive.testzip()
        if damaged is not None:
            raise ValueError(f"Corrupt ZIP member: {damaged}")
        names = {name.replace("\\", "/").rstrip("/") for name in archive.namelist()}
    return [p for p in paths if p not in names and f"scavium-wallet/{p}" not in names]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--zip", dest="archive", type=Path, help="Optional full ZIP exported from the Wallet working tree")
    args = parser.parse_args()
    try:
        paths = expected_paths()
        local_missing = check_local(paths)
        if local_missing:
            print("FAIL: files missing from working tree:")
            for path in local_missing:
                print(f"  {path}")
            return 1
        print(f"PASS: {len(paths)}/{len(paths)} impl15 manifest files present in working tree")
        if args.archive is not None:
            zip_missing = check_zip(paths, args.archive)
            if zip_missing:
                print("FAIL: files missing from complete ZIP:")
                for path in zip_missing:
                    print(f"  {path}")
                return 1
            print(f"PASS: {len(paths)}/{len(paths)} impl15 manifest files present in complete ZIP")
        return 0
    except (OSError, ValueError, zipfile.BadZipFile) as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
