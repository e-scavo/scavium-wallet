import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';

void main() {
  const address = '0x52908400098527886E0F7030069857D2E4169EE7';

  test(
    'loads public Faucet token catalog from the real Phase 30 path',
    () async {
      late Uri seenUri;
      final client = FaucetClient(
        client: MockClient((request) async {
          seenUri = request.url;
          expect(request.method, 'GET');
          return http.Response(
            jsonEncode({
              'tokens': [
                {
                  'id': 'native',
                  'symbol': 'SCAV',
                  'type': 'native',
                  'decimals': 18,
                  'amount_wei': '1000000000000000000',
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
        baseUrl: 'https://faucet.testnet.scavium.network',
      );

      final tokens = await client.listTokens();

      expect(
        seenUri.toString(),
        'https://faucet.testnet.scavium.network/api/v1/tokens',
      );
      expect(tokens.single.id, 'native');
      expect(tokens.single.symbol, 'SCAV');
    },
  );

  test('posts challenge request to the real Faucet Phase 30 path', () async {
    late Uri seenUri;
    late Map<String, dynamic> seenBody;
    final client = FaucetClient(
      client: MockClient((request) async {
        seenUri = request.url;
        seenBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'id': 'wch_test',
            'address': address,
            'message': 'exact message',
            'expires_at': '2026-05-08T12:00:00Z',
          }),
          201,
          headers: {'content-type': 'application/json'},
        );
      }),
      baseUrl: 'https://faucet.testnet.scavium.network/base/',
    );

    final challenge = await client.createChallenge(
      const FaucetChallengeRequest(walletAddress: address),
    );

    expect(
      seenUri.toString(),
      'https://faucet.testnet.scavium.network/base/api/v1/wallet/challenge',
    );
    expect(seenBody, {'address': address});
    expect(challenge.challengeId, 'wch_test');
  });

  test(
    'maps invalid challenge claim rejection as recoverable challenge error',
    () async {
      final client = FaucetClient(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode({
              'code': 'claim_rejected',
              'message': 'claim rejected',
              'details': {'reason': 'invalid_wallet_challenge'},
            }),
            403,
          );
        }),
        baseUrl: 'https://faucet.test',
      );

      await expectLater(
        client.submitClaim(const FaucetClaimRequest(walletAddress: address)),
        throwsA(isA<FaucetInvalidChallengeError>()),
      );
    },
  );

  test(
    'maps expired wallet challenge before generic challenge errors',
    () async {
      final client = FaucetClient(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode({
              'code': 'claim_rejected',
              'message': 'wallet challenge expired',
              'details': {'reason': 'invalid_wallet_challenge_expired'},
            }),
            403,
          );
        }),
        baseUrl: 'https://faucet.test',
      );

      await expectLater(
        client.submitClaim(const FaucetClaimRequest(walletAddress: address)),
        throwsA(isA<FaucetExpiredChallengeError>()),
      );
    },
  );

  test('maps invalid token claim rejection explicitly', () async {
    final client = FaucetClient(
      client: MockClient((_) async {
        return http.Response(
          jsonEncode({
            'code': 'claim_rejected',
            'message': 'claim rejected',
            'details': {'reason': 'invalid_token'},
          }),
          400,
        );
      }),
      baseUrl: 'https://faucet.test',
    );

    await expectLater(
      client.submitClaim(
        const FaucetClaimRequest(
          walletAddress: address,
          tokenId: 'deleted-token',
        ),
      ),
      throwsA(isA<FaucetInvalidTokenError>()),
    );
  });

  test('maps origin policy errors explicitly', () async {
    final client = FaucetClient(
      client: MockClient((_) async {
        return http.Response(
          jsonEncode({
            'code': 'origin_not_allowed',
            'message': 'origin not allowed',
            'details': {},
          }),
          403,
        );
      }),
      baseUrl: 'https://faucet.test',
    );

    await expectLater(
      client.createChallenge(
        const FaucetChallengeRequest(walletAddress: address),
      ),
      throwsA(isA<FaucetOriginNotAllowedError>()),
    );
  });

  test(
    'preserves HTTP error mapping when proxy returns non JSON body',
    () async {
      final client = FaucetClient(
        client: MockClient(
          (_) async => http.Response('<html>bad gateway</html>', 502),
        ),
        baseUrl: 'https://faucet.test',
      );

      await expectLater(
        client.submitClaim(const FaucetClaimRequest(walletAddress: address)),
        throwsA(isA<FaucetServerError>()),
      );
    },
  );

  test('rejects invalid JSON success payloads', () async {
    final client = FaucetClient(
      client: MockClient((_) async => http.Response('not-json', 201)),
      baseUrl: 'https://faucet.test',
    );

    await expectLater(
      client.createChallenge(
        const FaucetChallengeRequest(walletAddress: address),
      ),
      throwsA(isA<FaucetInvalidResponseError>()),
    );
  });

  test('maps request timeout', () async {
    final client = FaucetClient(
      client: MockClient((_) async => throw TimeoutException('slow')),
      baseUrl: 'https://faucet.test',
    );

    await expectLater(
      client.submitClaim(const FaucetClaimRequest(walletAddress: address)),
      throwsA(isA<FaucetTimeoutError>()),
    );
  });
}
