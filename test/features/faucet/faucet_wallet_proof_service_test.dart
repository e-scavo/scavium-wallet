import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';

void main() {
  const address = '0x52908400098527886E0F7030069857D2E4169EE7';

  test('signs the exact challenge message returned by Faucet', () async {
    final exactMessage =
        'SCAVIUM Faucet wallet challenge\nAddress: $address\nNonce: ABC 123\n';
    final signer = _RecordingSigner(signature: '0xsigned');
    final service = FaucetWalletProofService(
      client: FaucetClient(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode({
              'id': 'wch_exact',
              'address': address,
              'message': exactMessage,
              'expires_at':
                  DateTime.now()
                      .toUtc()
                      .add(const Duration(minutes: 5))
                      .toIso8601String(),
            }),
            201,
          );
        }),
        baseUrl: 'https://faucet.test',
      ),
      signer: signer,
    );

    final proof = await service.createProof(address);

    expect(proof.challengeId, 'wch_exact');
    expect(proof.signature, '0xsigned');
    expect(signer.messages, [exactMessage]);
  });

  test('rejects challenge address mismatch before signing', () async {
    final signer = _RecordingSigner(signature: '0xsigned');
    final service = FaucetWalletProofService(
      client: FaucetClient(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode({
              'id': 'wch_mismatch',
              'address': '0xde709f2102306220921060314715629080e2fb77',
              'message': 'do not sign me',
              'expires_at':
                  DateTime.now()
                      .toUtc()
                      .add(const Duration(minutes: 5))
                      .toIso8601String(),
            }),
            201,
          );
        }),
        baseUrl: 'https://faucet.test',
      ),
      signer: signer,
    );

    await expectLater(
      service.createProof(address),
      throwsA(isA<FaucetInvalidChallengeError>()),
    );
    expect(signer.messages, isEmpty);
  });

  test('rejects expired challenges before signing', () async {
    final signer = _RecordingSigner(signature: '0xsigned');
    final service = FaucetWalletProofService(
      client: FaucetClient(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode({
              'id': 'wch_expired',
              'address': address,
              'message': 'expired message',
              'expires_at':
                  DateTime.now()
                      .toUtc()
                      .subtract(const Duration(seconds: 1))
                      .toIso8601String(),
            }),
            201,
          );
        }),
        baseUrl: 'https://faucet.test',
      ),
      signer: signer,
    );

    await expectLater(
      service.createProof(address),
      throwsA(isA<FaucetExpiredChallengeError>()),
    );
    expect(signer.messages, isEmpty);
  });
}

class _RecordingSigner implements FaucetWalletMessageSigner {
  final String signature;
  final messages = <String>[];

  _RecordingSigner({required this.signature});

  @override
  Future<String> signExactMessage({
    required String walletAddress,
    required String message,
  }) async {
    messages.add(message);
    return signature;
  }
}
