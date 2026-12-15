#!/usr/bin/env python3
"""Verify the impl26 incremental and the byte-exact 6572 r2 contract offline."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
CONTRACT = ROOT / 'docs/faucet6572_contract'
MANIFEST = 'docs/phase10_impl26_delivery_manifest.json'
FROZEN = {
    'SCAVIUM_Faucet_Impl26_CONTRATO_OWNER_ECONOMICO_Corte6572.md': '9e292cfa66df0207ecba84963f674a98275126c023fac66905d2a7119b7df973',
    'SCAVIUM_Faucet_Impl26_FIXTURES_OWNER_ECONOMICO_Corte6572.json': 'e40d24579d9a8bcc09fc14ce9303f97056cd0ad4c1abe940dfd757b77a0acadd',
    'verify_contract_6572_fixtures.py': 'c095106339432db3055939d3baed45b1ee32bc7009deb0e2e380cbf1005b4078',
}
BASE = '1bc12992e7dc73137f5845944db5795381dab0891418851accdc3ac2f76d5192'

def sha(data):
    return hashlib.sha256(data).hexdigest()

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check-delivery', action='store_true')
    parser.add_argument('--base-zip', type=Path)
    args = parser.parse_args()
    errors = []
    def check(ok, label):
        print(('PASS: ' if ok else 'FAIL: ') + label)
        if not ok:
            errors.append(label)
    for name, digest in FROZEN.items():
        p = CONTRACT / name
        check(p.is_file() and sha(p.read_bytes()) == digest, 'frozen bytes ' + name)
    if not errors:
        result = subprocess.run([sys.executable, str(CONTRACT / 'verify_contract_6572_fixtures.py')], cwd=CONTRACT)
        check(result.returncode == 0, 'normative fixture verifier')
    if args.base_zip:
        check(sha(args.base_zip.read_bytes()) == BASE, 'original base ZIP')
    if args.check_delivery:
        data = json.loads((ROOT / MANIFEST).read_text(encoding='utf-8'))
        check(data.get('version') == 'phase10-impl26' and data.get('base_sha256') == BASE and data.get('contract_sha256') == next(iter(FROZEN.values())), 'delivery identity')
        entries = data['files']
        seen = set()
        for entry in entries:
            name = entry['path']
            path = PurePosixPath(name)
            valid = (not path.is_absolute() and '\\' not in name and ':' not in name and '..' not in path.parts and str(path) == name and name != MANIFEST and name not in seen and path.parts[0] in ('lib','test','docs','tool','.agent'))
            p = ROOT / name
            check(valid and p.is_file() and p.resolve().is_relative_to(ROOT) and sha(p.read_bytes().replace(b'\r\n', b'\n')) == entry['sha256_lf'], 'delivery ' + name)
            seen.add(name)
        check(len(seen) == len(entries) and len(seen) > 0 and 'tool/verify_phase10_impl26_contract.py' in seen, 'manifest path uniqueness and verifier included')
        print(f'Delivery entries: {len(entries)}; errors: {len(errors)}')
    return int(bool(errors))

if __name__ == '__main__':
    raise SystemExit(main())
