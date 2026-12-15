import 'package:scavium_wallet/features/faucet/domain/faucet_intent_6572.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';

// Wallet-owner operations are separate from Faucet admin operations. The
// backend is authoritative for owner rights and publication/activation.
final RegExp _ownerHexAddress = RegExp(r'^0x[0-9a-fA-F]{40}$');
final RegExp _ownerResourceId = RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._-]{0,95}$');
final RegExp _ownerUnsignedInteger = RegExp(r'^(0|[1-9][0-9]*)$');
final RegExp _ownerUtcTime = RegExp(
  r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:\d{2})$',
);

bool validOwnerAddress(String value) =>
    _ownerHexAddress.hasMatch(value.trim()) &&
    !RegExp(r'^0x0{40}$').hasMatch(value.trim());

bool validOwnerResourceId(String value) =>
    _ownerResourceId.hasMatch(value.trim());

bool validOwnerWei(String value, {bool allowZero = true}) {
  final v = value.trim();
  if (v.length > 78 || !_ownerUnsignedInteger.hasMatch(v)) return false;
  return allowZero || BigInt.parse(v) > BigInt.zero;
}

String _requiredText(Map<String, dynamic> json, String upper, String lower) {
  final value = json[upper] ?? json[lower];
  if (value is String && value.isNotEmpty) return value;
  throw const FaucetInvalidResponseError('Invalid Faucet owner response');
}

String _optionalText(Map<String, dynamic> json, String upper, String lower) {
  final value = json[upper] ?? json[lower];
  return value is String ? value : '';
}

// Faucet currently emits Go big.Int as a JSON number, not a quoted string.
// A native Dart VM decodes in-range JSON integer literals exactly; Flutter Web
// may decode them via an imprecise JavaScript Number. Never round a budget.
// Accept only exact decimal strings or safe integral JSON values. If an unsafe
// Web number or floating-point value arrives, require manual re-entry instead.
String? _exactWei(Map<String, dynamic> json, String upper, String lower) {
  final value = json[upper] ?? json[lower];
  if (value is String) return validOwnerWei(value) ? value : null;
  if (value is int) {
    const maxJsSafeInteger = 9007199254740991;
    if (kIsWeb && value > maxJsSafeInteger) return null;
    final decimal = value.toString();
    return validOwnerWei(decimal) ? decimal : null;
  }
  return null; // Never convert double, scientific notation or null to wei.
}

class FaucetOwnerTokenRegistrationRequest {
  final String ownerAddress;
  final String tokenId;
  final String symbol;
  final String name;
  final String contractAddress;
  final int decimals;
  final String claimAmountWei;
  final String dailyBudgetWei;

  const FaucetOwnerTokenRegistrationRequest({
    required this.ownerAddress,
    required this.tokenId,
    required this.symbol,
    required this.name,
    required this.contractAddress,
    required this.decimals,
    required this.claimAmountWei,
    required this.dailyBudgetWei,
  });

  void validate() {
    if (!validOwnerAddress(ownerAddress) ||
        !validOwnerAddress(contractAddress) ||
        !validOwnerResourceId(tokenId) ||
        symbol.trim().isEmpty ||
        symbol.trim().length > 32 ||
        name.trim().isEmpty ||
        name.trim().length > 128 ||
        decimals < 0 ||
        decimals > 36 ||
        !validOwnerWei(claimAmountWei, allowZero: false) ||
        (dailyBudgetWei.trim().isNotEmpty && !validOwnerWei(dailyBudgetWei))) {
      throw const FaucetException('Invalid owner token registration fields');
    }
  }

  Map<String, dynamic> toJson(FaucetWalletProof proof) {
    validate();
    if (proof.walletAddress.toLowerCase() != ownerAddress.toLowerCase()) {
      throw const FaucetInvalidSignatureError('Owner wallet mismatch');
    }
    return {
      'owner_address': ownerAddress,
      'token_id': tokenId.trim(),
      'symbol': symbol.trim(),
      'name': name.trim(),
      'type': 'erc20', // Native assets are operator-only in Faucet impl26.
      'address': contractAddress.trim(),
      'decimals': decimals,
      'amount_wei': claimAmountWei.trim(),
      'daily_budget_wei': dailyBudgetWei.trim(),
      'wallet_challenge_id': proof.challengeId,
      'wallet_signature': proof.signature,
    };
  }
}

class FaucetOwnerTokenRegistration {
  final String id;
  final String tokenId;
  final String status;
  final String reason;

  const FaucetOwnerTokenRegistration({
    required this.id,
    required this.tokenId,
    required this.status,
    required this.reason,
  });

  factory FaucetOwnerTokenRegistration.fromJson(Map<String, dynamic> json) {
    return FaucetOwnerTokenRegistration(
      id: _requiredText(json, 'ID', 'id'),
      tokenId: _requiredText(json, 'TokenID', 'token_id'),
      status: _requiredText(json, 'Status', 'status'),
      reason: _optionalText(json, 'Reason', 'reason'),
    );
  }

  /// Approval/review is separate from an enabled public catalog entry.
  /// An exact address match prevents a same-ID token on a different contract
  /// from being reported as the submitted asset. No curation is inferred.
  bool isInPublicCatalog(
    Iterable<FaucetToken> catalog,
    String submittedContractAddress,
  ) {
    if (!validOwnerAddress(submittedContractAddress)) return false;
    final address = submittedContractAddress.trim().toLowerCase();
    return catalog.any(
      (token) =>
          token.id == tokenId &&
          token.type.toLowerCase() == 'erc20' &&
          token.address?.trim().toLowerCase() == address,
    );
  }
}

class FaucetOwnerCampaign {
  final String id;
  final String name;
  final String tokenId;
  final String scope;
  final bool enabled;
  final String ownerAddress;
  final String? budgetWei;
  final String startsAt;
  final String endsAt;
  final String updatedAt;
  final OwnerLifecycle6572? ownerLifecycle;

  const FaucetOwnerCampaign({
    required this.id,
    required this.name,
    required this.tokenId,
    required this.scope,
    required this.enabled,
    required this.ownerAddress,
    required this.budgetWei,
    required this.startsAt,
    required this.endsAt,
    required this.updatedAt,
    this.ownerLifecycle,
  });

  factory FaucetOwnerCampaign.fromJson(Map<String, dynamic> json) {
    final enabledRaw = json['Enabled'] ?? json['enabled'];
    if (enabledRaw is! bool) {
      throw const FaucetInvalidResponseError('Invalid owner campaign status');
    }
    final lifecycle = OwnerLifecycle6572.parse(json['owner_lifecycle']);
    if (lifecycle?.managed == true &&
        (!lifecycle!.campaign ||
            lifecycle.raw['campaign_id'] != (json['ID'] ?? json['id']) ||
            lifecycle.tokenId != (json['TokenID'] ?? json['token_id']) ||
            lifecycle.owner !=
                _optionalText(
                  json,
                  'OwnerAddress',
                  'owner_address',
                ).toLowerCase() ||
            lifecycle.raw['campaign_authorized'] != enabledRaw)) {
      invalid6572();
    }
    return FaucetOwnerCampaign(
      ownerLifecycle: lifecycle,
      id: _requiredText(json, 'ID', 'id'),
      name: _requiredText(json, 'Name', 'name'),
      tokenId: _requiredText(json, 'TokenID', 'token_id'),
      scope: _requiredText(json, 'Scope', 'scope'),
      enabled: enabledRaw,
      ownerAddress: _optionalText(json, 'OwnerAddress', 'owner_address'),
      budgetWei:
          lifecycle?.managed == true
              ? text6572(lifecycle!.raw, 'budget_wei')
              : _exactWei(json, 'BudgetWei', 'budget_wei'),
      startsAt: _optionalText(json, 'StartsAt', 'starts_at'),
      endsAt: _optionalText(json, 'EndsAt', 'ends_at'),
      updatedAt: _requiredText(json, 'UpdatedAt', 'updated_at'),
    );
  }
}

class FaucetOwnerCampaignRequest {
  final String ownerAddress;
  final String id;
  final String name;
  final String tokenId;
  final String scope;
  final String budgetWei;
  final bool enabled;
  final String startsAt;
  final String endsAt;
  final String? expectedUpdatedAt;
  final String? requestKey;

  const FaucetOwnerCampaignRequest({
    required this.ownerAddress,
    required this.id,
    required this.name,
    required this.tokenId,
    required this.scope,
    required this.budgetWei,
    required this.enabled,
    required this.startsAt,
    required this.endsAt,
    this.expectedUpdatedAt,
    this.requestKey,
  });

  void validate() {
    if (!validOwnerAddress(ownerAddress) ||
        !validOwnerResourceId(id) ||
        !validOwnerResourceId(tokenId) ||
        name.trim().isEmpty ||
        name.trim().length > 128 ||
        !const ['public', 'invite', 'allowlist'].contains(scope) ||
        !validOwnerWei(budgetWei)) {
      throw const FaucetException('Invalid owner campaign fields');
    }
    if (requestKey != null &&
        (requestKey!.isEmpty ||
            requestKey!.length > 128 ||
            requestKey!.contains(RegExp(r'[,\s]')))) {
      throw const FaucetException('Invalid campaign request key');
    }
    final start = startsAt.trim().isEmpty ? null : DateTime.tryParse(startsAt);
    final end = endsAt.trim().isEmpty ? null : DateTime.tryParse(endsAt);
    if ((startsAt.isNotEmpty &&
            (start == null || !_ownerUtcTime.hasMatch(startsAt))) ||
        (endsAt.isNotEmpty &&
            (end == null || !_ownerUtcTime.hasMatch(endsAt))) ||
        (start != null && end != null && !start.isBefore(end)) ||
        (expectedUpdatedAt != null &&
            (DateTime.tryParse(expectedUpdatedAt!) == null ||
                !_ownerUtcTime.hasMatch(expectedUpdatedAt!)))) {
      throw const FaucetException('Invalid owner campaign dates');
    }
  }

  Map<String, dynamic> toJson(FaucetWalletProof proof) {
    validate();
    if (proof.walletAddress.toLowerCase() != ownerAddress.toLowerCase()) {
      throw const FaucetInvalidSignatureError('Owner wallet mismatch');
    }
    return {
      'owner_address': ownerAddress,
      'id': id.trim(),
      'name': name.trim(),
      'token_id': tokenId.trim(),
      'scope': scope,
      'budget_wei': budgetWei.trim(),
      'enabled': enabled,
      'starts_at': startsAt.trim(),
      'ends_at': endsAt.trim(),
      'wallet_challenge_id': proof.challengeId,
      'wallet_signature': proof.signature,
      if (expectedUpdatedAt != null) 'expected_updated_at': expectedUpdatedAt,
      if (requestKey != null) 'request_key': requestKey,
    };
  }
}
