#!/usr/bin/env python3
"""Offline structural regressions for impl13; no Flutter or RPC execution.

This is not a Dart compiler or an on-chain acceptance test.
"""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]


def has_signed_journal_ack(source: str) -> bool:
    """Detect the exact signed-hash journal callback across Dart formatting.

    This is a static shape check, not a proof of runtime crash durability.
    Enforce the state and hash binding rather than one fragile text layout.
    """
    return re.search(
        r"\bonSignedTransactionReady\s*:\s*"
        r"\(\s*signedHash\s*\)\s*=>\s*"
        r"journal\s*\.\s*transition\s*\(\s*"
        r"id\s*:\s*record\s*\.\s*id\s*,\s*"
        r"state\s*:\s*'signed'\s*,\s*"
        r"txHash\s*:\s*signedHash\s*,?\s*\)",
        source,
    ) is not None


def body(path):
    return (ROOT / path).read_text(encoding='utf-8')

rpc = body('lib/features/blockchain/data/scavium_rpc_service.dart')
coordinator = body('lib/features/contracts/application/contract_deployment_coordinator.dart')
journal = body('lib/features/contracts/data/contract_deployment_repository.dart')
record = body('lib/features/contracts/domain/contract_deployment_record.dart')
intent = body('lib/features/contracts/domain/contract_deployment_intent.dart')
ui = body('lib/features/contracts/presentation/contract_deploy_screen.dart')
compiler = body('tool/compile_scavium_erc20.py')
checks = {
    'pinned-compiler': 'solc 0.8.30' in compiler,
    'recompile-verify': 'reference = compile_artifact(solc, SOURCE.read_bytes())' in compiler,
    'verified-abi-and-bytecode': all(t in compiler for t in ("'creation_bytecode'", "'abi'", 'claimed.get(key) != reference[key]')),
    'verify-no-file-overwrite': 'if args.verify_artifact is not None:' in compiler and 'return 0' in compiler,
    'sign-before-send': rpc.index('await web3.signTransaction(') < rpc.index('await web3.sendRawTransaction(signed)'),
    'hash-of-signed-rlp': "bytesToHex(keccak256(signed))" in rpc,
    'acknowledge-before-send': rpc.index('await onSignedTransactionReady(predictedHash)') < rpc.index('await web3.sendRawTransaction(signed)'),
    'no-sendTransaction-create': 'return web3.sendTransaction(' not in rpc[rpc.index('Future<String> broadcastContractDeployment'): rpc.index('Future<TransactionInformation?> getDeploymentTransaction')],
    'single-raw-send': rpc.count('web3.sendRawTransaction(signed)') == 1,
    'mismatched-rpc-hash-blocked': 'rpcHash.toLowerCase() != predictedHash.toLowerCase()' in rpc,
    'read-transaction-chain-guard': 'Wrong chain for deployment transaction' in rpc,
    'journal-hash-before-broadcast': has_signed_journal_ack(coordinator),
    'signed-hash-required': "if (state == 'signed' && txHash == null)" in journal,
    'hash-cannot-be-replaced': 'Cannot replace the signed transaction hash' in journal,
    'signed-and-review-block-duplicates': "state == 'signed'" in record and "state == 'review'" in record,
    'state-compatibility': "'prepared': {'not_sent', 'signed', 'unknown', 'submitted'}" in journal,
    'journal-v1-read-v2-write': "json['version'] != 1 && json['version'] != 2" in journal and "'version': 2" in journal,
    'chain-and-input-match': 'ContractDeploymentIntent.matches(' in coordinator and 'bytesToHex(payloadHash.bytes) == record.payloadSha256' in intent,
    'receipt-hash-match': 'receipt.transactionHash' in coordinator,
    'never-auto-rebroadcast': coordinator.count('rpc.broadcastContractDeployment(') == 1,
    'unknown-preserves-journal': "await journal.transition(id: record.id, state: 'unknown')" in coordinator,
    'wait-for-transaction-lookup': coordinator.index('rpc.getDeploymentTransaction(') < coordinator.index('rpc.getDeploymentReceipt('),
    'review-blocked': "'review': {'review', 'confirmed', 'reverted'}" in journal and "state == 'review'" in record,
    'ui-known-hash': 'The signed transaction hash is saved before broadcasting' in ui,
    'tests-for-broadcast-order': 'signed hash survives timeout and cannot be replaced' in body('test/features/contracts/contract_deployment_repository_test.dart'),
    'tests-for-create-identity': 'matches only the actual CREATE hash' in body('test/features/contracts/contract_deployment_intent_test.dart'),
    'compiler-tamper-test': 'test_artifact_verification_recompiles_and_rejects_rehashed_bytecode' in body('test/features/contracts/test_compile_scavium_erc20.py'),
}
if __name__ == '__main__':
    for name, passed in checks.items():
        print(('PASS' if passed else 'FAIL') + ': ' + name)
    print(f'impl13 structural checks: {sum(checks.values())}/{len(checks)} PASS')
    sys.exit(0 if all(checks.values()) else 1)
