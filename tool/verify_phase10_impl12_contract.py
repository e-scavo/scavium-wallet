#!/usr/bin/env python3
"""Read-only static integration checks for impl12 (NOT Flutter compilation)."""
import hashlib
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
checks = []

def check(name, passed):
    checks.append((name, bool(passed)))
    print(('PASS' if passed else 'FAIL') + ': ' + name)

def read(path):
    return (ROOT / path).read_text(encoding='utf-8')

sol = (ROOT / 'contracts/ScaviumFixedSupplyERC20.sol').read_bytes().replace(b'\r\n', b'\n')
model = read('lib/features/contracts/domain/erc20_deployment_artifact.dart')
sha = hashlib.sha256(sol).hexdigest()
check('pinned-template-source-sha', sha in model)
check('no-mint-or-proxy-in-source', 'function mint(' not in sol.decode() and
      'delegatecall' not in sol.decode() and 'selfdestruct' not in sol.decode())
check('owner-authority-in-source', 'function owner()' in sol.decode() and
      'function transferOwnership(' in sol.decode())
check('erc20-allowance-functions', all(q in sol.decode() for q in
      ('function transfer(', 'function transferFrom(', 'function approve(', 'function balanceOf(', 'function allowance(')))
check('compiled-artifact-ABI-and-hash-check', 'bytecode_sha256' in model and
      'actualHash.bytes' in model and "matches('constructor'" in model)
check('constructor-overflow-and-decimals-check',
      'BigInt.one << 256' in model and 'decimals > 18' in model)
rpc = read('lib/features/blockchain/data/scavium_rpc_service.dart')
check('quote-checks-chain', 'quoteContractDeployment' in rpc and
      'chainId != BigInt.from(AppConfig.current.chainId)' in rpc)
check('quote-validates-balance-nonce-and-gas', all(s in rpc for s in
      ('balance < maxFee', 'getTransactionCount(', 'getGasPrice()', 'estimateGas(sender: from, data: creationPayload)')))
check('signed-create-explicit-chain-and-nonce', all(s in rpc for s in
      ('to: null,', 'nonce: quote.nonce', 'chainId: quote.chainId', 'fetchChainIdFromNetworkId: false')))
check('single-write-no-fallback-retry', 'broadcastContractDeployment' in rpc and
      'return _executeWriteOnActiveRpc' in rpc and 'broadcastStarted = true;' in rpc)
check('quote-expiry-and-payload-binding', 'seconds: 90' in read(
      'lib/features/contracts/domain/contract_deployment_quote.dart') and
      'bytesToHex(digest.bytes) != quote.payloadSha256' in rpc)
repo = read('lib/features/contracts/data/contract_deployment_repository.dart')
coord = read('lib/features/contracts/application/contract_deployment_coordinator.dart')
check('journal-fails-closed-on-corrupt', 'Unsupported contract deployment journal' in repo)
check('journal-before-broadcast', coord.index('await journal.prepare(record)') <
      coord.index('await rpc.broadcastContractDeployment('))
check('ambiguous-broadcast-is-unknown', "state: 'unknown'" in coord and
      'Do NOT retry' in read('lib/features/contracts/presentation/contract_deploy_screen.dart'))
# The impl14 acceptance predicate moved to a dedicated pure domain function;
# keep the original receipt+inspection requirement and follow the new helper.
acceptance = read('lib/features/contracts/domain/contract_deployment_acceptance.dart') if 'ContractDeploymentAcceptance.matches(' in coord else coord
check('receipt-and-onchain-erc20-verification', all(s in coord for s in
      ('receipt.status == false', 'receipt.contractAddress', 'getDeploymentReceipt(', 'inspectErc20Contract('))
      and ('observation.declaredOwner' in coord or 'inspection.declaredOwner' in acceptance))
check('per-account-chain-journal', 'r.chainId == AppConfig.current.chainId' in repo and
      'r.account == normalized' in repo)
check('owner-tab-navigation', 'ContractDeployScreen(' in read(
      'lib/features/faucet/presentation/tracked_contracts_panel.dart'))
check('explicit-human-confirmation', 'Sign and broadcast once' in read(
      'lib/features/contracts/presentation/contract_deploy_screen.dart'))
check('no-compiled-bytecode-shipped', not any((ROOT / 'assets').rglob('*.bin')) and
      not any((ROOT / 'contracts').rglob('*.bin')))
check('tests-added', all((ROOT / p).is_file() for p in
      ('test/features/contracts/erc20_deployment_artifact_test.dart',
       'test/features/contracts/contract_deployment_repository_test.dart',
       'test/features/contracts/test_compile_scavium_erc20.py')))
print(f'impl12 static checks: {sum(p for _, p in checks)}/{len(checks)} PASS')
sys.exit(0 if all(p for _, p in checks) else 1)
