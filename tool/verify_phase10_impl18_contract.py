#!/usr/bin/env python3
"""Phase 10 impl18 structural regression and optional exact delivery verification."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8')

p = 'lib/features/faucet/'
domain = read(p + 'domain/faucet_campaign_funding.dart')
client = read(p + 'data/faucet_client.dart')
repo = read(p + 'application/faucet_owner_repository.dart')
ui = read(p + 'presentation/campaign_funding_panel.dart')
tests = read('test/features/faucet/faucet_campaign_funding_test.dart')
widgets = read('test/features/faucet/campaign_funding_panel_test.dart')
gate = read('test/features/faucet/campaign_funding_deposit_gate_test.dart')
plan = domain.split('class FaucetCampaignFundingPlan {', 1)[1].split('class FaucetFundingDepositResult {', 1)[0]
ack = domain.split('class FaucetFundingDepositResult {', 1)[1].split('class FaucetFundingDepositRequest {', 1)[0]
checks = {
    'historical-impl17': subprocess.run([sys.executable, str(ROOT/'tool/verify_phase10_impl17_contract.py')], capture_output=True).returncode == 0,
    'historical-impl17-1': subprocess.run([sys.executable, str(ROOT/'tool/verify_phase10_impl17_1_contract.py')], capture_output=True).returncode == 0,
    'budget-ceiling-gas-slots': '(f.budgetWei + f.perClaimWei - BigInt.one) ~/ f.perClaimWei' in plan,
    'exact-quote-and-overflow': 'slots * quote' in plan and 'target.bitLength <= 256' in plan and 'quote <= BigInt.zero' in plan,
    'credited-not-available-or-global': all(k in plan for k in ('f.tokenCreditedWei', 'f.gasCreditedWei')) and not any(k in plan for k in ('f.tokenAvailableWei', 'f.gasAvailableWei', 'distributorNativeBalanceWei', 'distributorTokenBalanceWei')),
    'no-float-money': not re.search(r'\bdouble\b|\.toDouble\(', plan),
    'no-negative-credit-target': 'required > credited ? required - credited : BigInt.zero' in plan,
    'no-plan-for-pending': "f.status == 'credited_chain_snapshot_pending'" in plan,
    'post-created-only': 'expectedStatuses: const {201}' in client and 'FaucetFundingDepositResult.fromCreatedResponse' in client,
    'get-still-strict': 'final snapshot = FaucetCampaignFunding.fromJson(json);' in client and 'expectedStatuses: const {200}' in client,
    'ack-identity': 'campaignId != expectedCampaignId' in ack and 'validOwnerResourceId(tokenId)' in ack,
    'only-specific-pending-tolerates-incomplete': "if (status != 'credited_chain_snapshot_pending') rethrow;" in ack,
    'ack-type-propagated': 'Future<FaucetFundingDepositResult> registerConfirmedFundingDeposit' in repo,
    'ui-checks-resource': 'result.tokenId != widget.campaign.tokenId' in ui and 'result.campaignId != widget.campaign.id' in ui,
    'ui-pending-clears-snapshot': re.search(r"_snapshot\s*=\s*result.status == 'credited_chain_snapshot_pending'\s*\? null\s*:\s*result.snapshot", ui) is not None,
    'ui-mutation-clears-ack-and-snapshot': '_submittedHashes.add(hash);' in ui and '_evidencePrepared = false;' in ui and '_snapshot = null;' in ui,
    'evidence-change-invalidates-ack': re.search(r'onChanged:\s*\(_\)\s*=>\s*setState\(\(\)\s*\{\s*_acknowledgeConfirmed = false;\s*_evidencePrepared = false;', ui) is not None,
    'same-panel-replay-block': '_submittedHashes.contains(hash)' in ui and '_submittedHashes.contains(evidence.txHash.toLowerCase())' in ui,
    'scope-revision-guard': '_scopeRevision++;' in ui and ui.count('revision != _scopeRevision') >= 4,
    'ui-separates-target-from-available': 'Full-budget funding estimate' in ui and 'Available campaign credit' in ui and 'They do not measure available credit' in ui,
    'plan-and-partial-201-mocks': all(s in tests for s in ('full-budget plan matches pilot', 'plan rounds up gas slots', 'overflow targets fail closed', 'POST 201 committed credit with missing ledger', 'partial 201 cannot acknowledge a different campaign')),
    'widget-read-and-gate-mocks': 'signed funding refresh shows exact full-budget plan' in widgets and 'confirmed evidence is bound to the hash and partial 201 blocks replay' in gate,
    'no-live-transfer-or-admin-api': 'sendRawTransaction(' not in ui and 'transferTokens(' not in ui and '/api/v1/admin/wallet' not in client and '0x5FA808' not in ui,
    'continuity': (ROOT/'.agent/step10.18.0.md').is_file() and (ROOT/'docs/phase10_impl18_funding_preparation_handoff.md').is_file(),
}
for key, ok in checks.items():
    print(('PASS' if ok else 'FAIL') + ': ' + key)
print(f'impl18 structural checks: {sum(checks.values())}/{len(checks)} PASS')
parser = argparse.ArgumentParser()
parser.add_argument('--check-delivery', action='store_true')
args = parser.parse_args()
if args.check_delivery:
    manifest = json.loads(read('docs/phase10_impl18_delivery_manifest.json'))
    valid = []
    for row in manifest['files']:
        f = ROOT / row['path']
        ok = f.is_file() and hashlib.sha256(f.read_bytes()).hexdigest() == row['sha256']
        valid.append(ok)
        if not ok:
            print('FAIL delivery file: ' + row['path'])
    print(f'impl18 delivery files: {sum(valid)}/{len(valid)} PASS')
    if not all(valid): sys.exit(1)
sys.exit(0 if all(checks.values()) else 1)
