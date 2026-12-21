#!/usr/bin/env python3
"""Read-only integrity check of manual CI run 50689521924; not release authorization."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import stat
import tempfile
import zipfile

import release_assets_26_5_5 as matrix

RUN = "50689521924"
VERSION = "0.2.3+2"
DIGEST = "1e9d8b91f8553f7a6555eae281b389bdb91021e916ff4dceab9ebafa67e43f95"
LIMIT = 512 * 1024 * 1024


def verify_candidate(source, expected_digest=DIGEST):
    source = Path(source)
    if source.is_symlink() or not source.is_file():
        raise ValueError("candidate must be a regular ZIP")
    names = set(matrix.expected(VERSION)) | {matrix.MANIFEST, matrix.SUMS}
    with source.open("rb") as stream:
        if not stat.S_ISREG(os.fstat(stream.fileno()).st_mode):
            raise ValueError("not a regular file")
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
        if digest != expected_digest:
            raise ValueError("outer ZIP SHA256 mismatch; use the exact candidate of run " + RUN)
        stream.seek(0)
        with zipfile.ZipFile(stream) as archive, tempfile.TemporaryDirectory(prefix="scavium-ci-candidate-") as temp:
            items = archive.infolist()
            if len(items) != len(names) or {i.filename for i in items} != names:
                raise ValueError("candidate inventory mismatch")
            if sum(i.file_size for i in items) > LIMIT:
                raise ValueError("candidate size limit exceeded")
            target = Path(temp)
            for item in items:
                mode = item.external_attr >> 16
                if item.is_dir() or stat.S_IFMT(mode) not in (0, stat.S_IFREG) or item.flag_bits & 1:
                    raise ValueError("unsafe ZIP entry")
                with archive.open(item) as inp, (target / item.filename).open("xb") as out:
                    shutil.copyfileobj(inp, out)
            matrix.verify(target, VERSION)
            assets = matrix.entries_for(target, sorted(names))
        stream.seek(0)
        if hashlib.file_digest(stream, "sha256").hexdigest() != digest:
            raise ValueError("candidate changed during verification")
    return {"status": "PASS", "scope": "exact ZIP and schema4 asset integrity only",
            "ci_run": RUN, "version": VERSION, "zip_sha256": digest, "assets": assets,
            "signature_independently_verified": False, "runtime_verified": False,
            "release_authorized": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("zip", type=Path)
    args = parser.parse_args()
    try:
        print(json.dumps(verify_candidate(args.zip), indent=2))
    except (OSError, ValueError, RuntimeError, zipfile.BadZipFile) as exc:
        print("NOT PASS:", str(exc))
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
