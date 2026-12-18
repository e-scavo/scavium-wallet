"""Prepare the JS-only Flutter web build for safe, cache-versioned deployment."""
import argparse
import hashlib
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]
RETIRE = ROOT / 'deploy/wallet-web/retire_flutter_service_worker.js'
ENTRYPOINTS = ('flutter_bootstrap.js', 'captcha_bridge.js')


def normalize_bootstrap(bootstrap: str) -> str:
    """Accept the pinned SDK's empty Wasm dry-run descriptor, not Wasm builds."""
    matches = list(re.finditer(r'^\s*_flutter\.buildConfig\s*=\s*', bootstrap, re.MULTILINE))
    if len(matches) != 1:
        raise ValueError('Expected exactly one compiled Flutter build configuration')
    start = matches[0].end()
    config, length = json.JSONDecoder().raw_decode(bootstrap[start:])
    end = start + length
    if not bootstrap[end:].lstrip().startswith(';') or not isinstance(config, dict):
        raise ValueError('Invalid compiled Flutter build configuration')
    builds = config.get('builds')
    if not isinstance(builds, list) or not all(isinstance(b, dict) for b in builds):
        raise ValueError('Invalid Flutter build descriptors')
    # Flutter 3.41.5 emits {} for the optional Wasm dry run. The empty
    # descriptor is not an executable build; remove it from published JS.
    executable = [b for b in builds if b != {}]
    if (len(executable) != 1 or len(builds) - len(executable) > 1
            or executable[0].get('compileTarget') != 'dart2js'
            or executable[0].get('mainJsPath') != 'main.dart.js'
            or 'mainWasmPath' in executable[0]
            or 'jsSupportRuntimePath' in executable[0]):
        raise ValueError('Expected JS-only Flutter build')
    if builds == executable:
        return bootstrap
    config['builds'] = executable
    return bootstrap[:start] + json.dumps(config, separators=(',', ':'), ensure_ascii=False) + bootstrap[end:]


def prepare(directory: pathlib.Path) -> str:
    resources = ('index.html', 'main.dart.js', *ENTRYPOINTS, 'manifest.json', 'version.json')
    for resource in resources:
        if not (directory / resource).is_file() or not (directory / resource).stat().st_size:
            raise ValueError(f'Missing build resource: {resource}')
    if not (directory / 'assets').is_dir() or not (directory / 'canvaskit').is_dir():
        raise ValueError('Missing assets or canvaskit')
    bootstrap_path = directory / 'flutter_bootstrap.js'
    original_bootstrap = bootstrap_path.read_bytes()
    bootstrap = original_bootstrap.decode('utf-8')
    if 'main.dart.js?release=' not in bootstrap or '{{flutter' in bootstrap:
        raise ValueError('Expected compiled 26.2.5 bootstrap')
    normalized_bootstrap = normalize_bootstrap(bootstrap).encode('utf-8')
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
        data = normalized_bootstrap if resource == 'flutter_bootstrap.js' else path.read_bytes()
        digest.update(hashlib.sha256(data).digest())
    digest.update(hashlib.sha256(RETIRE.read_bytes()).digest())
    release = digest.hexdigest()
    for entry in ENTRYPOINTS:
        index = index.replace(f'src="{entry}"', f'src="{entry}?release={release}"')
    if normalized_bootstrap != original_bootstrap:
        bootstrap_path.write_bytes(normalized_bootstrap)
    index_path.write_bytes(index.encode('utf-8'))
    (directory / 'flutter_service_worker.js').write_bytes(RETIRE.read_bytes())
    (directory / 'wallet-release.txt').write_bytes((release + '\n').encode('ascii'))
    return release


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', nargs='?', default='build/web', type=pathlib.Path)
    args = parser.parse_args()
    print('WEB RELEASE:', prepare(args.directory))
