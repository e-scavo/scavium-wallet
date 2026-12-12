"""Negative tests: reject unchecked source, duplicated paths or altered history."""
import importlib.util
import json
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[3] / "tool/verify_phase10_impl24_1_1_contract.py"
spec = importlib.util.spec_from_file_location("verify24_1_1", SCRIPT)
verifier = importlib.util.module_from_spec(spec)
spec.loader.exec_module(verifier)


class DeliveryTest(unittest.TestCase):
    def manifest(self):
        return json.loads(verifier.MANIFEST_PATH.read_text(encoding="utf-8"))

    def test_exact_delivery_and_protected_retained_history(self):
        self.assertEqual(verifier.validate_manifest(self.manifest()), [])

    def test_mutated_owner_screen_is_rejected(self):
        manifest = self.manifest()
        original = (verifier.ROOT / "lib/features/faucet/presentation/faucet_owner_screen.dart").read_bytes()

        def load(path):
            if path == "lib/features/faucet/presentation/faucet_owner_screen.dart":
                return original.replace(b"_ownerTabs.length", b"3", 1)
            return (verifier.ROOT / path).read_bytes()

        self.assertTrue(verifier.validate_manifest(manifest, read_bytes=load))

    def test_duplicate_and_removed_file_fail_closed(self):
        manifest = self.manifest()
        manifest["retained"].append(manifest["retained"][0])
        self.assertTrue(verifier.validate_manifest(manifest))
        manifest = self.manifest()
        manifest["missing_or_removed_files"] = ["lib/main.dart"]
        self.assertTrue(verifier.validate_manifest(manifest))

    def test_unexpected_path_and_identity_fail_closed(self):
        manifest = self.manifest()
        manifest["source_zip_sha256"] = "0" * 64
        manifest["delta_path_names"].append("lib/main.dart")
        self.assertTrue(verifier.validate_manifest(manifest))
        self.assertFalse(verifier.safe_path("../config/.env"))
        self.assertFalse(verifier.safe_path("C:\\private"))


if __name__ == "__main__":
    unittest.main()
