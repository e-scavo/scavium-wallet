import os
import tarfile
import tempfile
import unittest
from pathlib import Path
from package_linux_26_4 import package, REQUIRED


@unittest.skipUnless(os.name == 'posix', 'Linux file permissions required')
class LinuxPackageTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.bundle = self.root / 'bundle'
        self.archive = self.root / 'wallet.tar.gz'
        for name in (*REQUIRED, 'data/flutter_assets/AssetManifest.bin'):
            p = self.bundle / name
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_bytes(name.encode())
        (self.bundle / 'scavium_wallet').chmod(0o755)

    def test_roundtrip_reproducible_archive(self):
        digest = package(self.bundle, self.archive)
        second = self.root / 'second.tar.gz'
        self.assertEqual(digest, package(self.bundle, second))
        self.assertEqual(self.archive.read_bytes(), second.read_bytes())
        with tarfile.open(self.archive) as tar:
            member = tar.getmember('scavium-wallet-linux/scavium_wallet')
            self.assertEqual(member.mode, 0o755)
            self.assertTrue(all(m.isfile() or m.isdir() for m in tar.getmembers()))

    def test_missing_aot(self):
        (self.bundle / 'lib/libapp.so').unlink()
        with self.assertRaises(ValueError):
            package(self.bundle, self.archive)
        self.assertFalse(self.archive.exists())

    def test_nonexecutable_runner(self):
        (self.bundle / 'scavium_wallet').chmod(0o644)
        with self.assertRaises(ValueError):
            package(self.bundle, self.archive)

    def test_reject_symlink(self):
        (self.bundle / 'lib/unsafe').symlink_to(self.bundle / 'scavium_wallet')
        with self.assertRaises(ValueError):
            package(self.bundle, self.archive)

    def test_reject_extra_top_level(self):
        (self.bundle / 'backup.json').write_text('unexpected')
        with self.assertRaises(ValueError):
            package(self.bundle, self.archive)

    def test_reject_sensitive_name(self):
        (self.bundle / 'data/secret.pfx').write_text('synthetic')
        with self.assertRaises(ValueError):
            package(self.bundle, self.archive)

    def test_no_overwrite(self):
        package(self.bundle, self.archive)
        before = self.archive.read_bytes()
        with self.assertRaises(ValueError):
            package(self.bundle, self.archive)
        self.assertEqual(before, self.archive.read_bytes())

    def test_no_output_inside_bundle(self):
        with self.assertRaises(ValueError):
            package(self.bundle, self.bundle / 'data/archive.tar.gz')


if __name__ == '__main__':
    unittest.main()
