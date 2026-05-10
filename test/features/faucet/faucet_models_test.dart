import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';

void main() {
  group('FaucetChallengeResponse', () {
    test('parses the real Faucet Phase 30 challenge shape', () {
      final challenge = FaucetChallengeResponse.fromJson({
        'id': 'wch_test',
        'address': '0x52908400098527886E0F7030069857D2E4169EE7',
        'nonce': 'abc123',
        'message':
            'SCAVIUM Faucet wallet challenge\nAddress: 0x52908400098527886E0F7030069857D2E4169EE7\nNonce: abc123',
        'expires_at': '2026-05-08T12:00:00Z',
        'created_at': '2026-05-08T11:55:00Z',
      });

      expect(challenge.challengeId, 'wch_test');
      expect(
        challenge.walletAddress,
        '0x52908400098527886E0F7030069857D2E4169EE7',
      );
      expect(challenge.message, contains('\nAddress:'));
      expect(challenge.expiresAt, DateTime.utc(2026, 5, 8, 12));
    });

    test('also accepts the generic wallet challenge aliases', () {
      final challenge = FaucetChallengeResponse.fromJson({
        'challenge_id': 'wch_alias',
        'wallet_address': '0x52908400098527886E0F7030069857D2E4169EE7',
        'message': 'exact message',
        'expires_at': '2026-05-08T12:00:00Z',
      });

      expect(challenge.challengeId, 'wch_alias');
      expect(
        challenge.walletAddress,
        '0x52908400098527886E0F7030069857D2E4169EE7',
      );
    });

    test('rejects missing required fields', () {
      expect(
        () => FaucetChallengeResponse.fromJson({'id': 'wch_missing'}),
        throwsA(isA<FaucetInvalidResponseError>()),
      );
    });
  });

  group('FaucetClaimRequest', () {
    test('serializes the real Faucet claim contract', () {
      final json =
          const FaucetClaimRequest(
            walletAddress: '0x52908400098527886E0F7030069857D2E4169EE7',
            tokenId: 'native',
            campaignId: 'phase10',
            invitationCode: 'INV',
            captchaToken: 'captcha',
            fingerprint: 'fp',
            walletChallengeId: 'wch_test',
            walletSignature: '0xsigned',
          ).toJson();

      expect(json['address'], '0x52908400098527886E0F7030069857D2E4169EE7');
      expect(json['wallet_challenge_id'], 'wch_test');
      expect(json['wallet_signature'], '0xsigned');
      expect(json['campaign_id'], 'phase10');
    });

    test('omits blank optional fields', () {
      final json =
          const FaucetClaimRequest(
            walletAddress: '0x52908400098527886E0F7030069857D2E4169EE7',
            tokenId: ' ',
          ).toJson();

      expect(json.containsKey('token_id'), isFalse);
      expect(json.containsKey('wallet_signature'), isFalse);
    });
  });

  group('FaucetClaimResponse', () {
    test('parses accepted claim responses', () {
      final claim = FaucetClaimResponse.fromJson({
        'id': 'clm_test',
        'address': '0x52908400098527886E0F7030069857D2E4169EE7',
        'status': 'received',
        'amount_wei': '1000000000000000000',
        'tx_hash': '0xtx',
        'token_symbol': 'SCV',
      });

      expect(claim.claimId, 'clm_test');
      expect(claim.status, 'received');
      expect(claim.txHash, '0xtx');
    });
  });

  group('FaucetTokenCatalogResponse', () {
    test('parses public Faucet token catalog', () {
      final catalog = FaucetTokenCatalogResponse.fromJson({
        'tokens': [
          {
            'id': 'native',
            'symbol': 'SCAV',
            'type': 'native',
            'decimals': 18,
            'amount_wei': '1000000000000000000',
          },
          {
            'id': 'scav-test',
            'symbol': 'TSCAV',
            'name': 'Test SCAV',
            'type': 'erc20',
            'address': '0x1111111111111111111111111111111111111111',
            'decimals': '18',
            'amount_wei': '5000000000000000000',
            'daily_budget_wei': '100000000000000000000',
          },
        ],
      });

      expect(catalog.tokens, hasLength(2));
      expect(catalog.tokens.first.id, 'native');
      expect(catalog.tokens.first.isNative, isTrue);
      expect(catalog.tokens.last.name, 'Test SCAV');
      expect(
        catalog.tokens.last.address,
        '0x1111111111111111111111111111111111111111',
      );
      expect(catalog.tokens.last.decimals, 18);
    });

    test('rejects malformed token catalog entries', () {
      expect(
        () => FaucetTokenCatalogResponse.fromJson({
          'tokens': [
            {'id': 'missing-symbol'},
          ],
        }),
        throwsA(isA<FaucetInvalidResponseError>()),
      );
    });
  });
}
