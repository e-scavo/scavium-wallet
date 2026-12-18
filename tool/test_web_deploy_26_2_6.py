"""Offline deployment integration: fake HTTPS/Nginx, temporary filesystem only.

Run on Linux with bash and coreutils. The production script is copied into a
sandbox and ONLY absolute deployment roots/root UID admission are adapted.
The test never invokes the actual server, nginx, curl, or privileged chown.
"""
import hashlib
import os
from pathlib import Path
import subprocess
import tarfile
import tempfile
import unittest

from prepare_web_release_26_2_5 import prepare
from test_web_release_26_2_5 import JS, bootstrap

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "deploy/wallet-web/deploy_testnet_26_2_5.sh"
HOST = "wallet.testnet.scavium.network"

MOCK_CURL = r'''#!/usr/bin/env python3
import os, pathlib, sys, urllib.parse
args = sys.argv[1:]
url = urllib.parse.urlsplit(args[-1])
live = pathlib.Path(os.environ["MOCK_LIVE"])
mode = os.environ.get("MOCK_MODE")
if "-I" in args:
    if mode == "header":
        print("HTTP/1.1 200 OK\r\nCache-Control: max-age=60\r\n")
    else:
        print("HTTP/1.1 200 OK\r\nCache-Control: no-store\r\n")
    sys.exit(0)
dst = pathlib.Path(args[args.index("-o") + 1])
if url.hostname == "captcha.wallet.testnet.scavium.network":
    data = pathlib.Path(os.environ["MOCK_ISOLATED"]).read_bytes()
elif url.hostname == "wallet.testnet.scavium.network":
    resource = url.path.lstrip("/") or "index.html"
    data = (live / resource).read_bytes()
    if mode == "smoke" and resource == "main.dart.js":
        data += b"bad-served-bytes"
else:
    sys.exit(4)
dst.write_bytes(data)
'''


@unittest.skipUnless(os.name == "posix", "requires POSIX bash/coreutils")
class DeployTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.www = self.root / "www"
        self.www.mkdir()
        self.live = self.www / HOST
        self.live.mkdir()
        (self.live / "index.html").write_bytes(b"old-release")
        self.evidence = self.root / "evidence"
        self.stage_source = self.root / "build"
        self.stage_source.mkdir()
        for d in ("assets", "canvaskit"):
            (self.stage_source / d).mkdir()
            (self.stage_source / d / "fixture").write_bytes(b"asset")
        (self.stage_source / "index.html").write_text(
            '<script src="captcha_bridge.js"></script><script src="flutter_bootstrap.js"></script>'
        )
        (self.stage_source / "flutter_bootstrap.js").write_text(bootstrap([JS]))
        for f in ("manifest.json", "version.json", "main.dart.js"):
            (self.stage_source / f).write_bytes(b"new")
        (self.stage_source / "captcha_bridge.js").write_bytes(
            (ROOT / "web/captcha_bridge.js").read_bytes()
        )
        self.release = prepare(self.stage_source)
        script = SCRIPT.read_text().replace("/var/www", str(self.www))
        script = script.replace("/root/scavium-wallet-deployments", str(self.evidence))
        original = '[[ $# == 3 && $EUID == 0 ]]'
        self.assertIn(original, script)
        script = script.replace(original, '[[ $# == 3 ]]')
        self.script = self.root / "deploy.sh"
        self.script.write_text(script)
        bin_dir = self.root / "bin"
        bin_dir.mkdir()
        for name, body in (("curl", MOCK_CURL), ("nginx", "#!/bin/sh\nexit 0\n"),
                           ("chown", "#!/bin/sh\nexit 0\n")):
            path = bin_dir / name
            path.write_text(body)
            path.chmod(0o755)
        self.env = dict(os.environ, PATH=str(bin_dir) + os.pathsep + os.environ["PATH"],
                        MOCK_LIVE=str(self.live),
                        MOCK_ISOLATED=str(ROOT / "deploy/captcha-bridge/bridge.js"))

    def run_deploy(self, mode="", expected_sha=None):
        archive = self.root / "wallet.tar.gz"
        with tarfile.open(archive, "w:gz") as tf:
            for p in sorted(self.stage_source.iterdir()):
                tf.add(p, arcname=p.name)
        digest = hashlib.sha256(archive.read_bytes()).hexdigest()
        result = subprocess.run(
            ["bash", str(self.script), str(archive), expected_sha or digest, self.release],
            env=dict(self.env, MOCK_MODE=mode), text=True, capture_output=True, timeout=15,
        )
        return result.returncode, result.stdout + result.stderr

    def assert_old_live(self):
        self.assertEqual((self.live / "index.html").read_bytes(), b"old-release")
        self.assertFalse((self.live / "wallet-release.txt").exists())

    def test_exact_release_and_served_bytes(self):
        status, output = self.run_deploy()
        self.assertEqual(status, 0, output)
        self.assertIn("DEPLOYMENT: PASS", output)
        self.assertEqual((self.live / "wallet-release.txt").read_bytes(),
                         (self.release + "\n").encode())
        backups = list((self.www / ".wallet-backups").glob("*-previous"))
        self.assertEqual(len(backups), 1)
        self.assertEqual((backups[0] / "index.html").read_bytes(), b"old-release")

    def test_legacy_crlf_fails_before_swap_with_message(self):
        (self.stage_source / "wallet-release.txt").write_bytes((self.release + "\r\n").encode())
        status, output = self.run_deploy()
        self.assertNotEqual(status, 0, output)
        self.assertIn("stage-release-marker", output)
        self.assertIn("65 ASCII bytes", output)
        self.assert_old_live()

    def test_missing_resource_fails_before_swap(self):
        (self.stage_source / "main.dart.js").unlink()
        status, output = self.run_deploy()
        self.assertNotEqual(status, 0, output)
        self.assertIn("Missing or empty staged resource: main.dart.js", output)
        self.assert_old_live()

    def test_cache_policy_fails_before_swap(self):
        status, output = self.run_deploy(mode="header")
        self.assertNotEqual(status, 0, output)
        self.assertIn("missing no-store for index.html", output)
        self.assertIn("preflight-https", output)
        self.assert_old_live()

    def test_wrong_archive_checksum_fails_before_swap(self):
        status, output = self.run_deploy(expected_sha="0" * 64)
        self.assertNotEqual(status, 0, output)
        self.assertIn("archive-sha", output)
        self.assert_old_live()

    def test_failed_smoke_rolls_back(self):
        status, output = self.run_deploy(mode="smoke")
        self.assertNotEqual(status, 0, output)
        self.assertIn("smoke-https", output)
        self.assertIn("Served bytes differ: main.dart.js", output)
        self.assertIn("ROLLBACK: PASS", output)
        self.assert_old_live()


if __name__ == "__main__":
    unittest.main()
