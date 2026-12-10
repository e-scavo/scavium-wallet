"""Focused checks for formatting-tolerant impl21.1 static verification."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "tool"))

from verify_phase10_impl21_1_contract import has_default_on, has_funding_call


class VerifyImpl211Structure(unittest.TestCase):
    def test_call_single_line(self):
        self.assertTrue(has_funding_call("repository.campaignFunding(owner, intent.campaignId)"))

    def test_call_formatted(self):
        self.assertTrue(has_funding_call(
            "repository.campaignFunding(\n  owner,\n  intent.campaignId,\n);"
        ))

    def test_call_wrong_arguments(self):
        for call in (
            "campaignFunding(other, intent.campaignId)",
            "campaignFunding(owner, intent.tokenId)",
            "campaignFunding(owner, intent.campaignId, extra)",
            "othercampaignFunding(owner, intent.campaignId)",
        ):
            with self.subTest(call=call):
                self.assertFalse(has_funding_call(call))

    def test_default_true(self):
        self.assertTrue(has_default_on(
            "const faucetFundingTransferEnabled = bool.fromEnvironment(\n"
            "  'FAUCET_FUNDING_TRANSFER_ENABLED',\n  defaultValue: true,\n);"
        ))

    def test_default_wrong(self):
        for expression in (
            "const faucetFundingTransferEnabled = bool.fromEnvironment("
            "'FAUCET_FUNDING_TRANSFER_ENABLED', defaultValue: false);",
            "const faucetFundingTransferEnabled = bool.fromEnvironment("
            "'OTHER_FLAG', defaultValue: true);",
            "const otherFlag = bool.fromEnvironment("
            "'FAUCET_FUNDING_TRANSFER_ENABLED', defaultValue: true);",
        ):
            with self.subTest(expression=expression):
                self.assertFalse(has_default_on(expression))


if __name__ == "__main__":
    unittest.main()
