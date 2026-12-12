import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';

String catalogString(Map<String, dynamic> raw, String key) {
  final v = raw[key];
  if (v is! String || v.isEmpty) {
    throw FaucetInvalidResponseError('Invalid Faucet catalog $key');
  }
  return v;
}

String catalogOptional(Map<String, dynamic> raw, String key) {
  final v = raw[key];
  if (v == null) return '';
  if (v is! String) {
    throw FaucetInvalidResponseError('Invalid Faucet catalog $key');
  }
  return v;
}

bool catalogBool(Map<String, dynamic> raw, String key) {
  if (raw[key] is! bool) {
    throw FaucetInvalidResponseError('Invalid Faucet catalog $key');
  }
  return raw[key] as bool;
}

int catalogInt(Map<String, dynamic> raw, String key, {int? max}) {
  final v = raw[key];
  if (v is! int || v < 0 || (max != null && v > max)) {
    throw FaucetInvalidResponseError('Invalid Faucet catalog $key');
  }
  return v;
}

String catalogWei(Map<String, dynamic> raw, String key) {
  final v = catalogString(raw, key);
  if (!validOwnerWei(v)) {
    throw FaucetInvalidResponseError('Invalid Faucet catalog $key');
  }
  return v;
}

Map<String, dynamic> catalogObject(Object? raw) {
  if (raw is! Map<String, dynamic>) {
    throw const FaucetInvalidResponseError('Invalid Faucet catalog record');
  }
  return raw;
}

List<T> catalogRows<T>(
  Map<String, dynamic> json,
  String key,
  T Function(Map<String, dynamic>) decode,
) {
  final raw = json[key];
  if (raw is! List) {
    throw const FaucetInvalidResponseError('Missing Faucet catalog records');
  }
  return List<T>.unmodifiable(
    raw.map((entry) => decode(catalogObject(entry))),
  );
}

const catalogCurationStates = <String>{
  'provisional', 'curated', 'suspended', 'legacy', 'configured',
};

class FaucetCatalogToken {
  final String id, symbol, name, type, address, amountWei;
  final int decimals;
  final bool published, distributionEnabled;
  final String curationStatus, description, website, updatedAt;

  const FaucetCatalogToken({
    required this.id,
    required this.symbol,
    required this.name,
    required this.type,
    required this.address,
    required this.amountWei,
    required this.decimals,
    required this.published,
    required this.distributionEnabled,
    required this.curationStatus,
    required this.description,
    required this.website,
    required this.updatedAt,
  });

  factory FaucetCatalogToken.fromJson(Map<String, dynamic> raw) {
    final id = catalogString(raw, 'id');
    final type = catalogString(raw, 'type');
    final state = catalogString(raw, 'curation_status');
    final address = catalogOptional(raw, 'address');
    final decimals = catalogInt(raw, 'decimals', max: 36);
    if (!validOwnerResourceId(id) ||
        !const {'native', 'erc20'}.contains(type) ||
        !catalogCurationStates.contains(state) ||
        (type == 'erc20' && !validOwnerAddress(address))) {
      throw const FaucetInvalidResponseError('Invalid token catalog identity');
    }
    return FaucetCatalogToken(
      id: id,
      symbol: catalogString(raw, 'symbol'),
      name: catalogString(raw, 'name'),
      type: type,
      address: address,
      amountWei: catalogWei(raw, 'amount_wei'),
      decimals: decimals,
      published: catalogBool(raw, 'published'),
      distributionEnabled: catalogBool(raw, 'distribution_enabled'),
      curationStatus: state,
      description: catalogOptional(raw, 'description'),
      website: catalogOptional(raw, 'website'),
      updatedAt: catalogOptional(raw, 'updated_at'),
    );
  }
}

class FaucetCatalogCampaign {
  final String id, tokenId, name, amountWei, reason;
  final bool publicEligibleNow, liveAdmissionRequired;
  final String startsAt, endsAt;
  const FaucetCatalogCampaign({
    required this.id,
    required this.tokenId,
    required this.name,
    required this.amountWei,
    required this.reason,
    required this.publicEligibleNow,
    required this.liveAdmissionRequired,
    required this.startsAt,
    required this.endsAt,
  });

  factory FaucetCatalogCampaign.fromJson(Map<String, dynamic> raw) {
    final id = catalogString(raw, 'id');
    final token = catalogString(raw, 'token_id');
    if (!validOwnerResourceId(id) || !validOwnerResourceId(token)) {
      throw const FaucetInvalidResponseError('Invalid public campaign identity');
    }
    return FaucetCatalogCampaign(
      id: id,
      tokenId: token,
      name: catalogString(raw, 'name'),
      amountWei: catalogWei(raw, 'amount_wei'),
      reason: catalogString(raw, 'reason'),
      publicEligibleNow: catalogBool(raw, 'public_eligible_now'),
      liveAdmissionRequired: catalogBool(raw, 'live_admission_required'),
      startsAt: catalogOptional(raw, 'starts_at'),
      endsAt: catalogOptional(raw, 'ends_at'),
    );
  }
}

class FaucetOwnerRegistrationEntry {
  final String id, tokenId, symbol, name, address, status, reason, createdAt, updatedAt;
  const FaucetOwnerRegistrationEntry({
    required this.id, required this.tokenId, required this.symbol,
    required this.name, required this.address, required this.status,
    required this.reason, required this.createdAt, required this.updatedAt,
  });
  factory FaucetOwnerRegistrationEntry.fromJson(Map<String, dynamic> raw) {
    final id = catalogString(raw, 'id');
    final token = catalogString(raw, 'token_id');
    final address = catalogString(raw, 'address');
    if (!validOwnerResourceId(id) ||
        !validOwnerResourceId(token) || !validOwnerAddress(address)) {
      throw const FaucetInvalidResponseError('Invalid owner registration');
    }
    return FaucetOwnerRegistrationEntry(
      id: id, tokenId: token,
      symbol: catalogString(raw, 'symbol'),
      name: catalogString(raw, 'name'),
      address: address,
      status: catalogString(raw, 'status'),
      reason: catalogOptional(raw, 'reason'),
      createdAt: catalogString(raw, 'created_at'),
      updatedAt: catalogString(raw, 'updated_at'),
    );
  }
}

class FaucetOwnerInvitation {
  final String code, updatedAt;
  final int maxUses, uses;
  final bool enabled;
  const FaucetOwnerInvitation({
    required this.code, required this.updatedAt,
    required this.maxUses, required this.uses, required this.enabled,
  });
  factory FaucetOwnerInvitation.fromJson(Map<String, dynamic> raw) {
    final code = catalogString(raw, 'code');
    final max = catalogInt(raw, 'max_uses', max: 1000000);
    final uses = catalogInt(raw, 'uses');
    if (code.length > 128 ||
        code.trim() != code ||
        code.runes.any((r) => r < 33 || r > 126) ||
        (max > 0 && uses > max)) {
      throw const FaucetInvalidResponseError('Invalid invitation entry');
    }
    return FaucetOwnerInvitation(
      code: code, maxUses: max, uses: uses,
      enabled: catalogBool(raw, 'enabled'),
      updatedAt: catalogString(raw, 'updated_at'),
    );
  }
}

class FaucetOwnerAllowlistEntry {
  final String address, note, createdAt;
  const FaucetOwnerAllowlistEntry({
    required this.address, required this.note, required this.createdAt,
  });
  factory FaucetOwnerAllowlistEntry.fromJson(Map<String, dynamic> raw) {
    final address = catalogString(raw, 'address');
    if (!validOwnerAddress(address)) {
      throw const FaucetInvalidResponseError('Invalid allowlist address');
    }
    return FaucetOwnerAllowlistEntry(
      address: address,
      note: catalogOptional(raw, 'note'),
      createdAt: catalogString(raw, 'created_at'),
    );
  }
}

class FaucetOwnerClaimEntry {
  final String claimId, campaignId, tokenId, address, amountWei, status, txHash, createdAt, updatedAt;
  const FaucetOwnerClaimEntry({
    required this.claimId, required this.campaignId,
    required this.tokenId, required this.address,
    required this.amountWei, required this.status,
    required this.txHash, required this.createdAt, required this.updatedAt,
  });
  factory FaucetOwnerClaimEntry.fromJson(Map<String, dynamic> raw) {
    final id = catalogString(raw, 'claim_id');
    final campaignId = catalogString(raw, 'campaign_id');
    final tokenId = catalogString(raw, 'token_id');
    final address = catalogString(raw, 'address');
    final hash = catalogOptional(raw, 'tx_hash');
    if (!RegExp(r'^claim_[a-zA-Z0-9_-]+$').hasMatch(id) ||
        !validOwnerResourceId(campaignId) ||
        !validOwnerResourceId(tokenId) ||
        !validOwnerAddress(address) ||
        (hash.isNotEmpty && !RegExp(r'^0x[a-fA-F0-9]{64}$').hasMatch(hash))) {
      throw const FaucetInvalidResponseError('Invalid owner claim entry');
    }
    return FaucetOwnerClaimEntry(
      claimId: id, campaignId: campaignId, tokenId: tokenId,
      address: address, amountWei: catalogWei(raw, 'amount_wei'),
      status: catalogString(raw, 'status'), txHash: hash,
      createdAt: catalogString(raw, 'created_at'),
      updatedAt: catalogString(raw, 'updated_at'),
    );
  }
}

class FaucetOwnerMutationResult {
  final bool replayed;
  const FaucetOwnerMutationResult({required this.replayed});
  factory FaucetOwnerMutationResult.fromJson(Map<String, dynamic> raw) {
    if (raw['status'] != 'ok' || raw['replayed'] is! bool) {
      throw const FaucetInvalidResponseError('Invalid owner mutation acknowledgement');
    }
    return FaucetOwnerMutationResult(replayed: raw['replayed'] as bool);
  }
}
