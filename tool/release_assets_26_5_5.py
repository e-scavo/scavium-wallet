"""Schema 4: same matrix; manifest is independent of GitHub draft/publication state."""
import argparse
import json
import shutil
import tempfile
from pathlib import Path

from release_assets_26_4 import (
    SPECS as LEGACY, VERSION, MANIFEST, SUMS, require, sha, regular,
    binary_name, read_report, report_projection, write_json,
)

SPECS = {
    **LEGACY,
    'linux-tar': ('linux', 'linux-x64', 'tar.gz', 'Linux x64 portable'),
    'linux-deb': ('linux', 'linux-amd64', 'deb', 'Linux amd64 DEB'),
}


def expected(version):
    require(isinstance(version, str) and VERSION.fullmatch(version), 'Invalid release version')
    result = {}
    for platform, (folder, suffix, ext, label) in SPECS.items():
        stem = f'scavium_wallet-{version}-{suffix}'
        result[f'{stem}.{ext}'] = (folder, platform, False, label)
        result[f'{stem}-report.json'] = (folder, platform, True, label)
    return result


def entries_for(directory, names):
    return [{'name': n, 'size': (directory / n).stat().st_size,
             'sha256': sha(directory / n)} for n in sorted(names)]


def manifest_for(version, entries):
    return {'name': 'SCAVIUM Wallet', 'version': version, 'publication_state': 'not asserted by asset manifest',
            'network_scope': 'TESTNET', 'schema': 4,
            'published_platforms': list(SPECS),
            'local_supported_only_platforms': ['web'],
            'checksum_file': SUMS, 'assets': entries,
            'verification_scope': 'byte integrity and build report consistency only; not signature or runtime validation'}


def sums_for(directory, names):
    return ''.join(f'{sha(directory / n)}  {n}\n' for n in sorted([*names, MANIFEST]))


def verify(directory, version):
    names = expected(version)
    require(directory.is_dir() and not directory.is_symlink(), 'Invalid release directory')
    require({p.name for p in directory.iterdir()} == set(names) | {MANIFEST, SUMS}, 'Wrong release inventory')
    require(all(regular(p) for p in directory.iterdir()), 'Unsafe or empty release file')
    require(json.loads((directory / MANIFEST).read_text(encoding='utf-8')) ==
            manifest_for(version, entries_for(directory, names)), 'Manifest mismatch')
    require((directory / SUMS).read_text(encoding='ascii') == sums_for(directory, names), 'Checksum mismatch')
    for name, (_, platform, is_report, label) in names.items():
        if is_report:
            require(json.loads((directory / name).read_text(encoding='utf-8')) ==
                    report_projection(version, platform, label, directory / binary_name(names, platform)),
                    'Sanitized report mismatch')


def assemble(source, output, version):
    names = expected(version)
    folders = {spec[0] for spec in names.values()}
    require(source.is_dir() and not source.is_symlink(), 'Invalid source')
    require({p.name for p in source.iterdir()} == folders, 'Wrong platform inventory')
    require(not output.exists() and not output.is_symlink() and
            not output.resolve().is_relative_to(source.resolve()), 'Unsafe destination')
    for folder in folders:
        path = source / folder
        require(path.is_dir() and not path.is_symlink(), 'Unsafe platform directory')
        require({p.name for p in path.iterdir()} == {n for n, s in names.items() if s[0] == folder},
                'Wrong platform assets')
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='.release-stage-', dir=output.parent) as temp:
        stage = Path(temp) / 'assets'
        stage.mkdir()
        # Copy every binary before reading its corresponding report.
        for name, (folder, _, is_report, _) in names.items():
            src = source / folder / name
            require(regular(src), 'Unsafe or empty input')
            if not is_report:
                shutil.copyfile(src, stage / name)
        for name, (folder, platform, is_report, label) in names.items():
            if is_report:
                write_json(stage / name, read_report(source / folder / name, version, platform, label,
                                                     stage / binary_name(names, platform)))
        write_json(stage / MANIFEST, manifest_for(version, entries_for(stage, names)))
        (stage / SUMS).write_text(sums_for(stage, names), encoding='ascii')
        verify(stage, version)
        require(not output.exists() and not output.is_symlink(), 'Destination exists')
        stage.rename(output)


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
    except (ValueError, OSError, UnicodeError, TypeError, KeyError):
        print('RELEASE ASSETS 26.5.5: NOT PASS')
        return 1
    print('RELEASE ASSETS 26.5.5: PASS (integrity only; no signature or runtime certification)')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
