import importlib.util
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
spec = importlib.util.spec_from_file_location("delivery", ROOT/"tool/verify_delivery_manifest.py")
v = importlib.util.module_from_spec(spec)
spec.loader.exec_module(v)


def entry(data, kind="text"):
    result = {"sha256": v.sha(data), "size": len(data), "kind": kind}
    if kind == "text":
        result.update(normalized_sha256=v.sha(v.lf(data)), normalized_size=len(v.lf(data)))
    return result


class DeliveryTests(unittest.TestCase):
    def test_exact(self):
        data = b"a\nb\n"
        self.assertEqual(v.matches(data, entry(data)), "EXACT")

    def test_crlf_equivalent_but_not_strict(self):
        data = b"a\nb\n"
        self.assertEqual(v.matches(b"a\r\nb\r\n", entry(data)), "EOL")
        self.assertEqual(v.matches(b"a\r\nb\r\n", entry(data), strict=True), "FAIL")

    def test_mixed_eol(self):
        data = b"a\nb\n"
        self.assertEqual(v.matches(b"a\r\nb\n", entry(data)), "EOL")

    def test_windows_expected_crlf(self):
        self.assertEqual(v.matches(b"a\nb\n", entry(b"a\r\nb\r\n")), "EOL")

    def test_actual_change(self):
        data = b"a\nb\n"
        self.assertEqual(v.matches(b"a\r\nchanged\r\n", entry(data)), "FAIL")
        self.assertEqual(v.matches(b"a\r\nb", entry(data)), "FAIL")

    def test_binary_never_normalized(self):
        data = b"a\nb\n"
        self.assertEqual(v.matches(b"a\r\nb\r\n", entry(data, "binary")), "FAIL")

    def test_invalid_text(self):
        with self.assertRaises(ValueError):
            v.matches(b"a\rb\n", entry(b"a\nb\n"))
        with self.assertRaises(ValueError):
            v.matches(b"a\0\n", entry(b"a\n"))

    def test_historical_manifest(self):
        data = b"a\nb\n"
        legacy = {"sha256": v.sha(data), "size": len(data)}
        self.assertEqual(v.matches(b"a\r\nb\r\n", legacy, legacy_text=True), "EOL")
        self.assertEqual(v.matches(b"a\r\nb\r\n", legacy), "FAIL")


if __name__ == "__main__":
    unittest.main()
