#!/usr/bin/env python3
"""Read-only delivery verifier: exact bytes or declared UTF-8 newline equivalence.

Never normalizes binary files, edits source, or rewrites historical hashes.
A historical manifest may declare its own textual scope (impl19 only).
"""
import argparse
import hashlib
import json
import re
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[1]
HEX = re.compile(r"^[0-9a-f]{64}$")


def sha(data):
    return hashlib.sha256(data).hexdigest()


def lf(data):
    data.decode("utf-8", errors="strict")
    if b"\0" in data:
        raise ValueError("NUL in declared text")
    result = data.replace(b"\r\n", b"\n")
    if b"\r" in result:
        raise ValueError("unsupported standalone CR")
    return result


def matches(data, entry, strict=False, legacy_text=False):
    digest = entry["sha256"]
    size = entry["size"]
    if not isinstance(digest, str) or not HEX.fullmatch(digest):
        raise ValueError("invalid manifest digest")
    if type(size) is not int or size < 0:
        raise ValueError("invalid manifest size")
    kind = entry.get("kind", "text" if legacy_text else "binary")
    if kind not in {"text", "binary"}:
        raise ValueError("invalid file kind")
    if len(data) == size and sha(data) == digest:
        return "EXACT"
    if strict or kind != "text":
        return "FAIL"
    normalized = lf(data)
    normalized_digest = entry.get("normalized_sha256", digest if legacy_text else None)
    normalized_size = entry.get("normalized_size", size if legacy_text else None)
    if (not isinstance(normalized_digest, str) or not HEX.fullmatch(normalized_digest)
            or type(normalized_size) is not int or normalized_size < 0):
        raise ValueError("invalid normalized manifest digest or size")
    return ("EOL" if len(normalized) == normalized_size and sha(normalized) == normalized_digest
            else "FAIL")


def verify(root, manifest_path, strict=False):
    root = Path(root).resolve()
    manifest_path = Path(manifest_path).resolve()
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    # Historical impl19 verifier explicitly required every manifest file to
    # be UTF-8 with LF. Only that known version has this compatibility mode.
    legacy_text = (manifest.get("project") == "SCAVIUM Wallet Flutter"
                   and manifest.get("phase") == "10"
                   and manifest.get("implementation") == "19"
                   and manifest_path.name == "phase10_impl19_delivery_manifest.json")
    entries = manifest["files"]
    if not isinstance(entries, list) or not entries:
        raise ValueError("manifest has no files")
    counts = {"EXACT": 0, "EOL": 0, "FAIL": 0}
    seen = set()
    for entry in entries:
        name = entry.get("path", "<invalid>")
        try:
            if not isinstance(name, str) or "\\" in name:
                raise ValueError("invalid path")
            rel = PurePosixPath(name)
            if (rel.is_absolute() or ".." in rel.parts or str(rel) != name
                    or ":" in name or name in seen or not rel.parts):
                raise ValueError("invalid or duplicate path")
            seen.add(name)
            path = root.joinpath(*rel.parts)
            if (not path.resolve().is_relative_to(root)
                    or path.resolve() == manifest_path
                    or any(root.joinpath(*rel.parts[:i]).is_symlink()
                           for i in range(1, len(rel.parts)+1))):
                raise ValueError("unsafe path")
            if entry["action"] not in {"added", "modified"}:
                raise ValueError("invalid action")
            status = matches(path.read_bytes(), entry, strict, legacy_text)
        except (OSError, ValueError, KeyError, TypeError):
            status = "FAIL"
        counts[status] += 1
        print(f"{'PASS '+status if status != 'FAIL' else 'FAIL'}: {name}")
    print(f"Exact: {counts['EXACT']}")
    print(f"EOL only: {counts['EOL']}")
    print(f"Failed: {counts['FAIL']}")
    print(f"Total: {counts['EXACT']+counts['EOL']}/{len(entries)}")
    return int(counts["FAIL"] != 0)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("--strict", action="store_true", help="require exact bytes")
    args = parser.parse_args()
    return verify(ROOT, args.manifest, args.strict)


if __name__ == "__main__":
    raise SystemExit(main())
