import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';

class FaucetClient {
  final http.Client client;
  final String baseUrl;
  final Duration timeout;

  const FaucetClient({
    required this.client,
    required this.baseUrl,
    this.timeout = const Duration(seconds: 15),
  });

  Future<List<FaucetToken>> listTokens() async {
    final json = await _getJson(
      '/api/v1/tokens',
      expectedStatuses: const {200},
    );
    return FaucetTokenCatalogResponse.fromJson(json).tokens;
  }

  Future<FaucetChallengeResponse> createChallenge(
    FaucetChallengeRequest request,
  ) async {
    final json = await _postJson(
      '/api/v1/wallet/challenge',
      request.toJson(),
      expectedStatuses: const {200, 201},
    );
    return FaucetChallengeResponse.fromJson(json);
  }

  Future<FaucetClaimResponse> submitClaim(FaucetClaimRequest request) async {
    final json = await _postJson(
      '/api/v1/claim',
      request.toJson(),
      expectedStatuses: const {200, 201, 202},
    );
    return FaucetClaimResponse.fromJson(json);
  }

  Future<Map<String, dynamic>> _getJson(
    String path, {
    required Set<int> expectedStatuses,
  }) async {
    final uri = _uri(path);

    late final http.Response response;
    try {
      response = await client
          .get(
            uri,
            headers: const <String, String>{'Accept': 'application/json'},
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const FaucetTimeoutError('Faucet request timed out');
    } on http.ClientException catch (error) {
      throw FaucetNetworkError('Faucet network error: ${error.message}');
    } catch (_) {
      throw const FaucetNetworkError('Faucet network error');
    }

    if (!expectedStatuses.contains(response.statusCode)) {
      final decoded = _tryDecodeObject(response.body);
      throw _mapHttpError(response.statusCode, decoded);
    }

    return _decodeObject(response.body);
  }

  Future<Map<String, dynamic>> _postJson(
    String path,
    Map<String, dynamic> body, {
    required Set<int> expectedStatuses,
  }) async {
    final uri = _uri(path);

    late final http.Response response;
    try {
      response = await client
          .post(
            uri,
            headers: const <String, String>{
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const FaucetTimeoutError('Faucet request timed out');
    } on http.ClientException catch (error) {
      throw FaucetNetworkError('Faucet network error: ${error.message}');
    } catch (_) {
      throw const FaucetNetworkError('Faucet network error');
    }

    if (!expectedStatuses.contains(response.statusCode)) {
      final decoded = _tryDecodeObject(response.body);
      throw _mapHttpError(response.statusCode, decoded);
    }

    return _decodeObject(response.body);
  }

  Uri _uri(String path) {
    final trimmed = baseUrl.trim();
    if (trimmed.isEmpty) {
      throw const FaucetInvalidResponseError(
        'Faucet base URL is not configured',
      );
    }

    final base = Uri.parse(trimmed);
    final basePath = base.path.replaceAll(RegExp(r'/+$'), '');
    final requestPath = path.startsWith('/') ? path : '/$path';
    return base.replace(path: '$basePath$requestPath');
  }

  Map<String, dynamic> _decodeObject(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      throw const FaucetInvalidResponseError(
        'Faucet returned a non-object JSON response',
      );
    } on FaucetInvalidResponseError {
      rethrow;
    } catch (_) {
      throw const FaucetInvalidResponseError('Faucet returned invalid JSON');
    }
  }

  Map<String, dynamic> _tryDecodeObject(String body) {
    if (body.trim().isEmpty) return const <String, dynamic>{};
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {
      // Error bodies may be HTML/plain-text when a proxy fails. Preserve the
      // HTTP status mapping instead of leaking raw backend/proxy payloads.
    }
    return const <String, dynamic>{};
  }

  FaucetException _mapHttpError(int statusCode, Map<String, dynamic> body) {
    final code = body['code'] is String ? body['code'] as String : null;
    final message =
        body['message'] is String ? body['message'] as String : null;
    final details =
        body['details'] is Map
            ? Map<String, dynamic>.from(body['details'] as Map)
            : <String, dynamic>{};
    final reason =
        details['reason'] is String ? details['reason'] as String : '';
    final normalized = '${code ?? ''} ${message ?? ''} $reason'.toLowerCase();

    if (code == 'origin_not_allowed' ||
        statusCode == 403 && normalized.contains('origin')) {
      return FaucetOriginNotAllowedError(
        'Faucet origin not allowed',
        code: code,
        statusCode: statusCode,
        details: details,
      );
    }
    if (normalized.contains('invalid_wallet_challenge') ||
        normalized.contains('wallet challenge')) {
      return FaucetInvalidChallengeError(
        'Faucet wallet challenge is invalid, expired, or already used',
        code: code,
        statusCode: statusCode,
        details: details,
      );
    }
    if (normalized.contains('expired')) {
      return FaucetExpiredChallengeError(
        'Faucet wallet challenge expired',
        code: code,
        statusCode: statusCode,
        details: details,
      );
    }
    if (normalized.contains('invalid_wallet_signature') ||
        normalized.contains('wallet_signature_mismatch') ||
        normalized.contains('wallet_signature') ||
        normalized.contains('signature')) {
      return FaucetInvalidSignatureError(
        'Faucet wallet signature was rejected',
        code: code,
        statusCode: statusCode,
        details: details,
      );
    }
    if (code == 'invalid_token' || normalized.contains('invalid_token')) {
      return FaucetInvalidTokenError(
        'Selected Faucet token is invalid or unavailable',
        code: code,
        statusCode: statusCode,
        details: details,
      );
    }
    if (code == 'daily_budget_exceeded' || normalized.contains('budget')) {
      return FaucetBudgetExceededError(
        'Faucet daily budget exceeded',
        code: code,
        statusCode: statusCode,
        details: details,
      );
    }
    if (code == 'captcha_failed' || normalized.contains('captcha')) {
      return FaucetCaptchaRequiredError(
        'Faucet captcha failed or is required',
        code: code,
        statusCode: statusCode,
        details: details,
      );
    }
    if (code == 'rate_limited' || statusCode == 429) {
      if (normalized.contains('cooldown')) {
        return FaucetCooldownError(
          'Faucet cooldown is active',
          code: code,
          statusCode: statusCode,
          details: details,
        );
      }
      return FaucetRateLimitedError(
        'Faucet rate limit is active',
        code: code,
        statusCode: statusCode,
        details: details,
      );
    }
    if (statusCode >= 500 || code == 'faucet_unavailable') {
      return FaucetServerError(
        'Faucet server error',
        code: code,
        statusCode: statusCode,
        details: details,
      );
    }

    return FaucetException(
      message ?? 'Faucet request failed',
      code: code,
      statusCode: statusCode,
      details: details,
    );
  }
}
