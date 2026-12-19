"""Assemble/verify a flat, exact draft release asset set. No signing or upload."""
import argparse
import hashlib
import json
import re
import shutil
import tempfile
from pathlib import Path

SPECS = {
    'android-apk': ('android', 'android-apk', 'apk', 'Android APK'),
    'android-bundle': ('android', 'android-bundle', 'aab', 'Android App Bundle'),
    'windows-msix': ('windows', 'windows', 'msix', 'Windows MSIX'),
}
MANIFEST = 'release-manifest.json'
SUMS = 'SHA256SUMS.txt'
VERSION = re.compile(r'[0-9]+\.[0-9]+\.[0-9]+\+[0-9]+\Z')


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(path):
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def regular(path):
    return not path.is_symlink() and path.is_file() and path.stat().st_size > 0


def expected(version):
    require(isinstance(version, str) and VERSION.fullmatch(version), 'Invalid release version')
    result = {}
    for platform, (directory, suffix, ext, label) in SPECS.items():
        stem = f'scavium_wallet-{version}-{suffix}'
        result[stem + '.' + ext] = (directory, platform, False, label)
        result[stem + '-report.json'] = (directory, platform, True, label)
    return result


def report_projection(version, platform, label, binary):
    return {'tool': 'scavium_wallet_build', 'platform': platform,
            'version': {'name': version.split('+')[0], 'build_number': int(version.split('+')[1]), 'full': version},
            'artifact': label, 'build_report_status': 'complete',
            'size_bytes': binary.stat().st_size, 'sha256': sha(binary)}


def binary_name(names, platform):
    return next(n for n, spec in names.items() if spec[1] == platform and not spec[2])


def read_report(path, version, platform, label, binary):
    data = json.loads(path.read_text(encoding='utf-8'))
    number = int(version.split('+')[1])
    require(isinstance(data, dict) and data.get('tool') == 'scavium_wallet_build'
            and data.get('platform') == platform and data.get('version') == {
                'name': version.split('+')[0], 'build_number': number, 'full': version}
            and data.get('missing_artifacts') == [], 'Build report identity or status mismatch')
    artifacts = data.get('artifacts')
    require(isinstance(artifacts, list) and all(isinstance(a, dict) and a.get('exists') is True
                                                for a in artifacts), 'Incomplete build report')
    published = [a for a in artifacts if a.get('release_published') is True]
    require(len(published) == 1 and published[0].get('label') == label,
            'Build report published artifact mismatch')
    # Publish only a fixed sanitized projection, never arbitrary report fields/paths.
    projection = report_projection(version, platform, label, binary)
    require(type(published[0].get('size_bytes')) is int and
            published[0]['size_bytes'] == projection['size_bytes'] and
            published[0].get('sha256') == projection['sha256'],
            'Build report digest or size mismatch')
    return projection


def write_json(path, data):
    path.write_text(json.dumps(data, indent=2, sort_keys=True) + '\n', encoding='utf-8')


def manifest_for(version, entries):
    return {'name': 'SCAVIUM Wallet', 'version': version,
            'draft': True, 'network_scope': 'TESTNET', 'schema': 2,
            'published_platforms': list(SPECS),
            'local_supported_only_platforms': ['web', 'windows', 'linux'],
            'checksum_file': SUMS, 'assets': entries,
            'verification_scope': 'byte integrity and build report consistency only; not signature or runtime validation'}


def assemble(source, output, version):
    names = expected(version)
    require(source.is_dir() and not source.is_symlink(), 'Invalid source directory')
    require(not output.exists() and not output.is_symlink(), 'Output must not exist')
    for directory in ('android', 'windows'):
        folder = source / directory
        require(folder.is_dir() and not folder.is_symlink(), 'Invalid platform directory')
        require({p.name for p in folder.iterdir()} ==
                {n for n, spec in names.items() if spec[0] == directory},
                'Missing or unexpected artifact in platform directory')
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='.release-stage-', dir=output.parent) as temp:
        stage = Path(temp) / 'assets'
        stage.mkdir()
        for name, (directory, platform, report, label) in names.items():
            src = source / directory / name
            require(regular(src), 'Missing, empty or unsafe input artifact')
            if report:
                write_json(stage / name, read_report(src, version, platform, label, stage / binary_name(names, platform)))
            else:
                shutil.copyfile(src, stage / name)
        entries = [{'name': n, 'size': (stage / n).stat().st_size, 'sha256': sha(stage / n)}
                   for n in sorted(names)]
        write_json(stage / MANIFEST, manifest_for(version, entries))
        (stage / SUMS).write_text(''.join(f'{sha(stage / n)}  {n}\n'
                                        for n in sorted([*names, MANIFEST])), encoding='ascii')
        verify(stage, version)
        require(not output.exists() and not output.is_symlink(), 'Output already exists')
        stage.rename(output)


def verify(directory, version):
    names = expected(version)
    require(directory.is_dir() and not directory.is_symlink(), 'Invalid release directory')
    require({p.name for p in directory.iterdir()} == set(names) | {MANIFEST, SUMS},
            'Missing or unexpected release file')
    require(all(regular(p) for p in directory.iterdir()), 'Empty or unsafe release file')
    manifest = json.loads((directory / MANIFEST).read_text(encoding='utf-8'))
    entries = [{'name': n, 'size': (directory / n).stat().st_size, 'sha256': sha(directory / n)}
               for n in sorted(names)]
    require(manifest == manifest_for(version, entries), 'Manifest identity or asset mismatch')
    sums = ''.join(f'{sha(directory / n)}  {n}\n' for n in sorted([*names, MANIFEST]))
    require((directory / SUMS).read_text(encoding='ascii') == sums, 'SHA256SUMS mismatch')
    for name, (_, platform, report, label) in names.items():
        if report:
            data = json.loads((directory / name).read_text(encoding='utf-8'))
            require(data == report_projection(version, platform, label, directory / binary_name(names, platform)),
                    'Sanitized report mismatch')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='operation', required=True)
    build = sub.add_parser('assemble')
    build.add_argument('--source', required=True, type=Path)
    build.add_argument('--output', required=True, type=Path)
    check = sub.add_parser('verify')
    check.add_argument('--directory', required=True, type=Path)
    for command in (build, check):
        command.add_argument('--version', required=True)
    args = parser.parse_args()
    try:
        if args.operation == 'assemble':
            assemble(args.source, args.output, args.version)
        else:
            verify(args.directory, args.version)
    except (ValueError, OSError, UnicodeError, TypeError):
        # Do not log paths or contents of arbitrary reports.
        print('RELEASE ASSETS: NOT PASS (invalid, missing, inconsistent or inaccessible files)')
        return 1
    print('RELEASE ASSETS: PASS (integrity only; no signature or runtime certification)')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
