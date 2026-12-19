"""Create both Linux packages from one validated x86-64 Flutter bundle."""
import argparse
import os
import shutil
import stat
import struct
import subprocess
import tempfile
from pathlib import Path

from package_linux_26_4 import inventory, package
from release_assets_26_4 import sha, write_json, require, VERSION, regular
from release_assets_26_5 import expected

ROOT = Path(__file__).resolve().parents[1]
APP = 'usr/lib/scavium-wallet'
LAUNCHER = 'usr/bin/scavium-wallet'
DESKTOP = 'usr/share/applications/scavium-wallet.desktop'
ICON = 'usr/share/icons/hicolor/512x512/apps/scavium-wallet.png'
LAUNCHER_TEXT = '#!/bin/sh\nexec /usr/lib/scavium-wallet/scavium_wallet "$@"\n'
DESKTOP_TEXT = ('[Desktop Entry]\nType=Application\nName=SCAVIUM Wallet\n'
                'Exec=scavium-wallet\nIcon=scavium-wallet\nTerminal=false\nCategories=Office;Finance;\n')
# Baseline: Ubuntu 24.04 amd64, not an arbitrary Linux distribution.
DEPENDS = ('libc6 (>= 2.39), libstdc++6, libgcc-s1, libgtk-3-0t64, '
           'libglib2.0-0t64, libsecret-1-0, libblkid1, liblzma5, '
           'libepoxy0, libegl1, libgl1, libx11-6, ca-certificates, '
           'gnome-keyring')


def check_elf(path):
    with path.open('rb') as stream:
        header = stream.read(64)
    require(len(header) == 64 and header[:7] == b'\x7fELF\x02\x01\x01'
            and struct.unpack_from('<H', header, 18)[0] == 62
            and struct.unpack_from('<H', header, 16)[0] in (2, 3),
            'Expected ELF64 x86-64 executable or shared library')


def check_bundle(bundle):
    paths = inventory(bundle)
    check_elf(bundle / 'scavium_wallet')
    for path in paths:
        if path.is_file() and path.is_relative_to(bundle / 'lib'):
            # Flutter native libraries (including versioned ELF names).
            if '.so' in path.name:
                check_elf(path)
    return paths


def control(version):
    return ('Package: scavium-wallet\nVersion: ' + version + '\nArchitecture: amd64\n'
            'Section: utils\nPriority: optional\nMaintainer: SCAVO Technologies\n'
            'Depends: ' + DEPENDS + '\n'
            'Description: SCAVIUM Wallet desktop (TESTNET candidate)\n'
            ' Self-custody wallet; requires an active graphical session and Secret Service.\n')


def put(root, rel, content, mode):
    path = root / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding='utf-8')
    path.chmod(mode)


def snapshot(root):
    result = {}
    for path in root.rglob('*'):
        mode = path.lstat().st_mode
        require(stat.S_ISREG(mode) or stat.S_ISDIR(mode), 'Unsafe package file')
        result[path.relative_to(root).as_posix()] = (
            stat.S_IMODE(mode), sha(path) if path.is_file() else None)
    return result


def deb(bundle, paths, output, version, temp):
    stage = temp / 'deb-root'
    stage.mkdir()
    for path in paths:
        target = stage / APP / path.relative_to(bundle)
        if path.is_dir():
            target.mkdir(parents=True, exist_ok=True)
        else:
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(path, target)
            target.chmod(0o755 if path.stat().st_mode & 0o111 else 0o644)
    put(stage, LAUNCHER, LAUNCHER_TEXT, 0o755)
    put(stage, DESKTOP, DESKTOP_TEXT, 0o644)
    if shutil.which('desktop-file-validate'):
        subprocess.run(['desktop-file-validate', str(stage / DESKTOP)], check=True)
    icon = ROOT / 'assets/branding/icon/scavium-icon.png'
    require(regular(icon), 'Missing branding icon')
    target = stage / ICON
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(icon, target)
    target.chmod(0o644)
    put(stage, 'DEBIAN/control', control(version), 0o644)
    for path in stage.rglob('*'):
        if path.is_dir():
            path.chmod(0o755)
        os.utime(path, (0, 0))
    stage.chmod(0o755)
    os.utime(stage, (0, 0))
    env = {**os.environ, 'SOURCE_DATE_EPOCH': '0'}
    subprocess.run(['dpkg-deb', '--root-owner-group', '-Zxz', '--build', str(stage), str(output)],
                   check=True, env=env)
    extracted = temp / 'extracted'
    subprocess.run(['dpkg-deb', '--raw-extract', str(output), str(extracted)], check=True)
    require(snapshot(stage) == snapshot(extracted), 'DEB extraction differs from staging')
    for field, value in [('Package', 'scavium-wallet'), ('Version', version), ('Architecture', 'amd64')]:
        actual = subprocess.check_output(['dpkg-deb', '-f', str(output), field], text=True).strip()
        require(actual == value, 'Invalid DEB control')


def build(bundle, output, version):
    require(isinstance(version, str) and VERSION.fullmatch(version), 'Invalid version')
    require(not output.exists() and not output.is_symlink() and
            not output.resolve().is_relative_to(bundle.resolve()), 'Invalid output')
    paths = check_bundle(bundle)
    before = snapshot(bundle)
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='.linux-release-', dir=output.parent) as directory:
        temp = Path(directory)
        stage = temp / 'artifacts'
        stage.mkdir()
        specs = expected(version)
        for name, (folder, platform, is_report, label) in specs.items():
            if folder != 'linux' or is_report:
                continue
            artifact = stage / name
            if platform == 'linux-tar':
                package(bundle, artifact)
            else:
                deb(bundle, paths, artifact, version, temp)
            report = next(n for n, s in specs.items() if s[1] == platform and s[2])
            write_json(stage / report, {
                'tool': 'scavium_wallet_build', 'platform': platform,
                'version': {'name': version.split('+')[0], 'build_number': int(version.split('+')[1]), 'full': version},
                'missing_artifacts': [], 'artifacts': [
                    {'label': label, 'exists': True, 'release_published': True,
                     'size_bytes': artifact.stat().st_size, 'sha256': sha(artifact)}],
            })
        require(before == snapshot(bundle), 'Source bundle changed')
        require(not output.exists() and not output.is_symlink(), 'Output already exists')
        stage.rename(output)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--bundle', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--version', required=True)
    args = parser.parse_args()
    try:
        build(args.bundle, args.output, args.version)
    except (ValueError, OSError, subprocess.SubprocessError) as exc:
        print(f'LINUX PACKAGES: NOT PASS ({type(exc).__name__})')
        return 1
    print('LINUX PACKAGES: PASS (package integrity only)')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
