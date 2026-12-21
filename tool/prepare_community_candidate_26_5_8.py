#!/usr/bin/env python3
"""Stage the exact verified CI candidate for smoke tests, without installing."""
import argparse
import json
from pathlib import Path
import shutil
import tempfile
import zipfile

import verify_community_candidate_26_5_7 as candidate
import release_assets_26_5_5 as matrix


def prepare(source, destination, expected=candidate.DIGEST):
    source, destination = Path(source), Path(destination)
    if source.is_symlink() or not source.is_file():
        raise ValueError("regular candidate ZIP required")
    if destination.exists() or destination.is_symlink():
        raise ValueError("use a new destination directory")
    # Verify a private stable copy; extraction never reads an unverified ZIP.
    with tempfile.TemporaryDirectory(prefix="scavium-prepare-") as temp:
        snapshot = Path(temp) / "candidate.zip"
        with source.open("rb") as inp, snapshot.open("xb") as out:
            size = source.stat().st_size
            if size > candidate.LIMIT:
                raise ValueError("ZIP size limit exceeded")
            remaining = candidate.LIMIT
            while chunk := inp.read(1024 * 1024):
                remaining -= len(chunk)
                if remaining < 0:
                    raise ValueError("ZIP size limit exceeded")
                out.write(chunk)
        receipt = candidate.verify_candidate(snapshot, expected)
        # Exclusive mkdir; cannot overwrite an existing installation or candidate.
        destination.mkdir(mode=0o700, parents=False, exist_ok=False)
        try:
            with zipfile.ZipFile(snapshot) as archive:
                for item in archive.infolist():
                    with archive.open(item) as inp, (destination / item.filename).open("xb") as out:
                        shutil.copyfileobj(inp, out)
            matrix.verify(destination, candidate.VERSION)
            names = sorted(set(matrix.expected(candidate.VERSION)) | {matrix.MANIFEST, matrix.SUMS})
            if matrix.entries_for(destination, names) != receipt["assets"]:
                raise ValueError("extracted bytes differ from verified assets")
        except Exception:
            # Remove only the new directory we created, not existing installations.
            shutil.rmtree(destination)
            raise
    receipt["scope"] = "exact CI ZIP and staged schema4 asset integrity only"
    receipt["staged"] = True
    receipt["installed"] = False
    return receipt


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("zip", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        print(json.dumps(prepare(args.zip, args.output), indent=2))
    except (OSError, ValueError, RuntimeError, zipfile.BadZipFile):
        print("NOT PASS: candidate staging rejected; check source SHA, inventory and fresh destination")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
