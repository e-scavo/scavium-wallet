#!/usr/bin/env python3
"""Resolve one deterministic release version in the ephemeral CI checkout."""
import argparse
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import tempfile

# Anchored to the actual published v0.2.4+2, Release workflow run #14.
BASE_TAG = (0, 2, 4)
BASE_RUN = 14
BASE_BUILD = 2
LIMIT = 65535
NUM = r"(?:0|[1-9][0-9]*)"
SEM = rf"{NUM}\.{NUM}\.{NUM}"
VERSION = re.compile(rf"({SEM})\+({NUM})")
TAG = re.compile(rf"v({SEM})")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def parse_version(value):
    m = VERSION.fullmatch(value)
    require(m is not None, "invalid pubspec version")
    parts = tuple(map(int, m[1].split(".")))
    build = int(m[2])
    require(all(v <= LIMIT for v in parts) and 1 <= build <= LIMIT,
            "version exceeds MSIX limits")
    return parts, build


def resolve(current, env, event):
    parts, build = parse_version(current)
    kind = env.get("GITHUB_EVENT_NAME")
    ref = env.get("GITHUB_REF", "")
    require(kind in ("push", "workflow_dispatch"), "unsupported CI event")
    if kind == "workflow_dispatch" and ref.startswith("refs/heads/"):
        require(ref != "refs/heads/", "missing branch")
        return parts, build
    match = TAG.fullmatch(ref.removeprefix("refs/tags/"))
    require(ref.startswith("refs/tags/") and match is not None, "invalid release tag")
    require(env.get("GITHUB_REF_NAME") == ref[len("refs/tags/"):], "tag identity mismatch")
    if kind == "push":
        require(event.get("ref") == ref and event.get("created") is True
                and event.get("deleted") is False and event.get("forced") is False,
                "not a newly pushed release tag")
    selected = tuple(map(int, match[1].split(".")))
    require(selected > BASE_TAG and selected >= parts, "historical or downgraded tag")
    raw_run = env.get("GITHUB_RUN_NUMBER", "")
    require(re.fullmatch(r"[1-9][0-9]*", raw_run) is not None, "invalid workflow run number")
    build_number = BASE_BUILD + int(raw_run) - BASE_RUN
    require(all(v <= LIMIT for v in selected) and BASE_BUILD < build_number <= LIMIT,
            "release run/version is outside supported range")
    require(build <= build_number, "checkout build is higher than CI-assigned build")
    return selected, build_number


def verify_latest(ref, output):
    tags = []
    for line in output.splitlines():
        fields = line.split("\t")
        require(len(fields) == 2, "invalid remote tag inventory")
        name = fields[1]
        m = TAG.fullmatch(name.removeprefix("refs/tags/"))
        if name.startswith("refs/tags/") and m:
            tags.append((tuple(map(int, m[1].split("."))), name))
    require(any(name == ref for _, name in tags), "release tag missing remotely")
    require(max(tags)[1] == ref, "a newer release tag already exists")


def layout(data):
    text = data.decode("utf-8")
    require("\r" not in text.replace("\r\n", ""), "invalid line endings")
    lines = text.splitlines(keepends=True)
    top = [i for i, line in enumerate(lines) if re.match(r"^version\s*:", line)]
    sections = [i for i, line in enumerate(lines) if re.match(r"^msix_config\s*:", line)]
    require(len(top) == len(sections) == 1, "expected exactly one version and MSIX section")
    section = sections[0]
    require(lines[section].rstrip("\r\n") == "msix_config:", "unsupported MSIX section syntax")
    end = next((i for i in range(section + 1, len(lines))
                if re.match(r"^[^\s#]", lines[i])), len(lines))
    msix = [i for i, line in enumerate(lines) if re.match(r"^[ \t]+msix_version\s*:", line)]
    require(len(msix) == 1 and section < msix[0] < end, "expected one MSIX version in its section")
    v = re.fullmatch(r"version: (" + VERSION.pattern + r")(\r?\n)?", lines[top[0]])
    m = re.fullmatch(r"  msix_version: (" + SEM + rf"\.{NUM}" + r")(\r?\n)?", lines[msix[0]])
    require(v is not None and m is not None, "unsupported version field syntax")
    return lines, top[0], msix[0], v[1]


def synchronize(data, env, event):
    lines, vi, mi, current = layout(data)
    parts, build = resolve(current, env, event)
    sem = ".".join(map(str, parts))
    version, msix = f"{sem}+{build}", f"{sem}.{build}"
    for i, prefix, value in ((vi, "version: ", version), (mi, "  msix_version: ", msix)):
        eol = "\r\n" if lines[i].endswith("\r\n") else "\n" if lines[i].endswith("\n") else ""
        lines[i] = prefix + value + eol
    return "".join(lines).encode("utf-8"), version, msix


def write_atomic(path, data):
    mode = stat.S_IMODE(path.stat().st_mode)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as temp:
        name = Path(temp.name)
        try:
            temp.write(data)
            temp.flush()
            os.fsync(temp.fileno())
            temp.close()
            os.chmod(name, mode)
            os.replace(name, path)
        finally:
            name.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pubspec", default=Path("pubspec.yaml"), type=Path)
    parser.add_argument("--require-latest-tag", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    try:
        require(not args.pubspec.is_symlink(), "pubspec symlink refused")
        env = os.environ
        event = json.loads(Path(env["GITHUB_EVENT_PATH"]).read_text(encoding="utf-8"))
        before = args.pubspec.read_bytes()
        after, version, msix = synchronize(before, env, event)
        if args.require_latest_tag and env.get("GITHUB_EVENT_NAME") == "push":
            result = subprocess.run(["git", "ls-remote", "--tags", "--refs", "origin"],
                                    check=True, capture_output=True, text=True, timeout=60)
            verify_latest(env["GITHUB_REF"], result.stdout)
        if args.check:
            require(before == after, "CI versions not synchronized")
        elif before != after:
            write_atomic(args.pubspec, after)
        print(f"CI RELEASE VERSION: {version}; MSIX: {msix}")
        return 0
    except (ValueError, KeyError, OSError, subprocess.SubprocessError) as exc:
        # Never output event payloads, remote URLs, credentials or subprocess stderr.
        print("CI RELEASE VERSION: FAIL - " + (str(exc) if isinstance(exc, ValueError) and not isinstance(exc, json.JSONDecodeError) else type(exc).__name__))
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
