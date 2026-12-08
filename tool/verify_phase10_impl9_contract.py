#!/usr/bin/env python3
"""Focused offline structural/contract checks for Wallet Phase 10 impl9.

This is NOT Dart compilation, Flutter tests, or live RPC acceptance.
Usage: python3 tool/verify_phase10_impl9_contract.py [--faucet-root PATH]
"""
from pathlib import Path
import argparse
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
checks = []

def check(name, value):
    success = bool(value)
    checks.append((name, success))
    print(('PASS' if success else 'FAIL') + ': ' + name)

def read(name):
    return (ROOT / name).read_text(encoding='utf-8')

p = argparse.ArgumentParser()
p.add_argument('--faucet-root', type=Path)
args = p.parse_args()

rpc = read('lib/features/blockchain/data/scavium_rpc_service.dart')
model = read('lib/features/blockchain/domain/erc20_contract_inspection.dart')
repo = read('lib/features/faucet/application/faucet_owner_repository.dart')
ui = read('lib/features/faucet/presentation/faucet_owner_screen.dart')
tests = read('test/features/faucet/owner_erc20_preflight_test.dart')
client = read('lib/features/faucet/data/faucet_client.dart')

check('strict RPC inspection exported', 'Future<Erc20ContractInspection> inspectErc20Contract(' in rpc)
check('chain checked before reading code', rpc.index('final chainId = await web3.getChainId();', rpc.index('inspectErc20Contract')) < rpc.index('final code = await web3.getCode(address);'))
check('same RPC call verifies chain and code', 'return _executeReadWithFallback((web3) async {' in rpc[rpc.index('inspectErc20Contract'):])
check('wrong chain refused', 'chainId != BigInt.from(AppConfig.current.chainId)' in rpc)
check('empty code refused', 'if (code.isEmpty)' in rpc)
check('strict name and symbol returned', "erc20.function('name')" in rpc and "erc20.function('symbol')" in rpc)
check('strict decimals returned', "erc20.function('decimals')" in rpc and 'decimalsRaw > BigInt.from(36)' in rpc)
check('no placeholder metadata in strict inspector', "'Unknown Token'" not in rpc[rpc.index('inspectErc20Contract'):rpc.index('Future<TokenInfo> loadTokenMetadata')])
check('owner is only an advisory hint', 'ownerFunctionMatches' in model and 'Faucet must' in model)
check('inspection retains network, block, time and contract', all(n in model for n in ('chainId;', 'blockNumber;', 'inspectedAtUtc;', 'contractAddress;')))
check('inspection rejects stale timestamp', 'age <= maximumAge' in model and '!age.isNegative' in model)
check('signed registration matches inspection', 'registerInspectedToken' in repo and 'inspection.matchesMetadata' in repo)
check('register gate precedes proof', repo.index('inspection.matchesMetadata') < repo.index('proofService.createProof(request.ownerAddress)'))
check('screen requires gate', '_hasCurrentInspection' in ui and '.registerInspectedToken(request, inspected)' in ui)
check('no raw RPC error surfaced', "catch (_)" in ui and 'Unable to verify an ERC-20' in ui)
check('contract input change invalidates preflight', '_contract.addListener(_onContractChanged)' in ui and '_inspection = null' in ui)
check('strict metadata auto-filled', all(x in ui for x in ('_name.text = inspected.name', '_symbol.text = inspected.symbol', '_decimals.text = inspected.decimals.toString()')))
check('local wallet import uses repository, not Faucet admin', 'tokenRegistryRepositoryProvider' in ui and 'addToken(inspected.toTokenInfo())' in ui)
check('catalog verified before campaign handoff', 'if (_listedInPublicCatalog!)' in ui and 'onCampaignForToken' in ui)
check('new owner campaign is not auto-created', '.createCampaign(' not in ui[ui.index('class _RegisterTokenPanel'):ui.index('class _OwnerCampaignPanel')])
check('owner proof still from real challenge', 'FaucetWalletProofService' in repo and 'proofService.createProof' in repo)
check('no admin route in owner client', '/api/v1/admin' not in client and '/api/v1/admin' not in repo)
check('existing campaign routes preserved', all(x in client for x in ('/api/v1/wallet/campaigns', '/api/v1/wallet/tokens/register')))
check('tests cover no challenge on invalid inspection', 'expect(challengeCalls, 0)' in tests)
check('tests cover valid signed submission', 'expect(submissions, 1)' in tests and 'expect(signer.count, 1)' in tests)
check('tests cover owner hint non-authority', 'ownerFunctionMatches(_account), isNull' in tests)

if args.faucet_root:
    handler = (args.faucet_root / 'cmd/scavium-faucet/internal/httpapi/handler.go')
    if not handler.is_file():
        print('ERROR: Faucet handler unavailable', file=sys.stderr)
        sys.exit(2)
    go = handler.read_text(encoding='utf-8')
    check('Faucet 6558 registration route exists', '"/api/v1/wallet/tokens/register"' in go)
    check('Faucet 6558 registration uses signed wallet challenge', 'WalletChallengeID: body.WalletChallengeID, WalletSignature: body.WalletSignature' in go)
    check('Faucet 6558 owner campaign create is distinct', 'func handleWalletOwnerCampaigns(' in go)
    check('Faucet 6558 public token catalog exists', '"/api/v1/tokens"' in go)
else:
    print('INFO: independent backend cross-checks skipped (pass --faucet-root)')

passed = sum(ok for _, ok in checks)
print(f'VERDICT: {passed}/{len(checks)} static checks PASS')
sys.exit(0 if passed == len(checks) else 1)
