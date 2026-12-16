import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';

/// A strictly allowlisted, copyable diagnostic for the owner campaign UI.
/// No URLs, signatures, challenges, raw response, details or wallet identities.
class FaucetCampaignDiagnostic {
  final String operation;
  final String httpStatus;
  final String backendCode;
  final String requestId;
  final String failureKind;
  final String observedAtUtc;

  const FaucetCampaignDiagnostic({
    required this.operation,
    required this.httpStatus,
    required this.backendCode,
    required this.requestId,
    required this.failureKind,
    required this.observedAtUtc,
  });

  factory FaucetCampaignDiagnostic.fromError(Object error, {DateTime? nowUtc}) {
    final e = error is FaucetException ? error : null;
    final path = e?.endpointPath ?? '';
    final method =
        const ['GET', 'POST', 'PUT'].contains(e?.httpMethod)
            ? e!.httpMethod!
            : null;
    String operation;
    if (path.endsWith('/api/v1/wallet/challenge')) {
      operation = '${method ?? 'POST'} /api/v1/wallet/challenge';
    } else if (path == '/api/v1/config') {
      operation = 'GET /api/v1/config';
    } else if (path == '/api/v1/wallet/intent-challenge') {
      operation = 'POST /api/v1/wallet/intent-challenge';
    } else if (path == '/api/v1/wallet/tokens') {
      operation = 'GET /api/v1/wallet/tokens';
    } else if (RegExp(
      r'^/api/v1/wallet/tokens/[a-zA-Z0-9._-]+/enable-verified$',
    ).hasMatch(path)) {
      operation = 'POST /api/v1/wallet/tokens/{id}/enable-verified';
    } else if (RegExp(
      r'^/api/v1/wallet/tokens/[a-zA-Z0-9._-]+/disable$',
    ).hasMatch(path)) {
      operation = 'POST /api/v1/wallet/tokens/{id}/disable';
    } else if (RegExp(
      r'^/api/v1/wallet/campaigns/[a-zA-Z0-9._-]+/enable-verified$',
    ).hasMatch(path)) {
      operation = 'POST /api/v1/wallet/campaigns/{id}/enable-verified';
    } else if (path.startsWith('/api/v1/wallet/operations/')) {
      operation = 'GET /api/v1/wallet/operations/{key}';
    } else if (path.endsWith('/api/v1/wallet/campaigns')) {
      operation =
          method == null
              ? 'Owner campaigns endpoint'
              : '$method /api/v1/wallet/campaigns';
    } else if (RegExp(
      r'^/api/v1/wallet/campaigns/[a-zA-Z0-9._-]+/funding$',
    ).hasMatch(path)) {
      operation = 'GET /api/v1/wallet/campaigns/{id}/funding';
    } else if (RegExp(
      r'^/api/v1/wallet/campaigns/[a-zA-Z0-9._-]+/funding/deposits$',
    ).hasMatch(path)) {
      operation = 'POST /api/v1/wallet/campaigns/{id}/funding/deposits';
    } else if (RegExp(
      r'^/api/v1/wallet/campaigns/[a-zA-Z0-9._-]+/funding/deposits/0x[0-9a-fA-F]{64}$',
    ).hasMatch(path)) {
      operation = 'GET /api/v1/wallet/campaigns/{id}/funding/deposits/{hash}';
    } else if (path.contains('/api/v1/wallet/campaigns/')) {
      operation = 'Owner campaign mutation endpoint';
    } else {
      operation = 'Wallet client (HTTP operation unknown)';
    }
    final rawCode = e?.code;
    final validCode =
        rawCode != null && RegExp(r'^[a-z][a-z0-9_]{0,79}$').hasMatch(rawCode);
    final rawId = e?.requestId;
    final validId =
        rawId != null &&
        RegExp(r'^(?:[a-f0-9]{32}|[0-9]{13,20})$').hasMatch(rawId);
    final status = e?.statusCode;
    final kind =
        error is FaucetTimeoutError
            ? 'timeout'
            : error is FaucetNetworkError
            ? 'network_error'
            : status != null
            ? 'http_response'
            : 'client_error';
    return FaucetCampaignDiagnostic(
      operation: operation,
      httpStatus:
          status != null && status >= 100 && status <= 599
              ? '$status'
              : 'no_http_response',
      backendCode: validCode ? rawCode : 'not_provided',
      requestId: validId ? rawId : 'not_provided',
      failureKind: kind,
      observedAtUtc: (nowUtc ?? DateTime.now()).toUtc().toIso8601String(),
    );
  }

  String get safeReport => '''SCAVIUM Wallet / Faucet owner campaign diagnostic
UTC: $observedAtUtc
Operation: $operation
HTTP status: $httpStatus
Backend code: $backendCode
Request ID: $requestId
Failure kind: $failureKind
Note: no wallet proof, signatures, challenge IDs or query URL included.''';
}
