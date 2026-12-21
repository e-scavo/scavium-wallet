"""Synthetic archives only; no GitHub access or publication."""
import hashlib
from pathlib import Path
import stat
import tempfile
import unittest
import warnings
import zipfile

import release_assets_26_5_5 as matrix
from test_release_assets_26_5 import make_source
import verify_community_candidate_26_5_7 as candidate


class CandidateTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.assets = self.root / "assets"
        make_source(self.root / "source", matrix.expected(candidate.VERSION))
        matrix.assemble(self.root / "source", self.assets, candidate.VERSION)
        self.archive = self.root / "fixture.zip"

    def write(self, alter=None, extra=None, omit=None):
        with zipfile.ZipFile(self.archive, "w") as archive:
            for path in self.assets.iterdir():
                if path.name != omit:
                    if alter == path.name:
                        archive.writestr(path.name, b"tampered")
                    else:
                        archive.write(path, path.name)
            if extra:
                with warnings.catch_warnings():
                    warnings.simplefilter("ignore", UserWarning)
                    archive.writestr(*extra)
        return hashlib.sha256(self.archive.read_bytes()).hexdigest()

    def test_exact_matrix(self):
        result = candidate.verify_candidate(self.archive, self.write())
        self.assertEqual(len(result["assets"]), 12)
        self.assertFalse(result["release_authorized"])
        self.assertFalse(result["signature_independently_verified"])

    def test_wrong_outer_digest(self):
        self.write()
        with self.assertRaisesRegex(ValueError, "SHA256 mismatch"):
            candidate.verify_candidate(self.archive)

    def test_tampered_asset_even_with_matching_outer_hash(self):
        digest = self.write(alter=next(iter(matrix.expected(candidate.VERSION))))
        with self.assertRaises(ValueError):
            candidate.verify_candidate(self.archive, digest)

    def test_duplicate(self):
        name = matrix.MANIFEST
        with self.assertRaisesRegex(ValueError, "inventory"):
            candidate.verify_candidate(self.archive, self.write(extra=(name, b"duplicate")))

    def test_traversal(self):
        with self.assertRaisesRegex(ValueError, "inventory"):
            candidate.verify_candidate(self.archive, self.write(extra=("../escape", b"bad")))

    def test_missing(self):
        with self.assertRaisesRegex(ValueError, "inventory"):
            candidate.verify_candidate(self.archive, self.write(omit=matrix.SUMS))

    def test_link(self):
        member = zipfile.ZipInfo(matrix.SUMS)
        member.create_system = 3
        member.external_attr = (stat.S_IFLNK | 0o777) << 16
        digest = self.write(omit=matrix.SUMS, extra=(member, b"target"))
        with self.assertRaisesRegex(ValueError, "unsafe"):
            candidate.verify_candidate(self.archive, digest)

    def test_invalid_archive(self):
        self.archive.write_bytes(b"not ZIP")
        with self.assertRaises(zipfile.BadZipFile):
            candidate.verify_candidate(self.archive, hashlib.sha256(self.archive.read_bytes()).hexdigest())


if __name__ == "__main__":
    unittest.main()
