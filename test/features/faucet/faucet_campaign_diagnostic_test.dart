import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_diagnostic.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';

const _proof = FaucetWalletProof(
  walletAddress: '0x52908400098527886E0F7030069857D2E4169EE7',
  challengeId: 'private_challenge_123',
  signature: '0xSECRET_WALLET_SIGNATURE',
);

final _clock = DateTime.utc(2026, 12, 8, 18, 30);

void main() {
  test(
    'managed preflight and intent diagnostics redact resource and request keys',
    () {
      final paths = {
        '/api/v1/config': 'GET /api/v1/config',
        '/api/v1/wallet/tokens': 'GET /api/v1/wallet/tokens',
        '/api/v1/wallet/tokens/private-token/enable-verified':
            'POST /api/v1/wallet/tokens/{id}/enable-verified',
        '/api/v1/wallet/tokens/private-token/disable':
            'POST /api/v1/wallet/tokens/{id}/disable',
        '/api/v1/wallet/campaigns/private-campaign/enable-verified':
            'POST /api/v1/wallet/campaigns/{id}/enable-verified',
        '/api/v1/wallet/intent-challenge':
            'POST /api/v1/wallet/intent-challenge',
        '/api/v1/wallet/operations/private-key':
            'GET /api/v1/wallet/operations/{key}',
      };
      for (final entry in paths.entries) {
        final diagnostic = FaucetCampaignDiagnostic.fromError(
          FaucetServerError(
            'private-body',
            endpointPath: entry.key,
            statusCode: 503,
            code: 'owner_lifecycle_unavailable',
            requestId: '0123456789abcdef0123456789abcdef',
          ),
        );
        expect(diagnostic.operation, entry.value);
        expect(diagnostic.safeReport, isNot(contains('private-')));
        expect(diagnostic.safeReport, contains('HTTP status: 503'));
      }
    },
  );
  for (final code in [
    'wallet_proof_unavailable',
    'owner_campaigns_unavailable',
  ]) {
    test('HTTP 503 owner list exposes only safe $code diagnostic', () async {
      final client = FaucetClient(
        client: MockClient((req) async {
          expect(req.url.path, '/api/v1/wallet/campaigns');
          expect(req.url.queryParameters['wallet_signature'], _proof.signature);
          return http.Response(
            jsonEncode({
              'code': code,
              'message': 'untrusted message private_challenge_123',
              'request_id': 'd9a8b7c6e5f401234567890abcdef012',
              'details': {'wallet_signature': _proof.signature},
            }),
            503,
          );
        }),
        baseUrl: 'https://faucet.test',
      );
      try {
        await client.listOwnerCampaigns(_proof);
        fail('Expected HTTP 503');
      } on FaucetServerError catch (error) {
        expect(error.code, code);
        expect(error.statusCode, 503);
        expect(error.requestId, 'd9a8b7c6e5f401234567890abcdef012');
        expect(error.endpointPath, '/api/v1/wallet/campaigns');
        final report =
            FaucetCampaignDiagnostic.fromError(
              error,
              nowUtc: _clock,
            ).safeReport;
        expect(report, contains('HTTP status: 503'));
        expect(report, contains('Backend code: $code'));
        expect(
          report,
          contains('Request ID: d9a8b7c6e5f401234567890abcdef012'),
        );
        expect(report, contains('2026-12-08T18:30:00.000Z'));
        expect(report, isNot(contains(_proof.signature)));
        expect(report, isNot(contains(_proof.challengeId)));
        expect(report, isNot(contains(_proof.walletAddress)));
        expect(report, isNot(contains('?')));
        expect(report, isNot(contains('untrusted message')));
      }
    });
  }

  test(
    'challenge HTTP 503 is distinguished from owner campaign listing',
    () async {
      final client = FaucetClient(
        client: MockClient(
          (request) async => http.Response(
            jsonEncode({
              'code': 'wallet_proof_unavailable',
              'message': 'wallet proof unavailable',
              'request_id': '0123456789abcdef0123456789abcdef',
            }),
            503,
          ),
        ),
        baseUrl: 'https://faucet.test',
      );
      try {
        await client.createChallenge(
          FaucetChallengeRequest(walletAddress: _proof.walletAddress),
        );
        fail('Expected challenge HTTP 503');
      } on FaucetServerError catch (e) {
        final report = FaucetCampaignDiagnostic.fromError(e).safeReport;
        expect(report, contains('POST /api/v1/wallet/challenge'));
        expect(report, contains('wallet_proof_unavailable'));
      }
    },
  );

  test(
    'proxy HTML response reveals status, but never invents backend code',
    () async {
      final client = FaucetClient(
        client: MockClient(
          (request) async =>
              http.Response('<html>secret private_challenge_123</html>', 503),
        ),
        baseUrl: 'https://faucet.test',
      );
      try {
        await client.listOwnerCampaigns(_proof);
        fail('Expected HTTP 503');
      } on FaucetServerError catch (e) {
        final report = FaucetCampaignDiagnostic.fromError(e).safeReport;
        expect(report, contains('Backend code: not_provided'));
        expect(report, contains('Request ID: not_provided'));
        expect(report, isNot(contains('private_challenge_123')));
      }
    },
  );

  test('untrusted code, request ID, response and details are never copied', () {
    const error = FaucetServerError(
      'secret raw error',
      code: 'wallet_signature=0xSECRET\nsecret',
      requestId: 'bad\nprivate_challenge_123',
      endpointPath: '/api/v1/wallet/campaigns?wallet_signature=0xSECRET',
      statusCode: 503,
      details: {'wallet_signature': '0xSECRET'},
    );
    final report = FaucetCampaignDiagnostic.fromError(error).safeReport;
    expect(report, contains('Backend code: not_provided'));
    expect(report, contains('Request ID: not_provided'));
    expect(report, isNot(contains('0xSECRET')));
    expect(report, isNot(contains('private_challenge_123')));
    expect(report, isNot(contains('?')));
  });

  test('network failure does not expose the GET query or proof', () async {
    final client = FaucetClient(
      client: MockClient(
        (request) async =>
            throw http.ClientException(
              'private_challenge_123 wallet_signature=0xSECRET',
              request.url,
            ),
      ),
      baseUrl: 'https://faucet.test',
    );
    try {
      await client.listOwnerCampaigns(_proof);
      fail('Expected network error');
    } on FaucetNetworkError catch (error) {
      final report = FaucetCampaignDiagnostic.fromError(error).safeReport;
      expect(report, contains('network_error'));
      expect(report, contains('HTTP status: no_http_response'));
      expect(report, isNot(contains('0xSECRET')));
      expect(report, isNot(contains('private_challenge_123')));
    }
  });

  test('timeout is explicit and provides no fictional HTTP response', () async {
    final client = FaucetClient(
      client: MockClient((request) async => throw TimeoutException('late')),
      baseUrl: 'https://faucet.test',
    );
    try {
      await client.listOwnerCampaigns(_proof);
      fail('Expected timeout');
    } on FaucetTimeoutError catch (error) {
      final report = FaucetCampaignDiagnostic.fromError(error).safeReport;
      expect(report, contains('Failure kind: timeout'));
      expect(report, contains('HTTP status: no_http_response'));
      expect(report, contains('Backend code: not_provided'));
    }
  });
}
