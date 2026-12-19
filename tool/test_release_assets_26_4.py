import hashlib
import json
import tempfile
import unittest
from pathlib import Path
from release_assets_26_4 import assemble, expected, verify, MANIFEST, SUMS

VERSION = '0.2.3+2'


class ReleaseAssetsTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.input = self.root / 'input'
        self.output = self.root / 'output'
        self.names = expected(VERSION)
        for folder in ('android', 'windows'):
            (self.input / folder).mkdir(parents=True)
        for name, (directory, platform, report, label) in self.names.items():
            path = self.input / directory / name
            if report:
                binary = next(n for n, spec in self.names.items() if spec[1] == platform and not spec[2])
                payload = b'fake artifact ' + binary.encode()
                path.write_text(json.dumps({
                    'tool': 'scavium_wallet_build', 'platform': platform,
                    'version': {'name': '0.2.3', 'build_number': 2, 'full': VERSION},
                    'missing_artifacts': [], 'artifacts': [
                        {'label': label, 'exists': True, 'release_published': True,
                         'path': 'private/path', 'size_bytes': len(payload),
                         'sha256': hashlib.sha256(payload).hexdigest()}], 'untrusted_extra': 'synthetic secret'
                }))
            else:
                path.write_bytes(b'fake artifact ' + name.encode())

    def build(self):
        assemble(self.input, self.output, VERSION)

    def test_roundtrip_flat_and_sanitized(self):
        self.build()
        verify(self.output, VERSION)
        self.assertEqual(len(list(self.output.iterdir())), 8)
        sums = (self.output / SUMS).read_text()
        self.assertNotIn('android/', sums)
        self.assertNotIn('windows/', sums)
        for line in sums.splitlines():
            digest, name = line.split('  ')
            self.assertEqual(digest, hashlib.sha256((self.output / name).read_bytes()).hexdigest())
        for path in self.output.glob('*report.json'):
            self.assertNotIn('synthetic secret', path.read_text())
            self.assertNotIn('private/path', path.read_text())

    def test_reject_stale_binary_same_size(self):
        path = next((self.input / 'android').glob('*.apk'))
        data = path.read_bytes()
        path.write_bytes(b'X' + data[1:])
        with self.assertRaises(ValueError):
            self.build()
        self.assertFalse(self.output.exists())

    def test_reject_old_report_without_digest(self):
        path = next((self.input / 'android').glob('*report.json'))
        data = json.loads(path.read_text())
        del data['artifacts'][0]['sha256']
        path.write_text(json.dumps(data))
        with self.assertRaises(ValueError):
            self.build()

    def test_reject_wrong_report_size(self):
        path = next((self.input / 'android').glob('*report.json'))
        data = json.loads(path.read_text())
        data['artifacts'][0]['size_bytes'] += 1
        path.write_text(json.dumps(data))
        with self.assertRaises(ValueError):
            self.build()

    def test_reject_wrong_version(self):
        with self.assertRaises(ValueError):
            assemble(self.input, self.output, '0.2.3+3')
        self.assertFalse(self.output.exists())

    def test_reject_extra_input(self):
        (self.input / 'android' / 'unexpected.txt').write_text('extra')
        with self.assertRaises(ValueError):
            self.build()
        self.assertFalse(self.output.exists())

    def test_reject_empty_input(self):
        next((self.input / 'android').glob('*.apk')).write_bytes(b'')
        with self.assertRaises(ValueError):
            self.build()
        self.assertFalse(self.output.exists())

    def test_reject_missing_input(self):
        next((self.input / 'android').glob('*.apk')).unlink()
        with self.assertRaises(ValueError):
            self.build()

    def test_reject_wrong_report_platform(self):
        p = next((self.input / 'android').glob('*report.json'))
        data = json.loads(p.read_text())
        data['platform'] = 'windows-msix'
        p.write_text(json.dumps(data))
        with self.assertRaises(ValueError):
            self.build()
        self.assertFalse(self.output.exists())

    def test_reject_report_missing_artifacts(self):
        p = next((self.input / 'android').glob('*report.json'))
        data = json.loads(p.read_text())
        data['missing_artifacts'] = ['APK']
        p.write_text(json.dumps(data))
        with self.assertRaises(ValueError):
            self.build()

    def test_reject_unexpected_output(self):
        self.build()
        (self.output / 'extra').write_text('extra')
        with self.assertRaises(ValueError):
            verify(self.output, VERSION)

    def test_reject_tampered_binary(self):
        self.build()
        next(self.output.glob('*.apk')).write_bytes(b'changed')
        with self.assertRaises(ValueError):
            verify(self.output, VERSION)

    def test_reject_rehashed_outer_manifest_with_stale_report(self):
        self.build()
        path = next(self.output.glob('*.apk'))
        path.write_bytes(b'changed')
        manifest_path = self.output / MANIFEST
        manifest = json.loads(manifest_path.read_text())
        for entry in manifest['assets']:
            if entry['name'] == path.name:
                entry['size'] = path.stat().st_size
                entry['sha256'] = hashlib.sha256(path.read_bytes()).hexdigest()
        manifest_path.write_text(json.dumps(manifest))
        (self.output / SUMS).write_text(''.join(
            f'{hashlib.sha256((self.output / n).read_bytes()).hexdigest()}  {n}\n'
            for n in sorted([*self.names, MANIFEST])))
        with self.assertRaises(ValueError):
            verify(self.output, VERSION)

    def test_reject_changed_manifest(self):
        self.build()
        path = self.output / MANIFEST
        data = json.loads(path.read_text())
        data['network_scope'] = 'MAINNET'
        path.write_text(json.dumps(data))
        with self.assertRaises(ValueError):
            verify(self.output, VERSION)

    def test_reject_checksum_path(self):
        self.build()
        p = self.output / SUMS
        p.write_text(p.read_text().replace('scavium_wallet-', '../scavium_wallet-', 1))
        with self.assertRaises(ValueError):
            verify(self.output, VERSION)

    def test_no_overwrite(self):
        self.build()
        before = (self.output / MANIFEST).read_bytes()
        with self.assertRaises(ValueError):
            self.build()
        self.assertEqual(before, (self.output / MANIFEST).read_bytes())


if __name__ == '__main__':
    unittest.main()
