#!/usr/bin/env python3
"""Offline structural checks for impl10. NOT a Dart/Flutter test or E2E."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
checks = []

def check(name, ok):
    checks.append((name, bool(ok)))
    print(('PASS' if ok else 'FAIL') + ': ' + name)

def read(path):
    return (ROOT / path).read_text(encoding='utf-8')

repo = read('lib/features/faucet/data/tracked_contract_repository.dart')
model = read('lib/features/faucet/domain/tracked_erc20_contract.dart')
ui = read('lib/features/faucet/presentation/tracked_contracts_panel.dart')
owner = read('lib/features/faucet/presentation/faucet_owner_screen.dart')
rpc = read('lib/features/blockchain/data/scavium_rpc_service.dart')
inspection = read('lib/features/blockchain/domain/erc20_contract_inspection.dart')
tests = read('test/features/faucet/tracked_contract_repository_test.dart')
client = read('lib/features/faucet/data/faucet_client.dart')

check('storage schema versioned', "'version': 1" in repo and "decoded['version'] != 1" in repo)
check('Dart optional chain ID never evaluates runtime property as default',
      'int chainId = AppConfig.current.chainId' not in repo and
      repo.count('int? chainId,') >= 3 and
      repo.count('int? chainId,') ==
      repo.count('chainId ?? AppConfig.current.chainId'))
check('explicit chain override never deletes another chain',
      'chainId: 1,' in tests and 'contractAddress: _contract,' in tests)
check('storage has no proof/private-key fields', all(x not in repo for x in ('privateKey', 'wallet_signature', 'wallet_challenge_id')))
check('writes serialized across tabs', 'Future<void> _writeTail' in repo and '_serialized(() async {' in repo)
check('concurrent writes are covered', 'concurrent saves cannot silently overwrite' in tests and 'Future.wait([' in tests)
check('read account AND chain scoped', 'entry.trackedBy == normalized' in repo and 'entry.chainId == effectiveChainId' in repo)
check('write replaces matching account AND chain AND contract', all(x in repo for x in (
    'other.chainId == record.chainId', 'other.trackedBy == record.trackedBy', 'other.contractAddress == record.contractAddress')))
check('delete restricts account AND chain AND contract', all(x in repo for x in (
    'record.chainId == effectiveChainId', 'record.trackedBy == normalizedAccount', 'record.contractAddress == normalizedContract')))
check('fresh inspection gate before saving', 'inspection.isFreshAt(now)' in model and 'inspection.chainId != expectedChainId' in model)
check('reject non-ERC20 metadata', all(x in model for x in ('inspection.decimals > 36', 'inspection.name.trim().isEmpty', 'inspection.symbol.trim().isEmpty')))
check('reject zero deployment contract', 'Contract address must not be zero' in model)
check('observed bytecode fingerprint measured', 'Sha256().hash(code)' in rpc and 'codeSha256: codeSha256' in rpc)
check('code fingerprint remains advisory', 'proxy' in model and 'not an audit' in inspection)
check('watchlist UI included', 'class TrackedContractsPanel' in ui and 'Tab(text: \'My contracts\')' in owner)
check('source active account drives UI scope', 'address: address' in owner and 'account: widget.address' in ui)
check('register handoff does not pre-sign', 'widget.onRegisterContract(' in ui and 'record.contractAddress' in ui and 'initialContractAddress' in owner and '_hasCurrentInspection' in owner)
check('no signature or mutation in contract watchlist', all(x not in ui for x in (
    'signPersonalMessage', 'signChallengeMessage', 'registerInspectedToken', 'createCampaign(', 'sendTransaction(')))
check('reinspection is required before asset import', '_importIntoAssets' in ui and 'record.metadataMatches(fresh)' in ui)
check('unexpected changed source requires confirmation', 'Contract data changed' in ui and 'Update observation' in ui)
check('public catalog read only', '.listTokens()' in ui and 'matchingActiveCatalogToken' in model)
check('catalog matching filters real ERC20, exact address, symbol, decimals', all(x in model for x in (
    "token.type.toLowerCase() != 'erc20'", 'token.decimals == decimals', 'token.symbol == symbol', 'normalizeAddress(token.address!) == contractAddress')))
check('no new admin capability', '/api/v1/admin' not in ui and '/api/v1/admin' not in repo and '/api/v1/admin' not in client)
check('test covers scoped account isolation', 'listFor(account: _otherAccount)' in tests and 'remove(account: _account' in tests)
check('test covers bad version no silent overwrite', 'Unsupported' in repo and 'unsupported storage version is not silently overwritten' in tests)
check('test covers inspection expiry', 'now.subtract(const Duration(minutes: 6))' in tests)
check('test covers spoofed catalog/metadata', 'wrongDecimals' in tests and "name: 'Spoofed'" in tests)
check('previous owner register/campaign routes preserved', '/api/v1/wallet/tokens/register' in client and '/api/v1/wallet/campaigns' in client)
check('manual commands updated', 'tracked_contract_repository_test.dart' in read('.agent/commands.md'))
passed = sum(ok for _, ok in checks)
print(f'VERDICT: {passed}/{len(checks)} static checks PASS')
sys.exit(0 if passed == len(checks) else 1)
