import pathlib
import tempfile
import unittest
from prepare_web_release_26_2_5 import prepare, RETIRE

class ReleaseTest(unittest.TestCase):
    def test_release_changes_and_is_idempotent(self):
        with tempfile.TemporaryDirectory() as tmp:
            d = pathlib.Path(tmp)
            (d / 'assets').mkdir()
            (d / 'canvaskit').mkdir()
            (d / 'index.html').write_text('<script src="captcha_bridge.js"></script><script src="flutter_bootstrap.js" async></script>')
            (d / 'flutter_bootstrap.js').write_text('_flutter.buildConfig = {"builds":[{"compileTarget":"dart2js","mainJsPath":"main.dart.js"}]};\nmain.dart.js?release=')
            for name in ['manifest.json', 'version.json', 'main.dart.js', 'captcha_bridge.js']:
                (d / name).write_text('fixture')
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

    def test_incomplete_build_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            with self.assertRaises(ValueError):
                prepare(pathlib.Path(tmp))

if __name__ == '__main__':
    unittest.main()
