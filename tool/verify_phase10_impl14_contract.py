#!/usr/bin/env python3
"""Static impl14 assurance contract; supplemental to actual Flutter tests.

Does not compile Dart, make network calls, inspect private keys, or deploy.
"""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
checks = []
def src(path):
    return (ROOT / path).read_text(encoding='utf-8')
def check(label, assertion):
    checks.append((label, bool(assertion)))
    print(('PASS' if assertion else 'FAIL') + ': ' + label)

address = src('lib/features/contracts/domain/contract_create_address.dart')
acceptance = src('lib/features/contracts/domain/contract_deployment_acceptance.dart')
coordinator = src('lib/features/contracts/application/contract_deployment_coordinator.dart')
rpc = src('lib/features/blockchain/data/scavium_rpc_service.dart')
screen = src('lib/features/contracts/presentation/contract_deploy_screen.dart')
tests = src('test/features/contracts/contract_deployment_acceptance_test.dart')
journal = src('lib/features/contracts/data/contract_deployment_repository.dart')

check('create-hash-keccak256', 'keccak256(' in address and 'hash.length - 20' in address)
check('rlp-address-is-20-bytes', '0x94' in address and 'address.length != 20' in address)
check('rlp-empty-zero', 'nonce == 0' in address and '0x80' in address)
check('rlp-small-and-multibyte-nonces', 'bytes.single < 0x80' in address and '0x80 + bytes.length' in address)
check('rlp-list-prefix', '0xc0 + content.length' in address)
check('reject-negative-nonce', 'nonce < 0' in address)
check('create-receipt-address-match', 'fromSenderAndNonce(' in acceptance and
      'normalizeContractAddress(receiptContractAddress)' in acceptance and
      'normalizeContractAddress(expectedAddress)' in acceptance)
check('same-inspected-address', 'inspection.isForContract(receiptContractAddress)' in acceptance)
check('metadata-owner-chain-and-code', all(t in acceptance for t in (
      'record.chainId == inspection.chainId', 'inspection.name == record.name',
      'inspection.symbol == record.symbol', 'inspection.decimals == record.decimals',
      'inspection.declaredOwner', 'inspection.codeSha256')))
check('fixed-supply-check', 'BigInt.parse(record.wholeSupply)' in acceptance and
      'BigInt.from(10).pow(record.decimals)' in acceptance and
      'observedTotalSupply == expectedSupply' in acceptance)
check('rpc-totalSupply-on-configured-chain', 'getErc20TotalSupply(' in rpc and
      "erc20.function('totalSupply')" in rpc and
      "StateError('Wrong chain for ERC-20 total supply')" in rpc)
check('no-missing-supply-fallback', 'Malformed ERC-20 total supply' in rpc and
      'Invalid ERC-20 total supply' in rpc)
check('receipt-verified-before-acceptance',
      coordinator.index('receipt.status == false') <
      coordinator.index('ContractDeploymentAcceptance.matches(') <
      coordinator.index("state: 'confirmed'"))
check('mismatch-fails-closed',
      bool(re.search(r'if\s*\(!ContractDeploymentAcceptance\.matches\([\s\S]*?\)\)\s*\{[\s\S]*?state:\s*[\'\"]review', coordinator)))
check('read-only-acceptance-path',
      'getErc20TotalSupply(contractAddress)' in coordinator and
      'inspectErc20Contract(contractAddress)' in coordinator and
      'sendRawTransaction' not in coordinator[coordinator.index('Future<ContractDeploymentRecord> reconcile('):])
check('predicted-address-visible', 'Predicted CREATE address:' in screen and
      'ContractCreateAddress.fromSenderAndNonce(' in screen)
check('no-unrequested-broadcasts', 'onSignedTransactionReady' in coordinator and
      'await journal.prepare(record)' in coordinator and
      coordinator.index('await journal.prepare(record)') < coordinator.index('await rpc.broadcastContractDeployment('))
check('journal-is-still-fail-closed', 'Unsupported contract deployment journal' in journal and
      'Cannot replace the signed transaction hash' in journal)
check('vectors-cover-rlp-boundaries', all(f'{x}:' in tests for x in (0,1,127,128,255,256)))
check('negative-acceptance-tests', all(x in tests for x in (
      'rejects forged receipt address', 'rejects supply, metadata, owner and bytecode changes',
      'observedTotalSupply:', 'inspection: _observation(owner: null)')))
check('handoff-present', (ROOT/'docs/phase10_impl14_deployment_acceptance.md').is_file() and
      (ROOT/'.agent/step10.14.0.md').is_file())

print(f'impl14 static checks: {sum(ok for _,ok in checks)}/{len(checks)} PASS')
sys.exit(0 if all(ok for _,ok in checks) else 1)
