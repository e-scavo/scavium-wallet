"""Synthetic release assets; no CI download, install, or publication."""
import unittest
from test_community_candidate_26_5_7 import CandidateTests as Fixtures
import prepare_community_candidate_26_5_8 as prepare
import release_assets_26_5_5 as matrix


class StagingTests(unittest.TestCase):
    def setUp(self):
        self.fixture = Fixtures()
        self.fixture.setUp()
        self.addCleanup(self.fixture.doCleanups)
        self.dest = self.fixture.root / "ready"

    def test_exact_staging(self):
        sha = self.fixture.write()
        result = prepare.prepare(self.fixture.archive, self.dest, sha)
        matrix.verify(self.dest, prepare.candidate.VERSION)
        self.assertEqual(len(result["assets"]), 12)
        self.assertTrue(result["staged"])
        self.assertFalse(result["installed"])
        self.assertFalse(result["release_authorized"])

    def test_existing_destination_is_untouched(self):
        self.dest.mkdir()
        (self.dest / "keep").write_text("unchanged")
        with self.assertRaises(ValueError):
            prepare.prepare(self.fixture.archive, self.dest, self.fixture.write())
        self.assertEqual((self.dest / "keep").read_text(), "unchanged")

    def test_digest_mismatch_creates_nothing(self):
        self.fixture.write()
        with self.assertRaises(ValueError):
            prepare.prepare(self.fixture.archive, self.dest)
        self.assertFalse(self.dest.exists())

    def test_traversal_creates_nothing(self):
        sha = self.fixture.write(extra=("../escape", b"bad"))
        with self.assertRaises(ValueError):
            prepare.prepare(self.fixture.archive, self.dest, sha)
        self.assertFalse(self.dest.exists())
        self.assertFalse((self.fixture.root / "escape").exists())

    def test_tamper_creates_nothing(self):
        sha = self.fixture.write(alter=matrix.SUMS)
        with self.assertRaises(ValueError):
            prepare.prepare(self.fixture.archive, self.dest, sha)
        self.assertFalse(self.dest.exists())


if __name__ == "__main__":
    unittest.main()
