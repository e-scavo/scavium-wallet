import json
import pathlib
import tempfile
import unittest
from prepare_web_release_26_2_5 import prepare, RETIRE, normalize_bootstrap

JS = {'compileTarget': 'dart2js', 'renderer': 'canvaskit', 'mainJsPath': 'main.dart.js'}
WASM = {'compileTarget': 'dart2wasm', 'renderer': 'skwasm',
        'mainWasmPath': 'main.dart.wasm', 'jsSupportRuntimePath': 'main.dart.mjs'}


def bootstrap(builds):
    # Matches Flutter 3.41.5 WebTemplatedFiles.buildConfigString, including the
    # dry-run descriptor from Dart2WasmTarget.buildConfig.
    cfg = {'engineRevision': 'fixture', 'builds': builds, 'useLocalCanvasKit': True}
    return ('if (!window._flutter) {\n  window._flutter = {};\n}\n'
            '_flutter.buildConfig = ' + json.dumps(cfg, separators=(',', ':')) + ';\n'
            'main.dart.js?release=\n')


class ReleaseTest(unittest.TestCase):
    def fixture(self, d, builds):
        (d / 'assets').mkdir()
        (d / 'canvaskit').mkdir()
        (d / 'index.html').write_text('<script src="captcha_bridge.js"></script><script src="flutter_bootstrap.js" async></script>')
        (d / 'flutter_bootstrap.js').write_bytes(bootstrap(builds).encode())
        for name in ['manifest.json', 'version.json', 'main.dart.js', 'captcha_bridge.js']:
            (d / name).write_text('fixture')

    def test_release_changes_and_is_idempotent(self):
        with tempfile.TemporaryDirectory() as tmp:
            d = pathlib.Path(tmp)
            self.fixture(d, [JS])
            release = prepare(d)
            self.assertEqual(release, prepare(d))
            for name in ['captcha_bridge.js', 'flutter_bootstrap.js']:
                self.assertIn(f'{name}?release={release}', (d / 'index.html').read_text())
            self.assertEqual((d / 'flutter_service_worker.js').read_bytes(), RETIRE.read_bytes())
            (d / 'main.dart.js').write_text('new content')
            self.assertNotEqual(release, prepare(d))
            self.assertEqual((d / 'main.dart.js').read_text(), 'new content')
            release = prepare(d)
            (d / 'assets' / 'font').write_bytes(b'changed asset')
            self.assertNotEqual(release, prepare(d))

    def test_sdk_dry_run_normalized_before_hash(self):
        for builds in ([JS, {}], [{}, JS]):
            with self.subTest(builds=builds), tempfile.TemporaryDirectory() as tmp:
                d = pathlib.Path(tmp)
                self.fixture(d, builds)
                main = (d / 'main.dart.js').read_bytes()
                release = prepare(d)
                self.assertEqual((d / 'flutter_bootstrap.js').read_text(), bootstrap([JS]))
                self.assertEqual(release, prepare(d))
                self.assertEqual((d / 'main.dart.js').read_bytes(), main)
                self.assertEqual((d / 'wallet-release.txt').read_bytes(), (release + '\n').encode('ascii'))

    def test_marker_exact_lf_and_reprepare_repairs_legacy_crlf(self):
        with tempfile.TemporaryDirectory() as tmp:
            d = pathlib.Path(tmp)
            self.fixture(d, [JS])
            release = prepare(d)
            marker = d / 'wallet-release.txt'
            expected = (release + '\n').encode('ascii')
            self.assertEqual(len(expected), 65)
            self.assertEqual(marker.read_bytes(), expected)
            marker.write_bytes((release + '\r\n').encode('ascii'))
            snapshot = {p.name: p.read_bytes() for p in d.iterdir()
                        if p.is_file() and p != marker}
            self.assertEqual(prepare(d), release)
            self.assertEqual(marker.read_bytes(), expected)
            self.assertEqual(snapshot, {p.name: p.read_bytes() for p in d.iterdir()
                                        if p.is_file() and p != marker})

    def test_js_only_bytes_preserved(self):
        source = bootstrap([JS]).replace('\n', '\r\n')
        self.assertEqual(normalize_bootstrap(source), source)

    def test_reject_real_wasm_and_malformed_descriptors_without_mutation(self):
        for builds in ([JS, WASM], [WASM], [{}], [], [JS, None],
                       [JS, {'renderer': 'skwasm'}], [JS, {}, {}], [JS, JS],
                       [dict(JS, mainWasmPath='main.dart.wasm')], [dict(JS, mainJsPath='other.js')]):
            with self.subTest(builds=builds), tempfile.TemporaryDirectory() as tmp:
                d = pathlib.Path(tmp)
                self.fixture(d, builds)
                before = {p.name: p.read_bytes() for p in d.iterdir() if p.is_file()}
                with self.assertRaises(ValueError):
                    prepare(d)
                self.assertEqual(before, {p.name: p.read_bytes() for p in d.iterdir() if p.is_file()})

    def test_bad_config_rejected(self):
        for source in ('missing', '_flutter.buildConfig = [];',
                       bootstrap([JS]) + bootstrap([JS]), '_flutter.buildConfig = {"builds":{}};'):
            with self.subTest(source=source), self.assertRaises(ValueError):
                normalize_bootstrap(source)

    def test_incomplete_build_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            with self.assertRaises(ValueError):
                prepare(pathlib.Path(tmp))


if __name__ == '__main__':
    unittest.main()
