#!/usr/bin/env python3
"""Compile the pinned SCAVIUM ERC-20 template using LOCAL solc 0.8.30.

No network connections or private keys. Requires an independently installed
and trusted `solc` 0.8.30 binary. Output is an *untrusted user-supplied*
artifact until independently compared with a trusted reproducible build.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'contracts' / 'ScaviumFixedSupplyERC20.sol'
CONTRACT = 'ScaviumFixedSupplyERC20'
SOLC_VERSION = '0.8.30'


def compile_artifact(solc: str, source: bytes) -> dict:
    version = subprocess.run([solc, '--version'], capture_output=True, text=True, check=True, timeout=15).stdout
    if not re.search(r'Version:\s*0\.8\.30\+commit\.[0-9a-f]{8}', version):
        raise ValueError('Exactly solc 0.8.30 official release is required')
    # Windows checkouts may use CRLF; pin the normalized LF source bytes.
    source = source.replace(b'\r\n', b'\n')
    if b'\r' in source:
        raise ValueError('Unexpected source line endings')
    source_text = source.decode('utf-8', 'strict')
    inp = {'language': 'Solidity', 'sources': {SOURCE.name: {'content': source_text}}, 'settings': {
        'optimizer': {'enabled': True, 'runs': 200},
        'evmVersion': 'paris',
        'metadata': {'bytecodeHash': 'none'},
        'outputSelection': {'*': {'*': ['abi', 'evm.bytecode.object']}}
    }}
    proc = subprocess.run([solc, '--standard-json'], input=json.dumps(inp), capture_output=True,
                          text=True, timeout=120, check=True)
    # Some solc wrappers print informational lines preceding the JSON.
    output = json.loads(proc.stdout[proc.stdout.index('{'):])
    problems = [error.get('formattedMessage', 'compiler error') for error in output.get('errors', [])
                if error.get('severity') == 'error']
    if problems:
        raise ValueError('Solidity compilation failed: ' + '; '.join(problems[:3]))
    compiled = output['contracts'][SOURCE.name][CONTRACT]
    bytecode = compiled['evm']['bytecode']['object']
    if not re.fullmatch(r'[a-fA-F0-9]{100,100000}', bytecode) or len(bytecode) % 2:
        raise ValueError('Invalid or excessively large constructor bytecode')
    return {
        'format': 'scavium_erc20_creation_v1',
        'template': CONTRACT,
        'compiler': SOLC_VERSION,
        'evm_version': 'paris',
        'source_sha256': hashlib.sha256(source).hexdigest(),
        'bytecode_sha256': hashlib.sha256(bytes.fromhex(bytecode)).hexdigest(),
        'creation_bytecode': '0x' + bytecode.lower(),
        'abi': compiled['abi'],
        'warning': 'Reproduce compilation and compare bytecode hash before signing. An artifact is not a security audit.'
    }


def verify_artifact(solc: str, supplied: Path) -> dict:
    """Independently recompile local pinned source; never trust JSON checksums.

    This checks reproducibility, not contract security. It neither edits the
    supplied file nor needs private keys or a network connection.
    """
    reference = compile_artifact(solc, SOURCE.read_bytes())
    claimed = json.loads(supplied.read_text(encoding='utf-8'))
    if not isinstance(claimed, dict):
        raise ValueError('Artifact must be a JSON object')
    for key in ('format', 'template', 'compiler', 'evm_version',
                'source_sha256', 'bytecode_sha256', 'creation_bytecode', 'abi'):
        if claimed.get(key) != reference[key]:
            raise ValueError(f'Artifact does not match local pinned build: {key}')
    return reference


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--solc', default='solc', help='Path to trusted solc 0.8.30 binary')
    parser.add_argument('--output', type=Path, default=ROOT / 'build' / 'ScaviumFixedSupplyERC20.artifact.json')
    parser.add_argument('--verify-artifact', type=Path, help=(
        'Recompile pinned source and compare supplied artifact; NEVER write or deploy'))
    args = parser.parse_args()
    try:
        if args.verify_artifact is not None:
            reference = verify_artifact(args.solc, args.verify_artifact)
            print('PASS: artifact matches independently recompiled local template')
            print('Source SHA256:', reference['source_sha256'])
            print('Bytecode SHA256:', reference['bytecode_sha256'])
            return 0
        artifact = compile_artifact(args.solc, SOURCE.read_bytes())
    except (OSError, ValueError, KeyError, json.JSONDecodeError,
            subprocess.SubprocessError) as err:
        print(f'Build failed (no output written): {err}', file=sys.stderr)
        return 1
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(artifact, sort_keys=True, indent=2) + '\n', encoding='utf-8')
    print('Artifact:', args.output)
    print('Source SHA256:', artifact['source_sha256'])
    print('Bytecode SHA256:', artifact['bytecode_sha256'])
    print('Do not deploy until the artifact is independently verified.')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
