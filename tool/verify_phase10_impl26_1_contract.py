#!/usr/bin/env python3
"""Offline verification of the impl26.1 delta and preserved r2 contract."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
BASE = '24420d139368e5948603f0e963af11e6c608c84c1c19eaf66a32958185ac868c'
OLD = 'docs/phase10_impl26_delivery_manifest.json'
MANIFEST = 'docs/phase10_impl26_1_delivery_manifest.json'

def sha(data):
    return hashlib.sha256(data).hexdigest()

def lf(data):
    return data.replace(b'\r\n', b'\n')

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check-delivery', action='store_true')
    parser.add_argument('--base-zip', type=Path)
    args = parser.parse_args()
    failures = []
    def check(ok, label):
        print(('PASS: ' if ok else 'FAIL: ') + label)
        if not ok:
            failures.append(label)
    check(subprocess.run([sys.executable, str(ROOT / 'tool/verify_phase10_impl26_contract.py')]).returncode == 0, 'frozen r2 and normative fixtures')
    check(sha((ROOT / OLD).read_bytes()) == 'f794dc406580723907c27d5be9e0b739709099afdd46167289397553a0d7d0cf', 'historical manifest unchanged')
    check(sha((ROOT / 'docs/phase10_impl26_faucet_acceptance_6572_1.md').read_bytes()) == '32732c1600322a9209a084f66951c340584eaf67c0779149e478d316f190bef1', 'original acceptance evidence bytes')
    if args.check_delivery or args.base_zip:
        data = json.loads((ROOT / MANIFEST).read_text(encoding='utf-8'))
        check(data['version'] == 'phase10-impl26.1' and data['base_sha256'] == BASE, 'delivery identity')
        seen = set()
        for entry in data['files']:
            name = entry['path']; path = PurePosixPath(name)
            valid = not path.is_absolute() and '..' not in path.parts and '\\' not in name and ':' not in name and str(path) == name and name not in seen and name != MANIFEST and path.parts[0] in ('lib','test','docs','tool','.agent')
            check(valid and (ROOT / name).is_file() and sha(lf((ROOT / name).read_bytes())) == entry['sha256_lf'], 'delta ' + name)
            seen.add(name)
        for entry in json.loads((ROOT / OLD).read_text(encoding='utf-8'))['files']:
            name = entry['path']
            if name not in seen:
                check((ROOT / name).is_file() and sha(lf((ROOT / name).read_bytes())) == entry['sha256_lf'], 'retained impl26 ' + name)
        if args.base_zip:
            check(sha(args.base_zip.read_bytes()) == BASE, 'exact base archive')
            with zipfile.ZipFile(args.base_zip) as z:
                count = 0; mismatches = []
                for info in z.infolist():
                    if info.is_dir(): continue
                    name = info.filename.removeprefix('scavium-wallet/')
                    if name in seen: continue
                    count += 1
                    p = ROOT / name
                    if not p.is_file() or p.read_bytes() != z.read(info): mismatches.append(name)
                check(not mismatches, f'{count} unchanged base files; differences: {mismatches}')
    print('RESULT: ' + ('FAIL' if failures else 'PASS'))
    return int(bool(failures))

if __name__ == '__main__':
    sys.exit(main())
