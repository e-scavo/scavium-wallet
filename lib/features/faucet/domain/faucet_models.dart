import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';

class FaucetTokenCatalogResponse {
  final List<FaucetToken> tokens;

  const FaucetTokenCatalogResponse({required this.tokens});

  factory FaucetTokenCatalogResponse.fromJson(Map<String, dynamic> json) {
    final rawTokens = json['tokens'];
    if (rawTokens is! List) {
      throw const FaucetInvalidResponseError(
        'Invalid Faucet token catalog response',
      );
    }

    final tokens = <FaucetToken>[];
    final ids = <String>{};
    for (final item in rawTokens) {
      if (item is! Map) {
        throw const FaucetInvalidResponseError('Invalid Faucet token entry');
      }
      final token = FaucetToken.fromJson(Map<String, dynamic>.from(item));
      if (!ids.add(token.id)) {
        throw const FaucetInvalidResponseError('Duplicate Faucet token ID');
      }
      tokens.add(token);
    }

    return FaucetTokenCatalogResponse(tokens: List.unmodifiable(tokens));
  }
}

class FaucetToken {
  final String id;
  final String symbol;
  final String name;
  final String type;
  final String? address;
  final int decimals;
  final String amountWei;
  final String? dailyBudgetWei;

  const FaucetToken({
    required this.id,
    required this.symbol,
    required this.name,
    required this.type,
    this.address,
    required this.decimals,
    required this.amountWei,
    this.dailyBudgetWei,
  });

  factory FaucetToken.fromJson(Map<String, dynamic> json) {
    final id = _string(json['id'] ?? json['token_id']);
    final symbol = _string(json['symbol']);
    final type = _string(json['type']);
    final rawDecimals = json['decimals'];
    final decimals =
        rawDecimals is int
            ? rawDecimals
            : rawDecimals is String
            ? int.tryParse(rawDecimals)
            : null;
    final amountWei = _string(json['amount_wei'] ?? json['amount']);

    if (!RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._-]{0,95}$').hasMatch(id) ||
        symbol.isEmpty ||
        type.isEmpty ||
        decimals == null ||
        decimals < 0 ||
        decimals > 36) {
      throw const FaucetInvalidResponseError('Invalid Faucet token entry');
    }

    return FaucetToken(
      id: id,
      symbol: symbol,
      name: _string(json['name']).isEmpty ? symbol : _string(json['name']),
      type: type,
      address: _nullableString(json['address'] ?? json['token_address']),
      decimals: decimals,
      amountWei: amountWei,
      dailyBudgetWei: _nullableString(json['daily_budget_wei']),
    );
  }

  bool get isNative => type.toLowerCase() == 'native';

  String get displayName {
    final typeLabel = isNative ? 'native' : type.toUpperCase();
    return '$symbol ($typeLabel) · $id';
  }
}

class FaucetChallengeRequest {
  final String walletAddress;

  const FaucetChallengeRequest({required this.walletAddress});

  Map<String, dynamic> toJson() => <String, dynamic>{'address': walletAddress};
}

class FaucetChallengeResponse {
  final String challengeId;
  final String walletAddress;
  final String message;
  final DateTime expiresAt;
  final DateTime? createdAt;
  final String? nonce;

  const FaucetChallengeResponse({
    required this.challengeId,
    required this.walletAddress,
    required this.message,
    required this.expiresAt,
    this.createdAt,
    this.nonce,
  });

  factory FaucetChallengeResponse.fromJson(Map<String, dynamic> json) {
    final id = _string(json['id'] ?? json['challenge_id']);
    final address = _string(json['address'] ?? json['wallet_address']);
    final message = _string(json['message']);
    final expiresAtRaw = _string(json['expires_at']);

    if (id.isEmpty ||
        address.isEmpty ||
        message.isEmpty ||
        expiresAtRaw.isEmpty) {
      throw const FaucetInvalidResponseError(
        'Invalid Faucet challenge response',
      );
    }

    final expiresAt = DateTime.tryParse(expiresAtRaw);
    if (expiresAt == null) {
      throw const FaucetInvalidResponseError('Invalid Faucet challenge expiry');
    }

    final createdAtRaw = _string(json['created_at']);

    return FaucetChallengeResponse(
      challengeId: id,
      walletAddress: address,
      message: message,
      expiresAt: expiresAt.toUtc(),
      createdAt:
          createdAtRaw.isEmpty
              ? null
              : DateTime.tryParse(createdAtRaw)?.toUtc(),
      nonce: _nullableString(json['nonce']),
    );
  }
}

class FaucetWalletProof {
  final String walletAddress;
  final String challengeId;
  final String signature;

  const FaucetWalletProof({
    required this.walletAddress,
    required this.challengeId,
    required this.signature,
  });
}

class FaucetClaimRequest {
  final String walletAddress;
  final String? tokenId;
  final String? idempotencyKey;
  final String? campaignId;
  final String? invitationCode;
  final String? captchaToken;
  final String? fingerprint;
  final String? walletChallengeId;
  final String? walletSignature;
  final String? admissionMode;

  const FaucetClaimRequest({
    required this.walletAddress,
    this.tokenId,
    this.idempotencyKey,
    this.campaignId,
    this.invitationCode,
    this.captchaToken,
    this.fingerprint,
    this.walletChallengeId,
    this.walletSignature,
    this.admissionMode,
  });

  FaucetClaimRequest withWalletProof(FaucetWalletProof proof) {
    return FaucetClaimRequest(
      walletAddress: walletAddress,
      tokenId: tokenId,
      idempotencyKey: idempotencyKey,
      campaignId: campaignId,
      invitationCode: invitationCode,
      captchaToken: captchaToken,
      fingerprint: fingerprint,
      walletChallengeId: proof.challengeId,
      walletSignature: proof.signature,
      admissionMode: admissionMode,
    );
  }

  Map<String, dynamic> toJson() {
    return _withoutNulls(<String, dynamic>{
      'address': walletAddress,
      'token_id': _blankToNull(tokenId),
      'campaign_id': _blankToNull(campaignId),
      'invitation_code': _blankToNull(invitationCode),
      'captcha_token':
          admissionMode == 'wallet_proof' ? null : _blankToNull(captchaToken),
      'admission_mode': admissionMode,
      'fingerprint': _blankToNull(fingerprint),
      'wallet_challenge_id': _blankToNull(walletChallengeId),
      'wallet_signature': _blankToNull(walletSignature),
    });
  }
}

class FaucetClaimResponse {
  final String claimId;
  final String walletAddress;
  final String status;
  final String amountWei;
  final String? txHash;
  final String? tokenId;
  final String? tokenSymbol;
  final String? tokenType;
  final String? tokenAddress;
  final int? tokenDecimals;
  final String? reason;
  final String? campaignId;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int? httpStatus;
  final String? requestId;
  final DateTime? observedAtUtc;

  const FaucetClaimResponse({
    required this.claimId,
    required this.walletAddress,
    required this.status,
    required this.amountWei,
    this.txHash,
    this.tokenId,
    this.tokenSymbol,
    this.tokenType,
    this.tokenAddress,
    this.tokenDecimals,
    this.reason,
    this.campaignId,
    this.createdAt,
    this.updatedAt,
    this.httpStatus,
    this.requestId,
    this.observedAtUtc,
  });

  factory FaucetClaimResponse.fromJson(
    Map<String, dynamic> json, {
    int? httpStatus,
    String? requestId,
    DateTime? observedAtUtc,
  }) {
    final id = _string(json['id'] ?? json['claim_id']);
    final address = _string(json['address'] ?? json['wallet_address']);
    final status = _string(json['status']);
    final amountWei = _string(json['amount_wei'] ?? json['amount']);

    if (id.isEmpty || address.isEmpty || status.isEmpty) {
      throw const FaucetInvalidResponseError('Invalid Faucet claim response');
    }

    return FaucetClaimResponse(
      claimId: id,
      walletAddress: address,
      status: status,
      amountWei: amountWei,
      txHash: _nullableString(json['tx_hash']),
      tokenId: _nullableString(json['token_id']),
      tokenSymbol: _nullableString(json['token_symbol']),
      tokenType: _nullableString(json['token_type']),
      tokenAddress: _nullableString(json['token_address']),
      tokenDecimals:
          json['token_decimals'] is int ? json['token_decimals'] as int : null,
      reason: _nullableString(json['reason']),
      campaignId: _nullableString(json['campaign_id']),
      createdAt: _parseOptionalDate(json['created_at']),
      updatedAt: _parseOptionalDate(json['updated_at']),
      httpStatus: httpStatus,
      requestId: requestId,
      observedAtUtc: observedAtUtc,
    );
  }
}

String _string(Object? value) => value is String ? value : '';

String? _nullableString(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

String? _blankToNull(String? value) {
  final trimmed = value?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

DateTime? _parseOptionalDate(Object? value) {
  if (value is! String || value.trim().isEmpty) return null;
  return DateTime.tryParse(value)?.toUtc();
}

Map<String, dynamic> _withoutNulls(Map<String, dynamic> input) {
  return <String, dynamic>{
    for (final entry in input.entries)
      if (entry.value != null) entry.key: entry.value,
  };
}
