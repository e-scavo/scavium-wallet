#!/usr/bin/env python3
"""Read-only targeted checks for Wallet Phase 10 impl12.1, not a Flutter compiler."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
rpc = (ROOT / 'lib/features/blockchain/data/scavium_rpc_service.dart').read_text(encoding='utf-8')
wallet_repo = (ROOT / 'lib/features/wallet/domain/wallet_repository.dart').read_text(encoding='utf-8')
checks = [
    ('repository-returns-ethprivatekey', 'Future<EthPrivateKey> credentialsForActiveAccount();' in wallet_repo),
    ('deprecated-address-call-removed', 'await credentials.extractAddress()' not in rpc),
    ('uses-synchronous-address', 'final signer = credentials.address;' in rpc),
    ('signer-mismatch-still-rejected', "signer.hex.toLowerCase() != quote.sender.toLowerCase()" in rpc and 'Signing credentials do not match preview account' in rpc),
    ('profile-and-payload-guards-remain', 'profile.activeAccount.address.toLowerCase()' in rpc and 'bytesToHex(digest.bytes) != quote.payloadSha256' in rpc),
    ('nonce-chain-recheck-remains', 'pendingNonce != quote.nonce' in rpc and 'await web3.getChainId() != BigInt.from(quote.chainId)' in rpc),
    ('single-broadcast-path-remains', 'return _executeWriteOnActiveRpc((web3) async {' in rpc and 'broadcastStarted = true;' in rpc),
    ('no-deprecated-use-in-code', '.extractAddress()' not in '\n'.join(line for line in rpc.splitlines() if not line.lstrip().startswith('//'))),
]
for name, passed in checks:
    print(('PASS' if passed else 'FAIL') + ': ' + name)
print(f'impl12.1 static checks: {sum(ok for _, ok in checks)}/{len(checks)} PASS')
sys.exit(0 if all(passed for _, passed in checks) else 1)
