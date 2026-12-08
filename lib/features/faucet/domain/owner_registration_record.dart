import 'dart:math';

import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';

/// Local evidence of a submission attempt, NOT Faucet's live status.
/// No wallet signature, challenge, private key or authentication token is saved.
class OwnerRegistrationRecord {
  final String attemptId;
  final int chainId;
  final String ownerAddress;
  final String contractAddress;
  final String tokenId;
  final String symbol;
  final DateTime createdAtUtc;
  final String? requestId;
  final String? serverStatus;
  final String reason;

  const OwnerRegistrationRecord({
    required this.attemptId,
    required this.chainId,
    required this.ownerAddress,
    required this.contractAddress,
    required this.tokenId,
    required this.symbol,
    required this.createdAtUtc,
    this.requestId,
    this.serverStatus,
    this.reason = '',
  });

  bool get hasResponse => requestId != null && serverStatus != null;

  bool get needsReview =>
      !hasResponse ||
      (serverStatus != 'rejected' && serverStatus != 'rejected_by_policy');

  factory OwnerRegistrationRecord.start(
    FaucetOwnerTokenRegistrationRequest request, {
    required int chainId,
    DateTime? nowUtc,
  }) {
    request.validate();
    if (chainId <= 0) throw const FormatException('Invalid chain ID');
    final random = Random.secure();
    final id =
        List<int>.generate(
          16,
          (_) => random.nextInt(256),
        ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    return OwnerRegistrationRecord(
      attemptId: id,
      chainId: chainId,
      ownerAddress: request.ownerAddress.toLowerCase(),
      contractAddress: request.contractAddress.toLowerCase(),
      tokenId: request.tokenId.trim(),
      symbol: request.symbol.trim(),
      createdAtUtc: (nowUtc ?? DateTime.now()).toUtc(),
    );
  }

  OwnerRegistrationRecord withResponse(FaucetOwnerTokenRegistration response) {
    if (response.tokenId != tokenId ||
        response.id.trim().isEmpty ||
        response.status.trim().isEmpty ||
        hasResponse) {
      throw const FormatException('Mismatched or duplicate Faucet receipt');
    }
    return OwnerRegistrationRecord(
      attemptId: attemptId,
      chainId: chainId,
      ownerAddress: ownerAddress,
      contractAddress: contractAddress,
      tokenId: tokenId,
      symbol: symbol,
      createdAtUtc: createdAtUtc,
      requestId: response.id,
      serverStatus: response.status.trim().toLowerCase(),
      reason: response.reason,
    );
  }

  Map<String, Object?> toJson() => {
    'attempt_id': attemptId,
    'chain_id': chainId,
    'owner_address': ownerAddress,
    'contract_address': contractAddress,
    'token_id': tokenId,
    'symbol': symbol,
    'created_at_utc': createdAtUtc.toIso8601String(),
    'request_id': requestId,
    'server_status': serverStatus,
    'reason': reason,
  };

  factory OwnerRegistrationRecord.fromJson(Map<String, dynamic> json) {
    String requiredString(String key) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) {
        throw const FormatException('Invalid owner registration journal entry');
      }
      return value;
    }

    final attemptId = requiredString('attempt_id');
    final chainId = json['chain_id'];
    final owner = requiredString('owner_address');
    final contract = requiredString('contract_address');
    final token = requiredString('token_id');
    final symbol = requiredString('symbol');
    final time = requiredString('created_at_utc');
    final parsed = DateTime.tryParse(time);
    final requestId = json['request_id'];
    final status = json['server_status'];
    final reason = json['reason'];
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(attemptId) ||
        chainId is! int ||
        chainId <= 0 ||
        !validOwnerAddress(owner) ||
        !validOwnerAddress(contract) ||
        !validOwnerResourceId(token) ||
        symbol.length > 32 ||
        parsed == null ||
        !parsed.isUtc ||
        requestId != null && (requestId is! String || requestId.isEmpty) ||
        status != null &&
            (status is! String || status.isEmpty || status.length > 64) ||
        (requestId == null) != (status == null) ||
        reason is! String ||
        reason.length > 1024) {
      throw const FormatException('Invalid owner registration journal entry');
    }
    return OwnerRegistrationRecord(
      attemptId: attemptId,
      chainId: chainId,
      ownerAddress: owner.toLowerCase(),
      contractAddress: contract.toLowerCase(),
      tokenId: token,
      symbol: symbol,
      createdAtUtc: parsed,
      requestId: requestId as String?,
      serverStatus: status as String?,
      reason: reason,
    );
  }
}
