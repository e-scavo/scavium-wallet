#!/usr/bin/env python3
"""Static, read-only acceptance for Wallet Phase 10 impl17."""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
def read(path):
    return (ROOT / path).read_text(encoding="utf-8")

domain = read("lib/features/faucet/domain/faucet_campaign_funding.dart")
client = read("lib/features/faucet/data/faucet_client.dart")
repo = read("lib/features/faucet/application/faucet_owner_repository.dart")
ui = read("lib/features/faucet/presentation/campaign_funding_panel.dart")
parent = read("lib/features/faucet/presentation/faucet_owner_screen.dart")
diagnostic = read("lib/features/faucet/domain/faucet_campaign_diagnostic.dart")
tests = read("test/features/faucet/faucet_campaign_funding_test.dart")
widgets = read("test/features/faucet/campaign_funding_panel_test.dart")
doc = read("docs/phase10_impl17_funding_panel_handoff.md")
checks = {
    "funding-model-exact-strings": all(
        f"amount('{key}')" in domain for key in (
            "budget_wei", "per_claim_wei", "token_credited_wei",
            "token_pending_wei", "token_spent_wei", "token_available_wei",
            "gas_credited_wei", "gas_spent_wei",
            "gas_pending_wei", "gas_available_wei", "affordable_claims"
        )
    ),
    "no-floating-point-money": "BigInt.parse(raw)" in domain and
        "raw is! String" in domain and
        not re.search(r"\.toDouble\(\)|\bdouble\.parse\(",domain),
    "real-statuses": all(s in domain for s in (
        "unfunded", "credited_unverified_balance", "funded",
        "shared_balance_insolvent", "insufficient_for_next_claim",
        "credited_chain_snapshot_pending")),
    "ledger-invariants": re.search(r"tokenSpentWei\s*\+\s*result\.tokenPendingWei", domain) is not None and
        re.search(r"gasSpentWei\s*\+\s*result\.gasPendingWei", domain) is not None,
    "signed-GET-endpoint": "/api/v1/wallet/campaigns/$campaignId/funding" in client and
        "queryParameters:" in client and
        "getOwnerCampaignFunding" in client,
    "signed-POST-endpoint": "/funding/deposits" in client and
        "registerOwnerCampaignFundingDeposit" in client,
    "proof-query-safe": "wallet_challenge_id" in client and
        "wallet_signature" in client and
        "_getJsonUri(uri" in client and
        "uri.path" in client,
    "repository-new-proof-each-time": repo.count("proofService.createProof(ownerAddress)") >= 2 and
        "client.getOwnerCampaignFunding(campaignId, proof)" in repo,
    "deposit-proof-preflight": "request.validate();" in repo and
        "proofService.createProof(request.ownerAddress)" in repo,
    "deposit-no-amount": all(k in domain for k in (
        "'owner_address': ownerAddress", "'wallet_challenge_id': challengeId",
        "'wallet_signature': signature", "'asset': asset",
        "'tx_hash': txHash")) and
        "'amount_wei':" not in domain and "'recipient':" not in domain,
    "deposit-hash-strict": r"0x[0-9a-fA-F]{64}" in domain and
        "asset != 'erc20' && asset != 'scv'" in domain,
    "no-admin-API": "/api/v1/admin/wallet" not in client[
        client.index("Future<FaucetCampaignFunding> getOwnerCampaignFunding"):],
    "read-only-gate-default-on": "FAUCET_FUNDING_API_6562_ENABLED" in ui and
        re.search(r"fundingApi6562Deployed = bool.fromEnvironment\([\s\S]{0,135}defaultValue: true",ui) is not None,
    "deposit-gate-separate-default-off":
        "FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED" in ui and
        re.search(r"fundingDepositRegistrationAuthorized = bool.fromEnvironment\([\s\S]{0,135}defaultValue: false",ui) is not None,
    "read-only-gate-honored-when-disabled":
        "if (_busy || !fundingApi6562Deployed) return;" in ui,
    "no-deposit-post-on-6561":
        "!fundingApi6562Deployed" in ui and
        "!fundingDepositRegistrationAuthorized" in ui,
    "no-transfer-action": all(x not in ui for x in (
        "sendRawTransaction(", "transferTokens(", "sendEther(")),
    "no-hardcoded-distributor":
        "0x5FA808" not in ui and "0x5FA808" not in client,
    "ui-shows-distinct-balances": all(x in ui for x in (
        "f.budgetWei", "f.tokenCreditedWei", "f.tokenPendingWei",
        "f.tokenSpentWei", "f.tokenAvailableWei", "f.gasCreditedWei",
        "f.gasPendingWei", "f.gasSpentWei", "f.gasAvailableWei",
        "f.affordableClaims", "f.latestDepositAt",
        "f.currentGasPriceWei", "f.nextClaimGasCeilingWei")),
    "shared-balances-not-credited": "GLOBAL, not owner credit" in ui and
        "NOT a campaign reserve" in ui,
    "no-stale-snapshot": "_snapshot = null; // Never show stale" in ui and
        "didUpdateWidget" in ui,
    "account-scoped-parent": "CampaignFundingPanel(" in parent and
        "ownerAddress: widget.address" in parent and
        "campaign: c" in parent,
    "explicit-preparation-not-broadcast":
        "Validate evidence locally" in ui and
        "no on-chain transfer" in ui and
        "registerConfirmedFundingDeposit(request)" in ui,
    "funding-safe-diagnostic-paths": "GET /api/v1/wallet/campaigns/{id}/funding" in diagnostic and
        "POST /api/v1/wallet/campaigns/{id}/funding/deposits" in diagnostic,
    "error-classification": all(x in ui for x in (
        "funding_deposit_already_credited",
        "funding_deposit_unconfirmed", "statusCode == 404",
        "FaucetCampaignDiagnostic.fromError(error)")),
    "no-unwanted-replays": "Never retry" in client and
        "Do not replay" in ui and
        "No transfer" in ui,
    "all-required-mocks": all(x in tests for x in (
        "GET funding uses fresh proof",
        "POST only registers a confirmed hash",
        "409 duplicate", "JSON number",
        "status: 'credited_chain_snapshot_pending'",
        "optional live chain snapshot")),
    "widgets-gated": "fundingApi6562Deployed, isTrue" in widgets and
        "register.onPressed, isNull" in widgets,
    "handoff-and-agent": all((ROOT / x).exists() for x in (
        ".agent/step10.17.0.md", "docs/phase10_impl17_funding_panel_handoff.md"))
        and "TESTNET still runs **6561**" in doc,
}
failed = [k for k,v in checks.items() if not v]
for k,v in checks.items():
    print(("PASS" if v else "FAIL")+": "+k)
print(f"impl17 structural checks: {len(checks)-len(failed)}/{len(checks)} PASS")
sys.exit(bool(failed))
