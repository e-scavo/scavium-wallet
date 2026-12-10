#!/usr/bin/env python3
"""Source-contract and portable manifest checks; not Dart execution."""
import argparse
import subprocess
import sys
from pathlib import Path
from verify_delivery_manifest import verify

ROOT = Path(__file__).resolve().parents[1]
P = "lib/features/faucet/"


def source(path):
    return (ROOT / path).read_text(encoding="utf-8")


def ordered(text, *tokens):
    cursor = 0
    for token in tokens:
        pos = text.find(token, cursor)
        if pos < 0:
            return False
        cursor = pos + len(token)
    return True


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check-delivery", action="store_true")
    parser.add_argument("--strict", action="store_true")
    args = parser.parse_args()
    prior = subprocess.run(
        [sys.executable, "-B", str(ROOT / "tool/verify_phase10_impl21_2_contract.py")],
        check=False,
    ).returncode
    panel = source(P + "presentation/campaign_funding_panel.dart")
    lookup = panel.split("Future<void> _reconcilePreviousDeposit()", 1)[1].split(
        "Future<void> _register()", 1
    )[0]
    register = panel.split("Future<void> _register()", 1)[1].split(
        "Widget _fundingPolicyDetails()", 1
    )[0]
    model = source(P + "domain/faucet_funding_reconciliation.dart")
    repository = source(P + "application/faucet_owner_repository.dart")
    client = source(P + "data/faucet_client.dart")
    get = client.split("Future<FaucetFundingReconciliation> getOwnerFundingDepositStatus(", 1)[1].split(
        "Future<FaucetFundingDepositResult> registerOwnerCampaignFundingDeposit(", 1
    )[0]
    journal = source(P + "data/faucet_funding_recovery_journal.dart")
    record = source(P + "domain/faucet_funding_recovery.dart")
    absence = journal.split("Future<FaucetFundingRecoveryRecord> recordNotCredited(", 1)[1].split(
        "Future<void> beginReconciledSubmission(", 1
    )[0]
    retry = journal.split("Future<void> beginReconciledSubmission(", 1)[1].split(
        "Future<FaucetFundingRecoveryRecord> reconcileCredited(", 1
    )[0]
    tests = source("test/features/faucet/faucet_funding_reconciliation_test.dart")
    checks = [
        ("prior 21.1 and 21.2 source contracts", prior == 0),
        ("signed exact-hash GET only", all(s in get for s in (
            "/funding/deposits/", "'asset': request.asset", "'wallet_challenge_id'",
            "'wallet_signature'", "expectedStatuses: const {200}", "_getJsonUri("
        )) and "_postJson(" not in get and "'amount_wei'" not in get),
        ("fresh proof and scope", ordered(
            repository.split("Future<FaucetFundingReconciliation> fundingDepositStatus(", 1)[1],
            "expected.request.validate()", "proofService.createProof(", "getOwnerFundingDepositStatus("
        )),
        ("strict response identity and exact wei", all(s in model for s in (
            "expected.chainId.toString()", "request.campaignId", "expected.tokenId",
            "request.ownerAddress.toLowerCase()", "request.asset",
            "request.txHash.toLowerCase()", "amount != expected.amountWei",
            "amount != '0'", "status != 'credited' && status != 'not_credited'"
        ))),
        ("lookup never POSTs or broadcasts", "registerConfirmedFundingDeposit(" not in lookup
            and "sendReviewed(" not in lookup and "beginSubmission(" not in lookup),
        ("absence observation keeps durable barrier", "expected.state," in absence
            and "reason: 'server_not_credited'" in absence
            and "rejectedNoCredit" not in absence),
        ("manual retry revalidates exact evidence and latest status", ordered(
            register, "!_acknowledgeConfirmed", "service.inspect(",
            "transfers.recordObservation(latest)", "repository.fundingDepositStatus(",
            "journal.beginReconciledSubmission(", "repository.registerConfirmedFundingDeposit("
        ) and register.count("repository.registerConfirmedFundingDeposit(") == 1),
        ("positive lookup reconciles without POST", "journal.reconcileCredited(" in lookup
            and "transfers.reconcileAcknowledgement(credited)" in lookup
            and ordered(register, "if (status.credited)", "journal.reconcileCredited(",
                        "transfers.reconcileAcknowledgement(credited)", "return;",
                        "journal.beginReconciledSubmission(")),
        ("CAS, in-process exclusion and persisted uncertainty", all(s in journal for s in (
            "jsonEncode(records[i].toJson()) != jsonEncode(expected.toJson())",
            "status.freshAt(", "_active.contains(", "await storage.getString(storageKey) != encoded",
        )) and all(s in retry for s in (
            "expected.history.last.reason != 'server_not_credited'",
            "expected.matchesObservation(observation)", "policy?.freshAt(",
            "FaucetFundingRecoveryState.submittedUnknown", "await _save(records)",
        )) and "journal.acquireOperation(hash)" in lookup and "journal.releaseOperation(hash)" in lookup
            and "journal.acquireOperation(hash)" in register and "journal.releaseOperation(hash)" in register),
        ("422 remains blocked; v1 history is additive", "recordInvalidRejection(submitting)" in register
            and "post_422_invalid" in journal and "if (history.isNotEmpty) 'history'" in record
            and "json['version'] != 1" in journal and "'version': 1" in journal),
        ("active owner, chain, lock and context guards", all(s in lookup and s in register for s in (
            "appLockStateControllerProvider", "walletControllerProvider",
            "AppConfig.current.chainId != chain", "_scopeRevision", "_txHash.text"
        ))),
        ("visual pending-transfer protection and pre-dialog journal check",
            "_hasUnresolvedTransfer" in panel and "Unresolved funding transfer." in panel
            and ordered(panel.split("Future<void> _reviewFundingTransfer()", 1)[1],
                        "transferJournal.listFor(", "saved.any(", "showDialog<bool>(")),
        ("safe reconciliation diagnostic", "/funding/deposits/{hash}" in source(
            P + "domain/faucet_campaign_diagnostic.dart")),
        ("mock regression sources", all(s in tests for s in (
            "legacy 422 recovery UI", "scenario == 'race'", "scenario == 'conflict'",
            "scenario == 'rejected'", "posts, 0", "HTTP $httpStatus never means not_credited",
            "failed reconciliation write stays blocked",
        ))),
    ]
    for name, passed in checks:
        print(f"{'PASS' if passed else 'FAIL'}: {name}")
    count = sum(passed for _, passed in checks)
    print(f"impl21.3 static checks: {count}/{len(checks)}")
    delivery = verify(ROOT, ROOT / "docs/phase10_impl21_3_delivery_manifest.json", args.strict) if args.check_delivery else 0
    return int(count != len(checks) or delivery)


if __name__ == "__main__":
    raise SystemExit(main())
