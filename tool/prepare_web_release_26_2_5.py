"""Prepare the JS-only Flutter web build for safe, cache-versioned deployment."""
import argparse
import hashlib
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]
RETIRE = ROOT / 'deploy/wallet-web/retire_flutter_service_worker.js'
ENTRYPOINTS = ('flutter_bootstrap.js', 'captcha_bridge.js')


def prepare(directory: pathlib.Path) -> str:
    resources = ('index.html', 'main.dart.js', *ENTRYPOINTS, 'manifest.json', 'version.json')
    for resource in resources:
        if not (directory / resource).is_file() or not (directory / resource).stat().st_size:
            raise ValueError(f'Missing build resource: {resource}')
    if not (directory / 'assets').is_dir() or not (directory / 'canvaskit').is_dir():
        raise ValueError('Missing assets or canvaskit')
    bootstrap = (directory / 'flutter_bootstrap.js').read_text(encoding='utf-8')
    if 'main.dart.js?release=' not in bootstrap or '{{flutter' in bootstrap:
        raise ValueError('Expected compiled 26.2.5 bootstrap')
    match = re.search(r'_flutter\.buildConfig\s*=\s*(\{[^\n]*\});', bootstrap)
    if not match:
        raise ValueError('Missing compiled Flutter build configuration')
    builds = json.loads(match.group(1)).get('builds', [])
    if not builds or any(b.get('compileTarget') != 'dart2js' or b.get('mainJsPath') != 'main.dart.js' for b in builds):
        raise ValueError('Expected JS-only Flutter build')
    index_path = directory / 'index.html'
    index = index_path.read_text(encoding='utf-8')
    for entry in ENTRYPOINTS:
        pattern = rf'src="{re.escape(entry)}(?:\?release=[a-f0-9]{{64}})?"'
        index, count = re.subn(pattern, f'src="{entry}"', index)
        if count != 1:
            raise ValueError(f'Unexpected index reference: {entry}')
    digest = hashlib.sha256()
    digest.update(index.encode())
    # Include every output asset, including fonts, CanvasKit and icons.
    for path in sorted(directory.rglob('*')):
        if path.is_symlink():
            raise ValueError(f'Unexpected symlink in build: {path}')
        if not path.is_file():
            continue
        resource = path.relative_to(directory).as_posix()
        if resource in ('index.html', 'flutter_service_worker.js', 'wallet-release.txt'):
            continue
        digest.update(resource.encode() + b'\0')
        digest.update(hashlib.sha256(path.read_bytes()).digest())
    digest.update(hashlib.sha256(RETIRE.read_bytes()).digest())
    release = digest.hexdigest()
    for entry in ENTRYPOINTS:
        index = index.replace(f'src="{entry}"', f'src="{entry}?release={release}"')
    index_path.write_bytes(index.encode('utf-8'))
    (directory / 'flutter_service_worker.js').write_bytes(RETIRE.read_bytes())
    (directory / 'wallet-release.txt').write_text(release + '\n', encoding='ascii')
    return release


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', nargs='?', default='build/web', type=pathlib.Path)
    args = parser.parse_args()
    print('WEB RELEASE:', prepare(args.directory))
