import 'package:scavium_wallet/features/faucet/domain/faucet_intent_6572.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';

Never _invalid() =>
    throw const FaucetInvalidResponseError(
      'Invalid Faucet 6564 policy or campaign compatibility response',
    );

String _string(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.isEmpty || value.trim() != value) _invalid();
  return value;
}

bool _bool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! bool) _invalid();
  return value;
}

String _id(Map<String, dynamic> json, String key) {
  final value = _string(json, key);
  if (!validOwnerResourceId(value)) _invalid();
  return value;
}

String _address(Map<String, dynamic> json, String key) {
  final value = _string(json, key);
  if (!validOwnerAddress(value)) _invalid();
  return value;
}

BigInt _positive(Map<String, dynamic> json, String key) {
  final value = _string(json, key);
  if (!validOwnerWei(value, allowZero: false)) _invalid();
  final parsed = BigInt.parse(value);
  if (parsed.bitLength > 256) _invalid();
  return parsed;
}

DateTime _utc(String raw) {
  // Keep the original RFC3339Nano string for POST; Dart truncates nanos.
  if (!RegExp(
    r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,9})?Z$',
  ).hasMatch(raw)) {
    _invalid();
  }
  final parsed = DateTime.tryParse(raw);
  if (parsed == null ||
      !parsed.isUtc ||
      parsed.toIso8601String().substring(0, 19) != raw.substring(0, 19)) {
    _invalid();
  }
  return parsed;
}

/// Authenticated short-lived instruction, not authorization to spend funds.
class FaucetDepositPolicy {
  final BigInt chainId;
  final String campaignId;
  final String tokenId;
  final String tokenContract;
  final String erc20Recipient;
  final String scvRecipient;
  final int minConfirmations;
  final bool canCreditErc20;
  final bool canCreditScv;
  final bool directTransfersOnly;
  final String revision;
  final String expiresAtRaw;
  final DateTime expiresAt;
  final String? policyId, issuedAtRaw;
  bool get durable => policyId != null;

  const FaucetDepositPolicy._({
    required this.chainId,
    required this.campaignId,
    required this.tokenId,
    required this.tokenContract,
    required this.erc20Recipient,
    required this.scvRecipient,
    required this.minConfirmations,
    required this.canCreditErc20,
    required this.canCreditScv,
    required this.directTransfersOnly,
    required this.revision,
    required this.expiresAtRaw,
    required this.expiresAt,
    this.policyId,
    this.issuedAtRaw,
  });

  factory FaucetDepositPolicy.fromJson(Map<String, dynamic> json) {
    final depth = json['min_canonical_confirmations'];
    final revision = _string(json, 'revision');
    if (depth is! int ||
        depth <= 0 ||
        depth > 9007199254740991 ||
        !RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(revision)) {
      _invalid();
    }
    final expiry = _string(json, 'expires_at');
    final policyId = json['policy_id'];
    final issued = json['issued_at'];
    if ((policyId == null) != (issued == null) ||
        (policyId != null &&
            (policyId is! String ||
                !policyId6572.hasMatch(policyId) ||
                issued is! String))) {
      _invalid();
    }
    if (issued is String &&
        (nanos6572(expiry) <= nanos6572(issued) ||
            nanos6572(expiry) - nanos6572(issued) >
                BigInt.from(120000000000))) {
      _invalid();
    }
    return FaucetDepositPolicy._(
      policyId: policyId as String?,
      issuedAtRaw: issued as String?,
      chainId: _positive(json, 'chain_id'),
      campaignId: _id(json, 'campaign_id'),
      tokenId: _id(json, 'token_id'),
      tokenContract: _address(json, 'token_contract'),
      erc20Recipient: _address(json, 'erc20_recipient'),
      scvRecipient: _address(json, 'scv_recipient'),
      minConfirmations: depth,
      canCreditErc20: _bool(json, 'can_credit_erc20'),
      canCreditScv: _bool(json, 'can_credit_scv'),
      directTransfersOnly: _bool(json, 'direct_transfers_only'),
      revision: revision,
      expiresAtRaw: expiry,
      expiresAt: _utc(expiry),
    );
  }

  Map<String, dynamic> toJson() => {
    'chain_id': chainId.toString(),
    'campaign_id': campaignId,
    'token_id': tokenId,
    'token_contract': tokenContract,
    'erc20_recipient': erc20Recipient,
    'scv_recipient': scvRecipient,
    'min_canonical_confirmations': minConfirmations,
    'can_credit_erc20': canCreditErc20,
    'can_credit_scv': canCreditScv,
    'direct_transfers_only': directTransfersOnly,
    'revision': revision,
    'expires_at': expiresAtRaw,
    if (policyId != null) 'policy_id': policyId,
    if (issuedAtRaw != null) 'issued_at': issuedAtRaw,
  };
  bool compatibleOrigin(FaucetDepositPolicy other, String asset) =>
      durable &&
      other.durable &&
      chainId == other.chainId &&
      campaignId == other.campaignId &&
      tokenId == other.tokenId &&
      tokenContract.toLowerCase() == other.tokenContract.toLowerCase() &&
      erc20Recipient.toLowerCase() == other.erc20Recipient.toLowerCase() &&
      scvRecipient.toLowerCase() == other.scvRecipient.toLowerCase() &&
      allows(asset) &&
      other.allows(asset);

  bool freshAt(DateTime now) =>
      now.isBefore(expiresAt) &&
      !expiresAt.isAfter(now.add(const Duration(seconds: 125)));

  String recipientFor(String asset) {
    if (asset == 'erc20') return erc20Recipient;
    if (asset == 'scv') return scvRecipient;
    throw const FaucetException('Unknown funding asset');
  }

  bool allows(String asset) =>
      directTransfersOnly &&
      (asset == 'erc20' ? canCreditErc20 : asset == 'scv' && canCreditScv);

  void requireScope({
    required int chain,
    required String campaign,
    required String token,
    required String contract,
    required DateTime now,
    String? asset,
  }) {
    if (chainId != BigInt.from(chain) ||
        campaignId != campaign ||
        tokenId != token ||
        tokenContract.toLowerCase() != contract.toLowerCase() ||
        !freshAt(now) ||
        !directTransfersOnly ||
        (asset != null && !allows(asset))) {
      throw const FaucetException(
        'Funding policy is stale, incompatible or unavailable. Refresh funding.',
      );
    }
  }

  bool sameInstruction(FaucetDepositPolicy other) =>
      chainId == other.chainId &&
      campaignId == other.campaignId &&
      tokenId == other.tokenId &&
      durable == other.durable &&
      revision == other.revision &&
      tokenContract.toLowerCase() == other.tokenContract.toLowerCase() &&
      erc20Recipient.toLowerCase() == other.erc20Recipient.toLowerCase() &&
      scvRecipient.toLowerCase() == other.scvRecipient.toLowerCase() &&
      minConfirmations == other.minConfirmations &&
      canCreditErc20 == other.canCreditErc20 &&
      canCreditScv == other.canCreditScv &&
      directTransfersOnly == other.directTransfersOnly;
}

class FaucetCampaignCompatibility {
  final BigInt chainId;
  final String tokenId;
  final String campaignId;
  final String tokenType;
  final BigInt amountWei;
  final bool publicEligibleNow;
  final String reason;
  final bool explicitCampaignRequired;

  const FaucetCampaignCompatibility._(
    this.chainId,
    this.tokenId,
    this.campaignId,
    this.tokenType,
    this.amountWei,
    this.publicEligibleNow,
    this.reason,
    this.explicitCampaignRequired,
  );

  factory FaucetCampaignCompatibility.fromJson(Map<String, dynamic> json) {
    final type = _string(json, 'token_type');
    final eligible = _bool(json, 'public_eligible_now');
    final reason = _string(json, 'reason');
    if (!const {'native', 'erc20'}.contains(type) ||
        (eligible && reason != 'eligible') ||
        (!eligible &&
            !const {
              'campaign_disabled',
              'campaign_not_started',
              'campaign_ended',
              'faucet_unavailable',
            }.contains(reason))) {
      _invalid();
    }
    return FaucetCampaignCompatibility._(
      _positive(json, 'chain_id'),
      _id(json, 'token_id'),
      _id(json, 'campaign_id'),
      type,
      _positive(json, 'amount_wei'),
      eligible,
      reason,
      _bool(json, 'explicit_campaign_required'),
    );
  }

  void requireIdentity({
    required int chain,
    required String token,
    required String campaign,
    required String type,
    required String amount,
  }) {
    if (chainId != BigInt.from(chain) ||
        tokenId != token ||
        campaignId != campaign ||
        tokenType != type ||
        amountWei.toString() != amount) {
      _invalid();
    }
  }

  void requireEligible() {
    if (!publicEligibleNow) {
      throw FaucetException(
        'Campaign does not currently accept public claims: $reason',
      );
    }
  }
}

/// Immutable read-only preparation; it contains no signing or broadcast method.
class FaucetFundingQuote {
  final String owner;
  final String asset;
  final String recipient;
  final BigInt amountWei;
  final BigInt gasLimit;
  final BigInt gasPriceWei;
  final String revision;
  final String expiresAtRaw;

  const FaucetFundingQuote({
    required this.owner,
    required this.asset,
    required this.recipient,
    required this.amountWei,
    required this.gasLimit,
    required this.gasPriceWei,
    required this.revision,
    required this.expiresAtRaw,
  });

  BigInt get feeWei => gasLimit * gasPriceWei;
}
