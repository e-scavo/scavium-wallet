import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';

const _account = '0x52908400098527886E0F7030069857D2E4169EE7';
const _contract = '0x1111111111111111111111111111111111111111';
const _other = '0x2222222222222222222222222222222222222222';

class _TestSigner implements FaucetWalletMessageSigner {
  int count = 0;

  @override
  Future<String> signExactMessage({
    required String walletAddress,
    required String message,
  }) async {
    expect(walletAddress, _account);
    expect(message, 'exact-message');
    count++;
    return '0xabcdef';
  }
}

Erc20ContractInspection _snapshot({
  int? chainId,
  String address = _contract,
  String name = 'Verified Token',
  DateTime? time,
  String? owner,
}) => Erc20ContractInspection(
  chainId: chainId ?? AppConfig.current.chainId,
  blockNumber: 700,
  inspectedAtUtc: time ?? DateTime.now().toUtc(),
  contractAddress: address,
  name: name,
  symbol: 'VT',
  decimals: 18,
  declaredOwner: owner,
);

FaucetOwnerTokenRegistrationRequest _request({
  String address = _contract,
  String name = 'Verified Token',
}) => FaucetOwnerTokenRegistrationRequest(
  ownerAddress: _account,
  tokenId: 'vt_1',
  symbol: 'VT',
  name: name,
  contractAddress: address,
  decimals: 18,
  claimAmountWei: '1000000000000000000',
  dailyBudgetWei: '',
);

void main() {
  test(
    'read-only inspection distinguishes wallet owner() hint from authority',
    () {
      final unknown = _snapshot();
      expect(unknown.ownerFunctionMatches(_account), isNull);
      expect(_snapshot(owner: _account).ownerFunctionMatches(_account), isTrue);
      expect(_snapshot(owner: _other).ownerFunctionMatches(_account), isFalse);
      expect(unknown.toTokenInfo().contractAddress, _contract);
      expect(
        unknown.isForContract(_contract.toUpperCase().replaceFirst('0X', '0x')),
        isTrue,
      );
      expect(unknown.isForContract(_other), isFalse);
      expect(
        unknown.matchesMetadata(
          contract: _contract,
          tokenName: 'Verified Token',
          tokenSymbol: 'VT',
          tokenDecimals: 18,
        ),
        isTrue,
      );
      expect(
        unknown.matchesMetadata(
          contract: _contract,
          tokenName: 'Forged Token',
          tokenSymbol: 'VT',
          tokenDecimals: 18,
        ),
        isFalse,
      );
    },
  );

  test(
    'inspection expires after five minutes and rejects future timestamp',
    () {
      final now = DateTime.utc(2026, 12, 8, 12);
      expect(
        _snapshot(
          time: now.subtract(const Duration(minutes: 4)),
        ).isFreshAt(now),
        isTrue,
      );
      expect(
        _snapshot(
          time: now.subtract(const Duration(minutes: 6)),
        ).isFreshAt(now),
        isFalse,
      );
      expect(
        _snapshot(time: now.add(const Duration(seconds: 1))).isFreshAt(now),
        isFalse,
      );
    },
  );

  test('mismatched and stale inspection burns no wallet challenge', () async {
    var challengeCalls = 0;
    final signer = _TestSigner();
    final client = FaucetClient(
      client: MockClient((req) async {
        challengeCalls++;
        return http.Response('unexpected', 500);
      }),
      baseUrl: 'https://faucet.invalid',
    );
    final repo = FaucetOwnerRepository(
      client: client,
      proofService: FaucetWalletProofService(client: client, signer: signer),
    );
    final now = DateTime.now().toUtc();
    for (final snapshot in [
      _snapshot(chainId: 1),
      _snapshot(address: _other),
      _snapshot(name: 'Counterfeit Name'),
      _snapshot(time: now.subtract(const Duration(minutes: 10))),
    ]) {
      await expectLater(
        repo.registerInspectedToken(_request(), snapshot, nowUtc: now),
        throwsA(isA<FaucetException>()),
      );
    }
    expect(challengeCalls, 0);
    expect(signer.count, 0);
  });

  test(
    'matching fresh inspection produces one owner proof and one submission',
    () async {
      var challenges = 0;
      var submissions = 0;
      final signer = _TestSigner();
      final client = FaucetClient(
        client: MockClient((req) async {
          if (req.url.path == '/api/v1/wallet/challenge') {
            challenges++;
            return http.Response(
              jsonEncode({
                'id': 'ch_$challenges',
                'address': _account,
                'message': 'exact-message',
                'expires_at':
                    DateTime.now()
                        .toUtc()
                        .add(const Duration(minutes: 2))
                        .toIso8601String(),
              }),
              201,
            );
          }
          expect(req.url.path, '/api/v1/wallet/tokens/register');
          submissions++;
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['address'], _contract);
          expect(body['symbol'], 'VT');
          expect(body['wallet_challenge_id'], 'ch_1');
          return http.Response(
            jsonEncode({'ID': 'reg_1', 'TokenID': 'vt_1', 'Status': 'pending'}),
            202,
          );
        }),
        baseUrl: 'https://faucet.invalid',
      );
      final repo = FaucetOwnerRepository(
        client: client,
        proofService: FaucetWalletProofService(client: client, signer: signer),
      );
      final registration = await repo.registerInspectedToken(
        _request(),
        _snapshot(),
      );
      expect(registration.status, 'pending');
      expect(challenges, 1);
      expect(submissions, 1);
      expect(signer.count, 1);
    },
  );
}
