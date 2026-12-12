"""Focused negative integrity checks for impl24.1 (Python only)."""
import importlib.util
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[3]
spec = importlib.util.spec_from_file_location(
    "impl24_1_verify", ROOT / "tool/verify_phase10_impl24_1_contract.py"
)
v = importlib.util.module_from_spec(spec)
assert spec.loader is not None
spec.loader.exec_module(v)


class Impl241VerifierTests(unittest.TestCase):
    def test_exact_and_eol(self):
        with tempfile.TemporaryDirectory() as td:
            temp = Path(td)
            (temp / "test.dart").write_bytes(b"a\r\nb\r\n")
            row = {
                "path": "test.dart",
                "sha256": v.sha(b"a\nb\n"),
                "normalized_sha256": v.sha(b"a\nb\n"),
                "text": True,
            }
            with patch.object(v, "ROOT", temp):
                self.assertEqual(v.verify_row(row)[1], "EOL")
                row["sha256"] = v.sha(b"a\r\nb\r\n")
                self.assertEqual(v.verify_row(row)[1], "EXACT")

    def test_real_content_mutation_is_rejected(self):
        with tempfile.TemporaryDirectory() as td:
            temp = Path(td)
            (temp / "test.dart").write_bytes(b"changed!\n")
            row = {
                "path": "test.dart",
                "sha256": v.sha(b"original\n"),
                "normalized_sha256": v.sha(b"original\n"),
                "text": True,
            }
            with patch.object(v, "ROOT", temp):
                self.assertEqual(v.verify_row(row)[1], "DIFFERENT")
                self.assertFalse(v.verify_row({"path": "../bad.dart", **{k: row[k] for k in ("sha256","normalized_sha256","text")}})[0])

    def test_original_manifest_sha_is_reconstructed(self):
        self.assertEqual(v.historical_audit(), [])

    def test_tampered_manifest_history_is_rejected(self):
        obj = json.loads(v.HISTORY.read_text(encoding="utf-8"))
        obj["original_manifest_sha256"] = "0" * 64
        with tempfile.TemporaryDirectory() as td:
            bad = Path(td) / "tampered.json"
            bad.write_text(json.dumps(obj), encoding="utf-8")
            with patch.object(v, "HISTORY", bad):
                self.assertTrue(v.historical_audit())


if __name__ == "__main__":
    unittest.main()
