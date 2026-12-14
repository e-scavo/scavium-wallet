import importlib.util
import pathlib
import tempfile
import unittest
from unittest.mock import patch

ROOT = pathlib.Path(__file__).resolve().parents[3]
SPEC = importlib.util.spec_from_file_location(
    "verify_impl25", ROOT / "tool/verify_phase10_impl25_contract.py"
)
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)

class VerifyImpl25Contract(unittest.TestCase):
    def test_hash_stable(self):
        target = ROOT / "lib/features/faucet/data/faucet_client.dart"
        self.assertEqual(MODULE.sha(target), __import__("hashlib").sha256(
            target.read_bytes()).hexdigest())

    def test_contract_verifier_can_be_invoked(self):
        # The real verifier is invoked in a separate process by the handoff.
        self.assertTrue(callable(MODULE.run))

    def test_manifest_target(self):
        self.assertEqual(
            MODULE.MANIFEST.name, "phase10_impl25_1_delivery_manifest.json"
        )

    def test_safe_relative_path_logic(self):
        for path in ("/etc/passwd", "../data", "lib/../../secret",
                     "C:/secret", "C:secret", "lib\\secret", "./lib/file", ""):
            self.assertFalse(MODULE.safe_path(path), path)
        self.assertTrue(MODULE.safe_path("lib/file.dart"))

    def test_crlf_only_normalization(self):
        with tempfile.TemporaryDirectory() as directory:
            p = pathlib.Path(directory) / "file"
            p.write_bytes(b"a\nb\n")
            expected = MODULE.canonical_sha(p)
            p.write_bytes(b"a\r\nb\r\n")
            self.assertEqual(MODULE.canonical_sha(p), expected)
            p.write_bytes(b"a \r\nb\r\n")
            self.assertNotEqual(MODULE.canonical_sha(p), expected)

    def test_delivery_real(self):
        with patch("sys.argv", ["verify", "--check-delivery"]):
            self.assertEqual(MODULE.run(), 0)

if __name__ == "__main__":
    unittest.main()
