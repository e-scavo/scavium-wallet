import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';

const owner = '0x52908400098527886E0F7030069857D2E4169EE7';
const tokenAddress = '0x1111111111111111111111111111111111111111';

class _Signer implements FaucetWalletMessageSigner {
  int count = 0;
  @override
  Future<String> signExactMessage({
    required String walletAddress,
    required String message,
  }) async {
    expect(walletAddress, owner);
    expect(message, 'exact owner proof message\n');
    count++;
    return '0xabcdef';
  }
}

FaucetOwnerRepository _repository(MockClient httpClient, _Signer signer) {
  final client = FaucetClient(
    client: httpClient,
    baseUrl: 'https://faucet.test',
  );
  return FaucetOwnerRepository(
    client: client,
    proofService: FaucetWalletProofService(client: client, signer: signer),
  );
}

http.Response _challenge(int sequence) => http.Response(
  jsonEncode({
    'id': 'ch_$sequence',
    'address': owner,
    'message': 'exact owner proof message\n',
    'expires_at':
        DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 5))
            .toIso8601String(),
  }),
  201,
);

FaucetOwnerTokenRegistrationRequest registration({String? tokenId}) =>
    FaucetOwnerTokenRegistrationRequest(
      ownerAddress: owner,
      tokenId: tokenId ?? 'sample',
      symbol: 'SAMPLE',
      name: 'Sample token',
      contractAddress: tokenAddress,
      decimals: 18,
      claimAmountWei: '1000000000000000000',
      dailyBudgetWei: '',
    );

FaucetOwnerCampaignRequest campaign({String? expected, String? key}) =>
    FaucetOwnerCampaignRequest(
      ownerAddress: owner,
      id: 'my_campaign',
      name: 'My campaign',
      tokenId: 'sample',
      scope: 'public',
      budgetWei: '1000000000000000000',
      enabled: false,
      startsAt: '',
      endsAt: '',
      expectedUpdatedAt: expected,
      requestKey: key,
    );

Map<String, dynamic> campaignResponse() => {
  'ID': 'my_campaign',
  'Name': 'My campaign',
  'TokenID': 'sample',
  'Scope': 'public',
  'BudgetWei': '1000000000000000000',
  'Enabled': false,
  'OwnerAddress': owner,
  'StartsAt': null,
  'EndsAt': null,
  'UpdatedAt': '2026-12-07T10:00:00.123456789Z',
};

void main() {
  test(
    'owner ERC-20 registration uses real 6558 route and never claims publication',
    () async {
      final signer = _Signer();
      var challenges = 0;
      final repo = _repository(
        MockClient((request) async {
          if (request.url.path == '/api/v1/wallet/challenge') {
            challenges++;
            expect(jsonDecode(request.body), {'address': owner});
            return _challenge(challenges);
          }
          expect(request.url.path, '/api/v1/wallet/tokens/register');
          expect(request.method, 'POST');
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['type'], 'erc20');
          expect(body['owner_address'], owner);
          expect(body['address'], tokenAddress);
          expect(body['wallet_challenge_id'], 'ch_1');
          expect(body['wallet_signature'], '0xabcdef');
          expect(body['daily_budget_wei'], '');
          return http.Response(
            jsonEncode({
              'ID': 'reg_1',
              'TokenID': 'sample',
              'Status': 'pending',
              'Reason': '',
            }),
            202,
          );
        }),
        signer,
      );
      final response = await repo.registerToken(registration());
      expect(response.status, 'pending');
      expect(response.id, 'reg_1');
      expect(challenges, 1);
      expect(signer.count, 1);
    },
  );

  test('approved registration is not itself a public catalog entry', () {
    final approved = FaucetOwnerTokenRegistration.fromJson({
      'ID': 'reg-approved',
      'TokenID': 'sample',
      'Status': 'approved',
      'Reason': 'verified_owner_onchain',
    });
    expect(approved.status, 'approved');
    expect(approved.isInPublicCatalog(const [], tokenAddress), isFalse);

    const valid = FaucetToken(
      id: 'sample',
      name: 'Sample token',
      symbol: 'SAMPLE',
      type: 'erc20',
      address: tokenAddress,
      decimals: 18,
      amountWei: '1000',
    );
    const sameIdWrongContract = FaucetToken(
      id: 'sample',
      name: 'Other token',
      symbol: 'SAMPLE',
      type: 'erc20',
      address: '0x2222222222222222222222222222222222222222',
      decimals: 18,
      amountWei: '1000',
    );
    expect(
      approved.isInPublicCatalog(const [sameIdWrongContract], tokenAddress),
      isFalse,
    );
    expect(approved.isInPublicCatalog(const [valid], tokenAddress), isTrue);
    expect(
      approved.isInPublicCatalog(const [
        valid,
      ], '0x2222222222222222222222222222222222222222'),
      isFalse,
    );
    expect(
      approved.isInPublicCatalog(const [valid], 'not-an-address'),
      isFalse,
    );
  });

  test(
    'invalid token registration rejected before creating any challenge',
    () async {
      final signer = _Signer();
      final repo = _repository(
        MockClient((_) async => throw StateError('Should not access Faucet')),
        signer,
      );
      await expectLater(
        repo.registerToken(registration(tokenId: '../admin')),
        throwsA(isA<FaucetException>()),
      );
      expect(signer.count, 0);
    },
  );

  test(
    'owner listing signs new challenge, serializes GET proof and parses Go structs',
    () async {
      final signer = _Signer();
      final repo = _repository(
        MockClient((request) async {
          if (request.url.path == '/api/v1/wallet/challenge') {
            return _challenge(1);
          }
          expect(request.method, 'GET');
          expect(request.url.path, '/api/v1/wallet/campaigns');
          expect(request.url.queryParameters['owner_address'], owner);
          expect(request.url.queryParameters['wallet_challenge_id'], 'ch_1');
          expect(request.url.queryParameters['wallet_signature'], '0xabcdef');
          expect(request.url.queryParameters['limit'], '20');
          expect(request.url.queryParameters['offset'], '40');
          return http.Response(
            jsonEncode({
              'campaigns': [campaignResponse()],
            }),
            200,
          );
        }),
        signer,
      );
      final list = await repo.listCampaigns(owner, limit: 20, offset: 40);
      expect(list.single.id, 'my_campaign');
      expect(list.single.updatedAt, '2026-12-07T10:00:00.123456789Z');
      expect(list.single.budgetWei, '1000000000000000000');
    },
  );

  test(
    'numeric Go big.Int response is never cast to potentially lossy double',
    () {
      final json = campaignResponse();
      json['BudgetWei'] = 1.0e30;
      expect(FaucetOwnerCampaign.fromJson(json).budgetWei, isNull);
    },
  );

  test(
    'create, update CAS and disable use owner routes and independent proofs',
    () async {
      final signer = _Signer();
      var challenges = 0;
      final seen = <String>[];
      final repo = _repository(
        MockClient((request) async {
          if (request.url.path == '/api/v1/wallet/challenge') {
            challenges++;
            return _challenge(challenges);
          }
          seen.add('${request.method} ${request.url.path}');
          final json = jsonDecode(request.body) as Map<String, dynamic>;
          expect(json['owner_address'], owner);
          expect(json['wallet_challenge_id'], 'ch_$challenges');
          expect(json['wallet_signature'], '0xabcdef');
          if (request.url.path.endsWith('/disable')) {
            expect(json['request_key'], startsWith('wallet-'));
            return http.Response(
              jsonEncode({'id': 'my_campaign', 'status': 'disabled'}),
              200,
            );
          }
          if (request.method == 'PUT') {
            expect(
              json['expected_updated_at'],
              '2026-12-07T10:00:00.123456789Z',
            );
            expect(json['request_key'], 'wallet-testkey');
          }
          return http.Response(
            jsonEncode(campaignResponse()),
            request.method == 'POST' ? 201 : 200,
          );
        }),
        signer,
      );

      expect((await repo.createCampaign(campaign())).id, 'my_campaign');
      expect(
        (await repo.updateCampaign(
          campaign(
            expected: '2026-12-07T10:00:00.123456789Z',
            key: 'wallet-testkey',
          ),
        )).id,
        'my_campaign',
      );
      await repo.disableCampaign(owner, 'my_campaign');
      expect(challenges, 3);
      expect(signer.count, 3);
      expect(seen, [
        'POST /api/v1/wallet/campaigns',
        'PUT /api/v1/wallet/campaigns/my_campaign',
        'POST /api/v1/wallet/campaigns/my_campaign/disable',
      ]);
    },
  );

  test('owner proof cannot be sent for a different account', () {
    final wrong = FaucetWalletProof(
      walletAddress: tokenAddress,
      challengeId: 'ch_mismatch',
      signature: '0xabcdef',
    );
    expect(
      () => registration().toJson(wrong),
      throwsA(isA<FaucetInvalidSignatureError>()),
    );
    expect(
      () => campaign().toJson(wrong),
      throwsA(isA<FaucetInvalidSignatureError>()),
    );
  });

  test(
    'owner campaign validates timestamp and request key before signing',
    () async {
      final signer = _Signer();
      final repo = _repository(
        MockClient((_) async => throw StateError('Should not access Faucet')),
        signer,
      );
      final invalid = FaucetOwnerCampaignRequest(
        ownerAddress: owner,
        id: 'my_campaign',
        name: 'My campaign',
        tokenId: 'sample',
        scope: 'public',
        budgetWei: '100',
        enabled: false,
        startsAt: '2026-12-10',
        endsAt: '',
      );
      await expectLater(
        repo.createCampaign(invalid),
        throwsA(isA<FaucetException>()),
      );
      expect(signer.count, 0);
    },
  );

  test(
    'owner campaign GET network failures do not expose signed URL',
    () async {
      final signer = _Signer();
      final repo = _repository(
        MockClient((request) async {
          if (request.url.path == '/api/v1/wallet/challenge') {
            return _challenge(1);
          }
          throw http.ClientException(
            'Sensitive URL: ${request.url}',
            request.url,
          );
        }),
        signer,
      );
      try {
        await repo.listCampaigns(owner);
        fail('Expected a sanitized client failure');
      } on FaucetNetworkError catch (error) {
        expect(error.toString(), isNot(contains('wallet_signature')));
        expect(error.toString(), isNot(contains('0xabcdef')));
      }
    },
  );

  test(
    'owner mutation failure is not automatically replayed or downgraded to legacy',
    () async {
      final signer = _Signer();
      var registrations = 0;
      var challenges = 0;
      final repo = _repository(
        MockClient((request) async {
          if (request.url.path == '/api/v1/wallet/challenge') {
            challenges++;
            return _challenge(challenges);
          }
          registrations++;
          return http.Response(
            '{"code":"token_registration_unavailable","message":"unavailable"}',
            503,
          );
        }),
        signer,
      );
      await expectLater(
        repo.registerToken(registration()),
        throwsA(isA<FaucetServerError>()),
      );
      expect(registrations, 1);
      expect(challenges, 1);
    },
  );
}
