import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_diagnostic.dart';

const owner = '0x52908400098527886E0F7030069857D2E4169EE7';
const contractId = 'sctest1-pilot-1';
const otherAddress = '0x1111111111111111111111111111111111111111';

Map<String, dynamic> fundingSnapshot({
  String campaign = contractId,
  String status = 'unfunded',
  bool enabled = false,
}) => <String, dynamic>{
  'campaign_id': campaign,
  'token_id': 'sctest1',
  'enabled': enabled,
  'budget_wei': '2000000000000000000',
  'per_claim_wei': '1000000000000000000',
  'token_credited_wei': '0',
  'token_spent_wei': '0',
  'token_pending_wei': '0',
  'token_available_wei': '0',
  'gas_credited_wei': '0',
  'gas_spent_wei': '0',
  'gas_pending_wei': '0',
  'gas_available_wei': '0',
  'claims_confirmed': 0,
  'claims_pending': 0,
  'solvent': false,
  'distributor_token_balance_wei': '0',
  'distributor_native_balance_wei': '0',
  'current_gas_price_wei': '1000000000',
  'next_claim_gas_ceiling_wei': '300000000000000',
  'affordable_claims': '0',
  'status': status,
};

class FakeProofSigner implements FaucetWalletMessageSigner {
  int signs = 0;

  @override
  Future<String> signExactMessage({
    required String walletAddress,
    required String message,
  }) async {
    expect(walletAddress, owner);
    expect(message, 'sign EXACT challenge');
    signs++;
    return '0xabcdef';
  }
}

http.Response challenge(int n) => http.Response(
  jsonEncode(<String, dynamic>{
    'id': 'ch_$n',
    'address': owner,
    'message': 'sign EXACT challenge',
    'expires_at':
        DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 5))
            .toIso8601String(),
  }),
  201,
);

FaucetOwnerRepository repository(MockClient mock, FakeProofSigner signer) {
  final client = FaucetClient(client: mock, baseUrl: 'https://faucet.example');
  return FaucetOwnerRepository(
    client: client,
    proofService: FaucetWalletProofService(client: client, signer: signer),
  );
}

void main() {
  test(
    'unfunded campaign shows exact zero owner credits, never global credit',
    () {
      final raw = fundingSnapshot();
      raw['distributor_token_balance_wei'] = '9000000000000000000000';
      final snap = FaucetCampaignFunding.fromJson(raw);
      expect(snap.budgetWei, BigInt.parse('2000000000000000000'));
      expect(snap.tokenCreditedWei, BigInt.zero);
      expect(snap.tokenAvailableWei, BigInt.zero);
      expect(snap.distributorTokenBalanceWei, greaterThan(BigInt.zero));
      expect(snap.canDisplayFunded, false);
      expect(snap.creditProgressPermille, 0);
      expect(FaucetCampaignFunding.formatUnits(snap.budgetWei, 18), '2');
    },
  );

  test('exact 18 decimal unit rendering never rounds or uses doubles', () {
    expect(
      FaucetCampaignFunding.formatUnits(
        BigInt.parse('1000000000000000001'),
        18,
      ),
      '1.000000000000000001',
    );
    expect(
      FaucetCampaignFunding.formatUnits(
        BigInt.parse('123456789012345678901234567890'),
        18,
      ),
      '123456789012.34567890123456789',
    );
    expect(FaucetCampaignFunding.formatUnits(BigInt.parse('1'), 0), '1');
  });

  test(
    'all backend 6562 statuses are parsed without marking unfunded as ready',
    () {
      for (final status in FaucetCampaignFunding.supportedStatuses) {
        final result = FaucetCampaignFunding.fromJson(
          fundingSnapshot(status: status),
        );
        expect(result.status, status);
        expect(result.canDisplayFunded, isFalse);
      }
      expect(
        () => FaucetCampaignFunding.fromJson(
          fundingSnapshot(status: 'admin_approved'),
        ),
        throwsA(isA<FaucetInvalidResponseError>()),
      );
    },
  );

  test('funded claim capacity and progress are exact integers', () {
    final raw = fundingSnapshot(status: 'funded');
    raw['token_credited_wei'] = '2000000000000000000';
    raw['token_available_wei'] = '1900000000000000000';
    raw['token_pending_wei'] = '100000000000000000';
    raw['gas_credited_wei'] = '1500000000000000';
    raw['gas_available_wei'] = '1200000000000000';
    raw['gas_pending_wei'] = '300000000000000';
    raw['affordable_claims'] = '1';
    raw['solvent'] = true;
    final result = FaucetCampaignFunding.fromJson(raw);
    expect(result.creditProgressPermille, 1000);
    expect(result.affordableClaims, BigInt.one);
    expect(result.canDisplayFunded, true);
    expect(result.gasPendingWei, BigInt.parse('300000000000000'));
  });

  test(
    'missing required amount, JSON number, float and negatives fail closed',
    () {
      final negative = fundingSnapshot()..['budget_wei'] = '-1';
      final numeric = fundingSnapshot()..['budget_wei'] = 2000000000000000000;
      final float = fundingSnapshot()..['gas_credited_wei'] = 1.0e18;
      final missing = fundingSnapshot()..remove('token_credited_wei');
      for (final invalid in [negative, numeric, float, missing]) {
        expect(
          () => FaucetCampaignFunding.fromJson(invalid),
          throwsA(isA<FaucetInvalidResponseError>()),
        );
      }
      final inconsistent =
          fundingSnapshot()
            ..['token_credited_wei'] = '1'
            ..['token_available_wei'] = '2';
      expect(
        () => FaucetCampaignFunding.fromJson(inconsistent),
        throwsA(isA<FaucetInvalidResponseError>()),
      );
    },
  );

  test('optional live chain snapshot is not silently interpreted as zero', () {
    final raw = fundingSnapshot();
    raw.remove('distributor_token_balance_wei');
    raw.remove('distributor_native_balance_wei');
    raw.remove('next_claim_gas_ceiling_wei');
    raw['latest_deposit_at'] = null;
    final parsed = FaucetCampaignFunding.fromJson(raw);
    expect(parsed.distributorTokenBalanceWei, isNull);
    expect(parsed.distributorNativeBalanceWei, isNull);
    expect(parsed.nextClaimGasCeilingWei, isNull);
    expect(parsed.latestDepositAt, isNull);
  });

  test(
    'GET funding uses fresh proof, correct owner path, never admin API',
    () async {
      final signer = FakeProofSigner();
      var challenges = 0;
      final seen = <String>[];
      final repo = repository(
        MockClient((req) async {
          if (req.url.path == '/api/v1/wallet/challenge') {
            return challenge(++challenges);
          }
          seen.add('${req.method} ${req.url.path}');
          expect(req.method, 'GET');
          expect(req.url.path, '/api/v1/wallet/campaigns/$contractId/funding');
          expect(req.url.queryParameters, {
            'owner_address': owner,
            'wallet_challenge_id': 'ch_$challenges',
            'wallet_signature': '0xabcdef',
          });
          return http.Response(jsonEncode(fundingSnapshot()), 200);
        }),
        signer,
      );
      final a = await repo.campaignFunding(owner, contractId);
      final b = await repo.campaignFunding(owner, contractId);
      expect(a.campaignId, contractId);
      expect(b.tokenId, 'sctest1');
      expect(challenges, 2);
      expect(signer.signs, 2);
      expect(seen, [
        'GET /api/v1/wallet/campaigns/$contractId/funding',
        'GET /api/v1/wallet/campaigns/$contractId/funding',
      ]);
    },
  );

  test(
    'GET rejects different campaign in response and invalid owner preflight',
    () async {
      final signer = FakeProofSigner();
      final repo = repository(
        MockClient((req) async {
          if (req.url.path == '/api/v1/wallet/challenge') {
            return challenge(1);
          }
          return http.Response(
            jsonEncode(fundingSnapshot(campaign: 'another-campaign')),
            200,
          );
        }),
        signer,
      );
      await expectLater(
        repo.campaignFunding(owner, contractId),
        throwsA(isA<FaucetInvalidResponseError>()),
      );
      await expectLater(
        repo.campaignFunding(otherAddress, '../admin'),
        throwsA(isA<ArgumentError>()),
      );
      expect(signer.signs, 1);
    },
  );

  test(
    'owner proof GET failure cannot expose signed query or signature',
    () async {
      final signer = FakeProofSigner();
      final repo = repository(
        MockClient((req) async {
          if (req.url.path == '/api/v1/wallet/challenge') {
            return challenge(1);
          }
          throw http.ClientException('Sensitive URL ${req.url}', req.url);
        }),
        signer,
      );
      try {
        await repo.campaignFunding(owner, contractId);
        fail('Must sanitize signed URL');
      } on FaucetNetworkError catch (error) {
        expect(error.toString(), isNot(contains('wallet_signature')));
        expect(error.toString(), isNot(contains('0xabcdef')));
        expect(
          error.endpointPath,
          '/api/v1/wallet/campaigns/$contractId/funding',
        );
      }
    },
  );

  test(
    '404 and 503 preserve safe backend codes and correlation only',
    () async {
      final signer = FakeProofSigner();
      for (final response
          in <int, String>{
            404: 'campaign_not_found',
            503: 'campaign_funding_unavailable',
          }.entries) {
        final repo = repository(
          MockClient((req) async {
            if (req.url.path == '/api/v1/wallet/challenge') {
              return challenge(1);
            }
            return http.Response(
              jsonEncode({'code': response.value, 'request_id': 'a' * 32}),
              response.key,
            );
          }),
          signer,
        );
        try {
          await repo.campaignFunding(owner, contractId);
          fail('Expected error');
        } on FaucetException catch (error) {
          expect(error.code, response.value);
          expect(error.requestId, 'a' * 32);
          expect(error.endpointPath, endsWith('/funding'));
          expect(error.toString(), isNot(contains('0xabcdef')));
        }
      }
    },
  );

  test('funding diagnostics show operation but never signed URL', () {
    final diagnostic = FaucetCampaignDiagnostic.fromError(
      const FaucetServerError(
        'internal',
        code: 'campaign_funding_unavailable',
        statusCode: 503,
        requestId: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        endpointPath: '/api/v1/wallet/campaigns/sctest1-pilot-1/funding',
        httpMethod: 'GET',
      ),
    );
    expect(diagnostic.operation, 'GET /api/v1/wallet/campaigns/{id}/funding');
    expect(diagnostic.safeReport, contains('campaign_funding_unavailable'));
    expect(diagnostic.safeReport, isNot(contains('wallet_signature')));
  });

  test('deposit payload contains no client-supplied amount or receiver', () {
    const evidence = FaucetFundingDepositRequest(
      ownerAddress: owner,
      campaignId: contractId,
      asset: 'erc20',
      txHash:
          '0xaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
    );
    final json = evidence.toJson(
      proofAddress: owner,
      challengeId: 'unique',
      signature: '0xabcdef',
    );
    expect(json.keys.toSet(), {
      'owner_address',
      'wallet_challenge_id',
      'wallet_signature',
      'asset',
      'tx_hash',
    });
    expect(json.containsKey('amount_wei'), false);
    expect(json.containsKey('recipient'), false);
    expect(
      () => evidence.toJson(
        proofAddress: otherAddress,
        challengeId: 'unique',
        signature: '0xabcdef',
      ),
      throwsA(isA<FaucetInvalidSignatureError>()),
    );
  });

  test(
    'invalid deposit evidence rejected before requesting challenge',
    () async {
      final signer = FakeProofSigner();
      final repo = repository(
        MockClient((_) async => throw StateError('No network is authorized')),
        signer,
      );
      await expectLater(
        repo.registerConfirmedFundingDeposit(
          const FaucetFundingDepositRequest(
            ownerAddress: owner,
            campaignId: contractId,
            asset: 'erc20',
            txHash: 'invalid',
          ),
        ),
        throwsA(isA<FaucetException>()),
      );
      expect(signer.signs, 0);
    },
  );

  test(
    'POST only registers a confirmed hash; 201 returns updated snapshot',
    () async {
      final signer = FakeProofSigner();
      var challenges = 0;
      const txHash =
          '0xbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
      final repo = repository(
        MockClient((request) async {
          if (request.url.path == '/api/v1/wallet/challenge') {
            return challenge(++challenges);
          }
          expect(request.method, 'POST');
          expect(
            request.url.path,
            '/api/v1/wallet/campaigns/$contractId/funding/deposits',
          );
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['tx_hash'], txHash);
          expect(body['asset'], 'scv');
          expect(body['wallet_challenge_id'], 'ch_1');
          expect(body['wallet_signature'], '0xabcdef');
          expect(body.containsKey('amount_wei'), false);
          return http.Response(
            jsonEncode(
              fundingSnapshot(status: 'credited_chain_snapshot_pending'),
            ),
            201,
          );
        }),
        signer,
      );
      final result = await repo.registerConfirmedFundingDeposit(
        const FaucetFundingDepositRequest(
          ownerAddress: owner,
          campaignId: contractId,
          asset: 'scv',
          txHash: txHash,
        ),
      );
      expect(result.status, 'credited_chain_snapshot_pending');
      expect(challenges, 1);
      expect(signer.signs, 1);
    },
  );

  test('409 duplicate, 409 unconfirmed, 503 never auto-replay POST', () async {
    for (final code in [
      'funding_deposit_already_credited',
      'funding_deposit_unconfirmed',
      'campaign_funding_unavailable',
    ]) {
      var submissions = 0;
      final signer = FakeProofSigner();
      final repo = repository(
        MockClient((request) async {
          if (request.url.path == '/api/v1/wallet/challenge') {
            return challenge(1);
          }
          submissions++;
          return http.Response(
            jsonEncode({'code': code}),
            code == 'campaign_funding_unavailable' ? 503 : 409,
          );
        }),
        signer,
      );
      try {
        await repo.registerConfirmedFundingDeposit(
          const FaucetFundingDepositRequest(
            ownerAddress: owner,
            campaignId: contractId,
            asset: 'erc20',
            txHash:
                '0xaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          ),
        );
        fail('Must reject backend refusal');
      } on FaucetException catch (error) {
        expect(error.code, code);
      }
      expect(submissions, 1);
      expect(signer.signs, 1);
    }
  });
}
