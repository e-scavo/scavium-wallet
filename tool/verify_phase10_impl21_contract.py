#!/usr/bin/env python3
"""Static source-order checks, not Dart compilation, and portable delivery verification."""
import argparse
from pathlib import Path
from verify_delivery_manifest import verify

ROOT = Path(__file__).resolve().parents[1]
P = "lib/features/faucet/"


def source(path):
    return (ROOT / path).read_text(encoding="utf-8")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check-delivery", action="store_true")
    parser.add_argument("--strict", action="store_true")
    args = parser.parse_args()
    rpc = source("lib/features/blockchain/data/scavium_rpc_service.dart")
    send = rpc.split("Future<String> broadcastFaucetFunding(", 1)[1].split(
        "Future<FaucetFundingObservation> observeFaucetFundingTransfer(", 1)[0]
    domain = source(P + "domain/faucet_funding_transfer.dart")
    journal = source(P + "data/faucet_funding_transfer_journal.dart")
    service = source(P + "application/faucet_funding_transfer_service.dart")
    panel = source(P + "presentation/campaign_funding_panel.dart")
    screen = source(P + "presentation/faucet_screen.dart")
    checks = [
        ("candidate default-off and Testnet-only",
         "defaultValue: false" in domain and "!faucetFundingTransferEnabled" in send
         and "AppConfig.current.chainId != 1987374788" in send),
        ("signed hash before sole raw write",
         send.count("sendRawTransaction(") == 1
         and send.index("signTransaction(") < send.index("keccak256(signed)")
         < send.index("await onSignedReady(record)") < send.index("sendRawTransaction(")),
        ("policy rechecked after signing and before network write",
         send.count("await renewPolicy()") == 2
         and send.index("signTransaction(") < send.index("final latestPolicy = await renewPolicy()")
         < send.index("await onSignedReady(record)") < send.index("sendRawTransaction(")),
        ("owner/chain/nonce and current UI guard",
         all(s in send for s in ("checkChainAndAccount()", "checkNonce()", "credentials.address",
                                 "BlockNum.pending()", "assertCurrent()", "checkFundsAndFee()"))),
        ("single wallet write gate", "_writeInFlight" in rpc
         and "_fundingTransferInFlight && !funding" in rpc
         and "funding: true" in send),
        ("auth policy/catalog and exact shortfall",
         all(s in service for s in ("campaignFunding(owner, intent.campaignId)", "listTokens()",
                                     "claimChainId()", "shortfall != intent.quote.amountWei",
                                     "requireRenewedPolicy", "journal.assertNoUnresolved"))),
        ("secure storage verified before broadcast",
         "await storage.writeAndVerify(storageKey, encoded)" in journal
         and "await storage.read(storageKey) != encoded" in journal
         and "await journal.recordSigned(record)" in service
         and "raw_transaction" not in journal),
        ("no journal/service direct network write",
         "sendRawTransaction(" not in journal and "sendRawTransaction(" not in service
         and "registerConfirmedFundingDeposit(" not in service),
        ("scope and observed nonce binding",
         "o.observedNonce == nonce" in domain and "row.matchesObservation(observation)" in journal
         and "transfers.requireRequest(" in panel and "transfers.recordObservation(latest)" in panel),
        ("only acknowledged matching credit resolves transfer",
         "FaucetFundingRecoveryState.creditedSnapshotPending" in journal
         and "FaucetFundingRecoveryState.alreadyCredited" not in journal
         and "reconcileAcknowledgement" in panel),
        ("human consent and lock/current owner",
         all(s in panel for s in ("Authorize and send once", "confirmed != true",
                                  "appLockStateControllerProvider", "walletControllerProvider",
                                  "sendReviewed("))),
        ("no literal escaped newline in affected screens",
         r"\\n" not in panel and r"\\n" not in screen),
        ("optional previous registration flags retained",
         panel.count("defaultValue: true") >= 2
         and "FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED" in panel),
        ("mock regression source exists",
         (ROOT / "test/features/faucet/faucet_funding_transfer_test.dart").is_file()),
    ]
    for name, passed in checks:
        print(f"{'PASS' if passed else 'FAIL'}: {name}")
    count = sum(passed for _, passed in checks)
    print(f"impl21 static checks: {count}/{len(checks)}")
    result = verify(ROOT, ROOT / "docs/phase10_impl21_delivery_manifest.json", args.strict) if args.check_delivery else 0
    return int(count != len(checks) or result)


if __name__ == "__main__":
    raise SystemExit(main())
