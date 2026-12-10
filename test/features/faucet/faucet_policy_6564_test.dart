import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_policy_6564.dart';
import 'faucet_campaign_funding_test.dart' as f;

const contract = '0x3333333333333333333333333333333333333333';
const recipient = '0x2222222222222222222222222222222222222222';
const scvRecipient = '0x4444444444444444444444444444444444444444';
const chain = 1987374788;

Map<String, dynamic> policyJson(DateTime now) => {
  'chain_id': '$chain',
  'campaign_id': f.contractId,
  'token_id': 'sctest1',
  'token_contract': contract,
  'erc20_recipient': recipient,
  'scv_recipient': scvRecipient,
  'min_canonical_confirmations': 2,
  'can_credit_erc20': true,
  'can_credit_scv': true,
  'direct_transfers_only': true,
  'revision': 'sha256:${'a' * 64}',
  'expires_at': now.toUtc().add(const Duration(minutes: 2)).toIso8601String(),
};

Map<String, dynamic> pairJson({bool eligible = false}) => {
  'chain_id': '$chain',
  'token_id': 'sctest1',
  'campaign_id': f.contractId,
  'token_type': 'erc20',
  'amount_wei': '1000000000000000000',
  'public_eligible_now': eligible,
  'reason': eligible ? 'eligible' : 'campaign_disabled',
  'explicit_campaign_required': true,
};

void main() {
  final now = DateTime.utc(2026, 12, 10, 12);
  test(
    '6564 policy binds separate recipients and exact expiry, legacy read has no policy',
    () {
      final raw = f.fundingSnapshot()..['deposit_policy'] = policyJson(now);
      final p = FaucetCampaignFunding.fromJson(raw).depositPolicy!;
      expect(p.recipientFor('erc20'), recipient);
      expect(p.recipientFor('scv'), scvRecipient);
      expect(p.freshAt(now), true);
      expect(p.freshAt(now.add(const Duration(minutes: 2))), false);
      expect(p.freshAt(now.subtract(const Duration(minutes: 2))), false);
      expect(
        FaucetCampaignFunding.fromJson(f.fundingSnapshot()).depositPolicy,
        isNull,
      );
      expect(
        () => p.requireScope(
          chain: chain + 1,
          campaign: f.contractId,
          token: 'sctest1',
          contract: contract,
          now: now,
        ),
        throwsA(isA<FaucetException>()),
      );
      expect(
        () => p.requireScope(
          chain: chain,
          campaign: f.contractId,
          token: 'sctest1',
          contract: recipient,
          now: now,
        ),
        throwsA(isA<FaucetException>()),
      );
    },
  );

  test(
    'malformed policy is rejected; disabled asset and rotation cannot match',
    () {
      for (final entry
          in <String, dynamic>{
            'chain_id': chain,
            'min_canonical_confirmations': 0,
            'erc20_recipient': '0x${'0' * 40}',
            'revision': 'sha256:xyz',
            'can_credit_erc20': 'true',
            'expires_at': '2026-02-31T12:00:00Z',
          }.entries) {
        final json = policyJson(now)..[entry.key] = entry.value;
        expect(
          () => FaucetDepositPolicy.fromJson(json),
          throwsA(isA<FaucetInvalidResponseError>()),
          reason: entry.key,
        );
      }
      final p = FaucetDepositPolicy.fromJson(policyJson(now));
      final rotated = FaucetDepositPolicy.fromJson(
        policyJson(now)..['erc20_recipient'] = scvRecipient,
      );
      expect(p.sameInstruction(rotated), false);
      final disabled = FaucetDepositPolicy.fromJson(
        policyJson(now)..['can_credit_scv'] = false,
      );
      expect(disabled.allows('scv'), false);
      expect(disabled.allows('erc20'), true);
      expect(
        () => FaucetCampaignFunding.fromJson(
          f.fundingSnapshot()
            ..['deposit_policy'] = (policyJson(now)..['token_id'] = 'other'),
        ),
        throwsA(isA<FaucetInvalidResponseError>()),
      );
    },
  );

  test(
    'deposit request sends both policy fields unchanged including nanos',
    () {
      final future = DateTime.now().toUtc().add(const Duration(seconds: 90));
      final expiry = '${future.toIso8601String().split('.').first}.123456789Z';
      final p = FaucetDepositPolicy.fromJson(
        policyJson(now)..['expires_at'] = expiry,
      );
      final req = FaucetFundingDepositRequest(
        ownerAddress: f.owner,
        campaignId: f.contractId,
        asset: 'erc20',
        txHash: '0x${'b' * 64}',
        policy: p,
      );
      final body = req.toJson(
        proofAddress: f.owner,
        challengeId: 'challenge',
        signature: 'sig',
      );
      expect(body['policy_expires_at'], expiry);
      expect(body['policy_revision'], p.revision);
      expect(body.containsKey('amount_wei'), false);
      final expired = FaucetFundingDepositRequest(
        ownerAddress: f.owner,
        campaignId: f.contractId,
        asset: 'erc20',
        txHash: '0x${'b' * 64}',
        policy: FaucetDepositPolicy.fromJson(
          policyJson(DateTime.now().subtract(const Duration(days: 1))),
        ),
      );
      expect(
        () => expired.toJson(
          proofAddress: f.owner,
          challengeId: 'challenge',
          signature: 'sig',
        ),
        throwsA(isA<FaucetException>()),
      );
    },
  );

  test('GET signed funding parses policy without extra challenge', () async {
    var challenges = 0;
    var gets = 0;
    final signer = f.FakeProofSigner();
    final repo = f.repository(
      MockClient((req) async {
        if (req.url.path == '/api/v1/wallet/challenge') {
          return f.challenge(++challenges);
        }
        expect(req.method, 'GET');
        expect(
          req.url.path,
          '/api/v1/wallet/campaigns/${f.contractId}/funding',
        );
        expect(req.url.queryParameters['owner_address'], f.owner);
        gets++;
        return http.Response(
          jsonEncode(
            f.fundingSnapshot()
              ..['deposit_policy'] = policyJson(DateTime.now()),
          ),
          200,
        );
      }),
      signer,
    );
    final snapshot = await repo.campaignFunding(f.owner, f.contractId);
    expect(snapshot.depositPolicy?.tokenContract, contract);
    expect(challenges, 1);
    expect(gets, 1);
    expect(signer.signs, 1);
  });

  test('public disabled pair checked without challenge or POST', () async {
    final client = FaucetClient(
      baseUrl: 'https://faucet.example',
      client: MockClient((req) async {
        expect(req.method, 'GET');
        expect(req.url.path, '/api/v1/campaigns/compatibility');
        expect(req.url.queryParameters, {
          'token_id': 'sctest1',
          'campaign_id': f.contractId,
        });
        return http.Response(jsonEncode(pairJson()), 200);
      }),
    );
    final pair = await client.campaignCompatibility('sctest1', f.contractId);
    pair.requireIdentity(
      chain: chain,
      token: 'sctest1',
      campaign: f.contractId,
      type: 'erc20',
      amount: '1000000000000000000',
    );
    expect(pair.publicEligibleNow, false);
    expect(pair.reason, 'campaign_disabled');
    expect(pair.requireEligible, throwsA(isA<FaucetException>()));
    expect(
      () => pair.requireIdentity(
        chain: chain,
        token: 'sctest1',
        campaign: f.contractId,
        type: 'erc20',
        amount: '1',
      ),
      throwsA(isA<FaucetInvalidResponseError>()),
    );
  });

  for (final status in [400, 404, 503]) {
    test('public compatibility HTTP $status fails closed', () async {
      var requests = 0;
      final client = FaucetClient(
        baseUrl: 'https://faucet.example',
        client: MockClient((req) async {
          requests++;
          expect(req.method, 'GET');
          return http.Response(
            jsonEncode({'code': 'campaign_pair_not_found'}),
            status,
          );
        }),
      );
      await expectLater(
        client.campaignCompatibility('sctest1', f.contractId),
        throwsA(
          isA<FaucetException>().having((e) => e.statusCode, 'status', status),
        ),
      );
      expect(requests, 1);
    });
  }

  for (final code in [
    'funding_policy_stale',
    'funding_deposit_unconfirmed',
    'funding_deposit_already_credited',
  ]) {
    test(
      'deposit 409 $code remains distinct with no automatic retry',
      () async {
        var posts = 0;
        var challenges = 0;
        final repo = f.repository(
          MockClient((req) async {
            if (req.url.path == '/api/v1/wallet/challenge') {
              return f.challenge(++challenges);
            }
            posts++;
            expect(req.method, 'POST');
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            expect(body['policy_revision'], startsWith('sha256:'));
            expect(body['policy_expires_at'], isA<String>());
            return http.Response(
              jsonEncode({'code': code, 'message': 'untrusted expired string'}),
              409,
            );
          }),
          f.FakeProofSigner(),
        );
        final policy = FaucetDepositPolicy.fromJson(policyJson(DateTime.now()));
        await expectLater(
          repo.registerConfirmedFundingDeposit(
            FaucetFundingDepositRequest(
              ownerAddress: f.owner,
              campaignId: f.contractId,
              asset: 'erc20',
              txHash: '0x${'a' * 64}',
              policy: policy,
            ),
          ),
          throwsA(
            isA<FaucetException>()
                .having((e) => e.code, 'code', code)
                .having((e) => e.statusCode, 'status', 409),
          ),
        );
        expect(posts, 1);
        expect(challenges, 1);
      },
    );
  }

  test('changed eligibility after proof prevents POST and no retry', () async {
    var challenges = 0;
    var posts = 0;
    final signer = f.FakeProofSigner();
    final ownerRepo = f.repository(
      MockClient((req) async {
        if (req.url.path == '/api/v1/wallet/challenge') {
          return f.challenge(++challenges);
        }
        if (req.url.path == '/api/v1/campaigns/compatibility') {
          return http.Response(jsonEncode(pairJson()), 200);
        }
        posts++;
        throw StateError('unexpected POST');
      }),
      signer,
    );
    final repo = FaucetRepository(
      client: ownerRepo.client,
      proofService: ownerRepo.proofService,
      enableWalletProof: true,
      retryChallengeOnce: true,
    );
    await expectLater(
      repo.claim(
        FaucetClaimRequest(
          walletAddress: f.owner,
          tokenId: 'sctest1',
          campaignId: f.contractId,
        ),
        assertCurrent: () {},
        beforePost: () async {
          final pair = await ownerRepo.client.campaignCompatibility(
            'sctest1',
            f.contractId,
          );
          pair.requireEligible();
        },
      ),
      throwsA(isA<FaucetException>()),
    );
    expect(challenges, 1);
    expect(posts, 0);
  });
}
