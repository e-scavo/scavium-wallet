"""Regression tests for the impl13 verifier; never access RPC or wallets."""

import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT))

from tool.verify_phase10_impl13_contract import has_signed_journal_ack  # noqa: E402


class SignedJournalAckVerifierTest(unittest.TestCase):
    def setUp(self):
        self.callback = (
            "onSignedTransactionReady: (signedHash) => journal.transition("
            "id: record.id, state: 'signed', txHash: signedHash)"
        )

    def test_one_line_callback_is_accepted(self):
        self.assertTrue(has_signed_journal_ack(self.callback))

    def test_dart_formatted_multiline_callback_is_accepted(self):
        actual = (
            ROOT / 'lib/features/contracts/application/contract_deployment_coordinator.dart'
        ).read_text(encoding='utf-8')
        self.assertIn('onSignedTransactionReady:', actual)
        self.assertTrue(has_signed_journal_ack(actual))

    def test_wrong_state_is_rejected(self):
        self.assertFalse(
            has_signed_journal_ack(self.callback.replace("'signed'", "'unknown'"))
        )

    def test_hash_not_taken_from_callback_is_rejected(self):
        self.assertFalse(
            has_signed_journal_ack(
                self.callback.replace('txHash: signedHash', 'txHash: record.txHash')
            )
        )

    def test_missing_journal_transition_is_rejected(self):
        self.assertFalse(
            has_signed_journal_ack(self.callback.replace('journal.transition', 'log.info'))
        )


if __name__ == '__main__':
    unittest.main()
