"""Schema-3 matrix tests: Linux artifacts mandatory; legacy verification untouched."""
import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

import release_assets_26_4 as legacy
import release_assets_26_5 as new

VERSION = '0.2.3+2'


def make_source(root, specs):
    for name, (folder, platform, report, label) in specs.items():
        path = root / folder / name
        path.parent.mkdir(parents=True, exist_ok=True)
        if report:
            binary = next(n for n, s in specs.items() if s[1] == platform and not s[2])
            payload = ('fixture:' + binary).encode()
            path.write_text(json.dumps({
                'tool': 'scavium_wallet_build', 'platform': platform,
                'version': {'name': '0.2.3', 'build_number': 2, 'full': VERSION},
                'missing_artifacts': [], 'artifacts': [
                    {'label': label, 'exists': True, 'release_published': True,
                     'size_bytes': len(payload), 'sha256': hashlib.sha256(payload).hexdigest(),
                     'path': 'PRIVATE_FIXTURE'}], 'sensitive': 'PRIVATE_FIXTURE'}))
        else:
            path.write_bytes(('fixture:' + name).encode())


class ReleaseMatrixTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.source = self.root / 'input'
        self.out = self.root / 'output'
        self.names = new.expected(VERSION)
        make_source(self.source, self.names)

    def test_roundtrip(self):
        new.assemble(self.source, self.out, VERSION)
        new.verify(self.out, VERSION)
        self.assertEqual(len(list(self.out.iterdir())), 12)
        manifest = json.loads((self.out / new.MANIFEST).read_text())
        self.assertEqual(manifest['schema'], 3)
        self.assertEqual(set(manifest['published_platforms']), set(new.SPECS))
        self.assertEqual(len(manifest['assets']), 10)
        self.assertEqual(len((self.out / new.SUMS).read_text().splitlines()), 11)
        for report in self.out.glob('*report.json'):
            self.assertNotIn('PRIVATE_FIXTURE', report.read_text())
        with self.assertRaises(ValueError):
            legacy.verify(self.out, VERSION)

    def test_schema2_still_works(self):
        source = self.root / 'old'
        out = self.root / 'old-output'
        make_source(source, legacy.expected(VERSION))
        legacy.assemble(source, out, VERSION)
        legacy.verify(out, VERSION)
        with self.assertRaises(ValueError):
            new.verify(out, VERSION)

    def reject(self):
        with self.assertRaises(ValueError):
            new.assemble(self.source, self.out, VERSION)
        self.assertFalse(self.out.exists())

    def test_linux_missing(self):
        shutil.rmtree(self.source / 'linux')
        self.reject()

    def test_linux_deb_missing(self):
        next((self.source / 'linux').glob('*.deb')).unlink()
        self.reject()

    def test_linux_extra(self):
        (self.source / 'linux/extra').write_text('extra')
        self.reject()

    def test_extra_platform(self):
        (self.source / 'new').mkdir()
        self.reject()

    def test_stale_linux_archive(self):
        path = next((self.source / 'linux').glob('*.tar.gz'))
        path.write_bytes(b'X' + path.read_bytes()[1:])
        self.reject()

    def test_swapped_report(self):
        paths = sorted((self.source / 'linux').glob('*report.json'))
        paths[0].write_bytes(paths[1].read_bytes())
        self.reject()

    def test_linux_symlink(self):
        path = next((self.source / 'linux').glob('*.deb'))
        saved = self.root / 'elsewhere'
        path.rename(saved)
        try:
            path.symlink_to(saved)
        except OSError:
            self.skipTest('No symlink support')
        self.reject()

    def test_rehashed_deb_with_stale_report(self):
        new.assemble(self.source, self.out, VERSION)
        path = next(self.out.glob('*.deb'))
        path.write_bytes(b'new binary')
        new.write_json(self.out / new.MANIFEST, new.manifest_for(VERSION, new.entries_for(self.out, self.names)))
        (self.out / new.SUMS).write_text(new.sums_for(self.out, self.names))
        with self.assertRaises(ValueError):
            new.verify(self.out, VERSION)

    def test_existing_destination(self):
        self.out.mkdir()
        (self.out / 'keep').write_text('keep')
        with self.assertRaises(ValueError):
            new.assemble(self.source, self.out, VERSION)
        self.assertEqual((self.out / 'keep').read_text(), 'keep')


if __name__ == '__main__':
    unittest.main()
