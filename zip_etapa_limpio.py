#!/usr/bin/env python3
"""Direct BSD tar ZIP creation with a shared, fail-closed manifest."""
import argparse
import fnmatch
import hashlib
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import time
import zipfile


def excluded(rel, patterns):
    name = rel.rsplit('/', 1)[-1].lower()
    return any(fnmatch.fnmatchcase(rel.lower() if '/' in p else name, p)
               for p in patterns)


def special(path):
    s = path.lstat()
    return stat.S_ISLNK(s.st_mode) or bool(getattr(s, 'st_file_attributes', 0) & 0x400)


def manifest(parent, roots, patterns):
    result = []
    def fail(error):
        raise error
    for root in roots:
        base = parent / root
        if not base.is_dir() or special(base):
            raise RuntimeError(f'Invalid source: {base}')
        for folder, dirs, files in os.walk(base, onerror=fail, followlinks=False):
            for name in sorted(dirs + files):
                path = Path(folder) / name
                rel = path.relative_to(parent).as_posix()
                if excluded(rel, patterns) or special(path):
                    if name in dirs:
                        dirs.remove(name)
                    continue
                if name in dirs:
                    continue
                if not stat.S_ISREG(path.lstat().st_mode):
                    raise RuntimeError(f'Unsupported file: {rel}')
                if any(c in rel for c in '\r\n\\'):
                    raise RuntimeError(f'Unsupported filename: {rel!r}')
                result.append(rel)
        if not any(x.startswith(root + '/') for x in result):
            raise RuntimeError(f'Empty source: {root}')
    if len({x.casefold() for x in result}) != len(result):
        raise RuntimeError('Case-insensitive filename collision')
    return sorted(result)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('stage')
    parser.add_argument('--with-faucet', action='store_true')
    parser.add_argument('--dry-run', action='store_true')
    args = parser.parse_args()
    if not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9._-]{0,100}', args.stage) or args.stage.endswith('.'):
        parser.error('Invalid stage')
    wallet = Path(__file__).resolve().parent
    if wallet.name != 'scavium-wallet':
        raise RuntimeError('Install scripts in scavium-wallet')
    parent = wallet.parent
    roots = ['scavium-wallet'] + (['scavium-netgen'] if args.with_faucet else [])
    patterns = [s.strip().lower() for s in (wallet / 'zip_etapa_limpio.excludes').read_text(encoding='utf-8-sig').splitlines() if s.strip() and not s.lstrip().startswith('#')]
    destination = parent / 'scavium-wallet-seguimiento'
    output = destination / f'scavium-wallet-{args.stage}.zip'
    start = time.monotonic()
    names = manifest(parent, roots, patterns)
    print(f'Output: {output}\nSources: {", ".join(roots)}\nFiles: {len(names)}', flush=True)
    if args.dry_run:
        print('\n'.join(names))
        return
    tar = shutil.which('bsdtar') or (shutil.which('tar.exe') if os.name == 'nt' else None)
    if not tar:
        raise RuntimeError('BSD tar required (Ubuntu: sudo apt install libarchive-tools)')
    version = subprocess.check_output([tar, '--version'], text=True)
    if 'bsdtar' not in version.lower():
        raise RuntimeError('Expected BSD tar, not GNU tar')
    destination.mkdir(exist_ok=True)
    if not destination.is_dir() or special(destination):
        raise RuntimeError(f'Invalid destination: {destination}')
    with tempfile.TemporaryDirectory(prefix='.wallet-zip-', dir=destination) as tmp:
        archive = Path(tmp) / 'candidate.zip'
        listing = Path(tmp) / 'manifest.txt'
        listing.write_bytes(('\n'.join(names) + '\n').encode('utf-8'))
        subprocess.run([tar, '-c', '--format', 'zip', '-f', str(archive), '--no-recursion', '-T', str(listing)], cwd=parent, check=True)
        with zipfile.ZipFile(archive) as z:
            entries = z.infolist()
            if sorted(i.filename for i in entries) != names:
                raise RuntimeError('Archive manifest mismatch')
            if any(stat.S_ISLNK(i.external_attr >> 16) for i in entries):
                raise RuntimeError('Unexpected symbolic link in archive')
            bad = z.testzip()
            if bad is not None:
                raise RuntimeError(f'CRC failure: {bad}')
        digest = hashlib.sha256()
        with archive.open('rb') as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b''):
                digest.update(chunk)
        size = archive.stat().st_size
        os.replace(archive, output)
    print(f'OK: {output}\nBytes: {size}\nSHA-256: {digest.hexdigest()}\nSeconds: {time.monotonic()-start:.2f}')


if __name__ == '__main__':
    try:
        main()
    except (Exception, KeyboardInterrupt) as exc:
        print(f'ERROR: {exc}', file=sys.stderr)
        sys.exit(1)
