"""Package an existing Linux Flutter Release bundle; no build or installation."""
import argparse
import gzip
import hashlib
import os
import stat
import tarfile
import tempfile
from pathlib import Path

REQUIRED = ('scavium_wallet', 'lib/libapp.so', 'lib/libflutter_linux_gtk.so', 'data/icudtl.dat')
TOP = {'scavium_wallet', 'lib', 'data'}


def inventory(bundle):
    if not bundle.is_dir() or bundle.is_symlink() or {p.name for p in bundle.iterdir()} != TOP:
        raise ValueError('Expected complete CMake release bundle')
    paths = sorted(bundle.rglob('*'), key=lambda p: p.relative_to(bundle).as_posix())
    for path in paths:
        mode = path.lstat().st_mode
        if not (stat.S_ISDIR(mode) or stat.S_ISREG(mode)) or path.is_symlink():
            raise ValueError('Bundle contains unsupported file type')
        if any(part in ('.git', 'key.properties') or part.lower().endswith(('.jks', '.pfx', '.keystore', '.pem', '.key'))
               for part in path.relative_to(bundle).parts):
            raise ValueError('Unexpected sensitive-looking file')
    for name in REQUIRED:
        path = bundle / name
        if not path.is_file() or path.stat().st_size == 0:
            raise ValueError('Missing required release output')
    if not (bundle / 'scavium_wallet').stat().st_mode & stat.S_IXUSR:
        raise ValueError('Linux runner is not executable')
    assets = bundle / 'data/flutter_assets'
    if not assets.is_dir() or not any(p.is_file() for p in assets.rglob('*')):
        raise ValueError('Missing Flutter assets')
    return paths


def package(bundle, archive):
    if archive.exists() or archive.is_symlink() or archive.resolve().is_relative_to(bundle.resolve()):
        raise ValueError('Output exists or is within source bundle')
    paths = inventory(bundle)
    archive.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='.linux-stage-', dir=archive.parent) as temp:
        staged = Path(temp) / 'bundle.tar.gz'
        with staged.open('wb') as raw, gzip.GzipFile(filename='', mode='wb', fileobj=raw, mtime=0) as compressed, tarfile.open(fileobj=compressed, mode='w|', format=tarfile.PAX_FORMAT) as tar:
            for path in paths:
                name = 'scavium-wallet-linux/' + path.relative_to(bundle).as_posix()
                info = tar.gettarinfo(str(path), arcname=name)
                info.uid = info.gid = info.mtime = 0
                info.uname = info.gname = ''
                info.pax_headers = {}
                if info.isdir():
                    info.mode = 0o755
                    tar.addfile(info)
                elif info.isfile():
                    info.mode = 0o755 if info.mode & 0o111 else 0o644
                    with path.open('rb') as data:
                        tar.addfile(info, data)
                else:
                    raise ValueError('Bundle changed while packaging')
        # Verify gzip/tar can be read; exact file names and sizes, no links.
        with tarfile.open(staged, 'r:gz') as tar:
            members = tar.getmembers()
            expected_names = ['scavium-wallet-linux/' + p.relative_to(bundle).as_posix() for p in paths]
            if [m.name for m in members] != expected_names or any(not (m.isfile() or m.isdir()) for m in members):
                raise ValueError('Archive inventory mismatch')
            for path, member in zip(paths, members):
                if member.isfile():
                    with tar.extractfile(member) as incoming, path.open('rb') as original:
                        if hashlib.file_digest(incoming, 'sha256').digest() != hashlib.file_digest(original, 'sha256').digest():
                            raise ValueError('Archive content mismatch')
        with staged.open('rb') as file:
            digest = hashlib.file_digest(file, 'sha256').hexdigest()
        # Exclusive destination; never overwrite a previously retained artifact.
        with archive.open('xb') as target:
            try:
                with staged.open('rb') as source:
                    while chunk := source.read(1024 * 1024):
                        target.write(chunk)
            except BaseException:
                target.close()
                archive.unlink(missing_ok=True)
                raise
    return digest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--bundle', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    try:
        if os.name != 'posix':
            raise ValueError('Package Linux bundle on POSIX to preserve executable bits')
        digest = package(args.bundle, args.output)
    except (ValueError, OSError, tarfile.TarError):
        print('LINUX PACKAGE: NOT PASS (invalid bundle or destination)')
        return 1
    print('LINUX PACKAGE: PASS (archive integrity only)')
    print(f'SHA256: {digest}')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
