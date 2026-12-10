import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_claim_review.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';

const owner = '0x1111111111111111111111111111111111111111';
const native = FaucetToken(
  id: 'native',
  symbol: 'SCV',
  name: 'SCV',
  type: 'native',
  decimals: 18,
  amountWei: '1000000000000000000',
);
const erc20 = FaucetToken(
  id: 'sctest1',
  symbol: 'SCTEST1',
  name: 'Pilot',
  type: 'erc20',
  address: '0x2222222222222222222222222222222222222222',
  decimals: 18,
  amountWei: '1000000000000000000',
);
FaucetClaimReview review({
  String? selection = 'sctest1',
  List<FaucetToken>? catalog = const [native, erc20],
  String campaign = 'sctest1-pilot-1',
  String address = owner,
  int chain = 1987374788,
  String? defaultId,
}) => FaucetClaimReview.validate(
  selection: selection,
  catalog: catalog,
  address: address,
  chainId: chain,
  campaignId: campaign,
  nativeSymbol: 'SCV',
  nativeDecimals: 18,
  defaultTokenId: defaultId,
);

void main() {
  test('explicit ERC20 preserves token and campaign including proof', () {
    final request = review().request(idempotencyKey: 'wallet-claim-test');
    final json =
        request
            .withWalletProof(
              const FaucetWalletProof(
                walletAddress: owner,
                challengeId: 'challenge',
                signature: 'mock',
              ),
            )
            .toJson();
    expect(json['token_id'], 'sctest1');
    expect(json['campaign_id'], 'sctest1-pilot-1');
    expect(json.containsKey('idempotency_key'), isFalse);
    expect(
      request
          .withWalletProof(
            const FaucetWalletProof(
              walletAddress: owner,
              challengeId: 'challenge',
              signature: 'mock',
            ),
          )
          .idempotencyKey,
      'wallet-claim-test',
    );
  });
  test('missing, lost, ambiguous or stale catalog fails closed', () {
    for (final args in <FaucetClaimReview Function()>[
      () => review(selection: null),
      () => review(catalog: null),
      () => review(catalog: const [native]),
      () => review(catalog: const [native, erc20, erc20]),
      () => review(campaign: ''),
      () => review(campaign: 'bad/campaign'),
      () => review(chain: 0),
    ]) {
      expect(args, throwsA(isA<FaucetException>()));
    }
  });
  test('explicit native and verified legacy default are distinct', () {
    expect(
      review(selection: 'native', campaign: '').request().toJson()['token_id'],
      'native',
    );
    expect(
      review(
        selection: legacyNativeClaimSelection,
        defaultId: 'native',
        campaign: '',
      ).request().toJson().containsKey('token_id'),
      isFalse,
    );
    expect(
      () => review(selection: legacyNativeClaimSelection, defaultId: 'sctest1'),
      throwsA(isA<FaucetException>()),
    );
    expect(
      () => review(selection: legacyNativeClaimSelection),
      throwsA(isA<FaucetException>()),
    );
  });
  test('revalidation rejects changed account, chain, campaign or amount', () {
    final a = review();
    expect(a.sameIntent(review()), isTrue);
    expect(
      a.sameIntent(
        review(address: '0x3333333333333333333333333333333333333333'),
      ),
      isFalse,
    );
    expect(a.sameIntent(review(chain: 1)), isFalse);
    expect(a.sameIntent(review(campaign: 'another-campaign')), isFalse);
    const changed = FaucetToken(
      id: 'sctest1',
      symbol: 'SCTEST1',
      name: 'Pilot',
      type: 'erc20',
      address: '0x2222222222222222222222222222222222222222',
      decimals: 18,
      amountWei: '2',
    );
    expect(a.sameIntent(review(catalog: const [native, changed])), isFalse);
  });
  test(
    'public contract config and native status, claim key in header',
    () async {
      var posts = 0;
      final client = FaucetClient(
        baseUrl: 'https://faucet.example',
        client: MockClient((req) async {
          if (req.url.path == '/api/v1/config') {
            return http.Response('{"chain_id":1987374788}', 200);
          }
          if (req.url.path == '/api/v1/address/$owner/status') {
            return http.Response('{"default_token_id":"native"}', 200);
          }
          posts++;
          expect(req.url.path, '/api/v1/claim');
          expect(req.headers['idempotency-key'], 'wallet-claim-test');
          final data = jsonDecode(req.body);
          expect(data['token_id'], 'sctest1');
          expect(data['campaign_id'], 'sctest1-pilot-1');
          return http.Response(
            jsonEncode({
              'id': 'claim_test',
              'address': owner,
              'status': 'received',
              'token_id': 'sctest1',
              'campaign_id': 'sctest1-pilot-1',
              'amount_wei': '1000000000000000000',
            }),
            202,
          );
        }),
      );
      expect(await client.claimChainId(), 1987374788);
      expect(await client.defaultClaimTokenId(owner), 'native');
      await client.submitClaim(
        review().request(idempotencyKey: 'wallet-claim-test'),
      );
      expect(posts, 1);
    },
  );
  test(
    'guard blocks before challenge or after proof, without claim POST',
    () async {
      var posts = 0;
      var challenges = 0;
      var valid = false;
      final client = FaucetClient(
        baseUrl: 'https://faucet.example',
        client: MockClient((req) async {
          if (req.url.path == '/api/v1/wallet/challenge') {
            challenges++;
            return http.Response(
              jsonEncode({
                'id': 'challenge',
                'address': owner,
                'message': 'mock only',
                'expires_at':
                    DateTime.now()
                        .toUtc()
                        .add(const Duration(minutes: 2))
                        .toIso8601String(),
              }),
              201,
            );
          }
          posts++;
          throw StateError('unexpected POST');
        }),
      );
      final service = FaucetWalletProofService(
        client: client,
        signer: _Signer(() => valid = false),
      );
      final repo = FaucetRepository(
        client: client,
        proofService: service,
        enableWalletProof: true,
        retryChallengeOnce: true,
      );
      void guard() {
        if (!valid) throw const FaucetException('selection changed');
      }

      await expectLater(
        repo.claim(review().request(), assertCurrent: guard),
        throwsA(isA<FaucetException>()),
      );
      expect(challenges, 0);
      expect(posts, 0);
      valid = true;
      await expectLater(
        repo.claim(review().request(), assertCurrent: guard),
        throwsA(isA<FaucetException>()),
      );
      expect(challenges, 1);
      expect(posts, 0);
    },
  );
  test('reviewed claim never retries even for rejected challenge', () async {
    var challenges = 0;
    var posts = 0;
    final client = FaucetClient(
      baseUrl: 'https://faucet.example',
      client: MockClient((req) async {
        if (req.url.path.endsWith('/challenge')) {
          challenges++;
          return http.Response(
            jsonEncode({
              'id': 'challenge',
              'address': owner,
              'message': 'mock only',
              'expires_at':
                  DateTime.now()
                      .toUtc()
                      .add(const Duration(minutes: 2))
                      .toIso8601String(),
            }),
            201,
          );
        }
        posts++;
        return http.Response('{"code":"invalid_wallet_challenge"}', 401);
      }),
    );
    final repo = FaucetRepository(
      client: client,
      proofService: FaucetWalletProofService(
        client: client,
        signer: _Signer(() {}),
      ),
      enableWalletProof: true,
      retryChallengeOnce: true,
    );
    await expectLater(
      repo.claim(review().request(), assertCurrent: () {}),
      throwsA(isA<FaucetInvalidChallengeError>()),
    );
    expect(challenges, 1);
    expect(posts, 1);
  });
}

class _Signer implements FaucetWalletMessageSigner {
  final void Function() effect;
  _Signer(this.effect);
  @override
  Future<String> signExactMessage({
    required String walletAddress,
    required String message,
  }) async {
    effect();
    return '0xmock';
  }
}
