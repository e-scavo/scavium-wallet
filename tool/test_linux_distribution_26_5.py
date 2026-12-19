"""Real dpkg-deb tests using minimal local ELF fixtures; no wallet execution."""
import hashlib
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from package_linux_26_5 import build, APP, LAUNCHER, DESKTOP, ICON, snapshot
from release_assets_26_5 import expected

VERSION = '0.2.3+2'


@unittest.skipUnless(os.name == 'posix' and shutil.which('dpkg-deb') and shutil.which('cc'),
                     'Requires native Linux cc and dpkg-deb')
class LinuxDistributionTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.bundle = self.root / 'bundle'
        (self.bundle / 'lib').mkdir(parents=True)
        (self.bundle / 'data/flutter_assets').mkdir(parents=True)
        (self.bundle / 'data/icudtl.dat').write_bytes(b'icu')
        (self.bundle / 'data/flutter_assets/example').write_bytes(b'asset')
        source = self.root / 'fixture.c'
        source.write_text('int main(void) { return 0; }\n')
        subprocess.run(['cc', str(source), '-o', str(self.bundle / 'scavium_wallet')], check=True)
        for lib in ('libapp.so', 'libflutter_linux_gtk.so'):
            subprocess.run(['cc', '-shared', '-fPIC', str(source), '-o', str(self.bundle / 'lib' / lib)], check=True)
        self.out = self.root / 'output'

    def test_real_deb_and_tar_and_bound_reports(self):
        original = snapshot(self.bundle)
        build(self.bundle, self.out, VERSION)
        self.assertEqual(original, snapshot(self.bundle))
        specs = expected(VERSION)
        linux = {n:s for n,s in specs.items() if s[0]=='linux'}
        self.assertEqual(set(linux), {p.name for p in self.out.iterdir()})
        for name, (_, platform, is_report, _) in linux.items():
            if is_report:
                artifact = next(n for n, s in linux.items() if s[1] == platform and not s[2])
                report = json.loads((self.out / name).read_text())['artifacts'][0]
                self.assertEqual(report['sha256'], hashlib.sha256((self.out / artifact).read_bytes()).hexdigest())
                self.assertEqual(report['size_bytes'], (self.out / artifact).stat().st_size)
        deb = next(self.out.glob('*.deb'))
        extract = self.root / 'extract'
        subprocess.run(['dpkg-deb', '-x', str(deb), str(extract)], check=True)
        self.assertEqual(snapshot(extract / APP).keys(), snapshot(self.bundle).keys())
        self.assertTrue((extract / LAUNCHER).stat().st_mode & 0o111)
        self.assertIn('exec /usr/lib/scavium-wallet/scavium_wallet "$@"', (extract / LAUNCHER).read_text())
        self.assertTrue((extract / DESKTOP).exists())
        self.assertTrue((extract / ICON).exists())
        self.assertEqual('amd64', subprocess.check_output(['dpkg-deb', '-f', str(deb), 'Architecture'], text=True).strip())
        self.assertIn('libsecret-1-0', subprocess.check_output(['dpkg-deb', '-f', str(deb), 'Depends'], text=True))

    def test_real_packages_in_release_candidate(self):
        from release_assets_26_4 import expected as legacy_expected
        from release_assets_26_5 import assemble, verify
        from test_release_assets_26_5 import make_source
        source = self.root / 'matrix'
        make_source(source, legacy_expected(VERSION))
        build(self.bundle, source / 'linux', VERSION)
        assemble(source, self.out, VERSION)
        verify(self.out, VERSION)
        self.assertEqual(len(list(self.out.iterdir())), 12)
        for suffix in ('*.deb', '*.tar.gz'):
            artifact = next((source / 'linux').glob(suffix))
            self.assertEqual(artifact.read_bytes(), (self.out / artifact.name).read_bytes())

    def test_repeatable(self):
        build(self.bundle, self.out, VERSION)
        second = self.root / 'other'
        build(self.bundle, second, VERSION)
        self.assertEqual(snapshot(self.out), snapshot(second))

    def test_existing_destination_rejected(self):
        self.out.mkdir()
        (self.out / 'sentinel').write_text('keep')
        with self.assertRaises(ValueError):
            build(self.bundle, self.out, VERSION)
        self.assertEqual((self.out / 'sentinel').read_text(), 'keep')

    def test_nested_destination_rejected(self):
        with self.assertRaises(ValueError):
            build(self.bundle, self.bundle / 'release', VERSION)

    def test_wrong_architecture_rejected(self):
        executable = self.bundle / 'scavium_wallet'
        data = bytearray(executable.read_bytes())
        data[18:20] = b'\xb7\x00'
        executable.write_bytes(data)
        with self.assertRaises(ValueError):
            build(self.bundle, self.out, VERSION)
        self.assertFalse(self.out.exists())

    def test_missing_library_rejected(self):
        (self.bundle / 'lib/libapp.so').unlink()
        with self.assertRaises(ValueError):
            build(self.bundle, self.out, VERSION)

    def test_secret_and_symlink_rejected(self):
        secret = self.bundle / 'data/secret.pfx'
        secret.write_bytes(b'fake')
        with self.assertRaises(ValueError):
            build(self.bundle, self.out, VERSION)
        secret.unlink()
        (self.bundle / 'data/link').symlink_to(self.bundle / 'scavium_wallet')
        with self.assertRaises(ValueError):
            build(self.bundle, self.out, VERSION)

    def test_wrong_version_rejected(self):
        with self.assertRaises(ValueError):
            build(self.bundle, self.out, '0.2.3;bad')


if __name__ == '__main__':
    unittest.main()
