import 'package:scavium_wallet/features/assets/domain/token_info.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';

/// Local, account/chain-scoped watch record. Tracking does not establish
/// ownership, registration, approval, distribution eligibility or curatorship.
class TrackedErc20Contract {
  final int chainId;
  final String trackedBy;
  final String contractAddress;
  final String name;
  final String symbol;
  final int decimals;
  final String? declaredOwner;
  final String? codeSha256;
  final DateTime inspectedAtUtc;
  final DateTime savedAtUtc;

  const TrackedErc20Contract({
    required this.chainId,
    required this.trackedBy,
    required this.contractAddress,
    required this.name,
    required this.symbol,
    required this.decimals,
    required this.declaredOwner,
    required this.codeSha256,
    required this.inspectedAtUtc,
    required this.savedAtUtc,
  });

  static String normalizeAddress(String value) =>
      TokenInfo.normalizeContractAddress(value);

  static TrackedErc20Contract fromInspection({
    required Erc20ContractInspection inspection,
    required String account,
    required int expectedChainId,
    required DateTime nowUtc,
  }) {
    final now = nowUtc.toUtc();
    if (inspection.chainId != expectedChainId ||
        expectedChainId <= 0 ||
        !inspection.isFreshAt(now) ||
        inspection.name.trim().isEmpty ||
        inspection.name.length > 128 ||
        inspection.symbol.trim().isEmpty ||
        inspection.symbol.length > 32 ||
        inspection.decimals < 0 ||
        inspection.decimals > 36 ||
        (inspection.codeSha256 != null &&
            !RegExp(r'^0x[a-fA-F0-9]{64}$').hasMatch(inspection.codeSha256!)) ||
        (inspection.declaredOwner != null &&
            !TokenInfo.isValidContractAddress(inspection.declaredOwner!))) {
      throw const FormatException(
        'A fresh matching ERC-20 inspection is required',
      );
    }
    if (BigInt.parse(
          normalizeAddress(inspection.contractAddress).substring(2),
          radix: 16,
        ) ==
        BigInt.zero) {
      throw const FormatException('Contract address must not be zero');
    }
    return TrackedErc20Contract(
      chainId: expectedChainId,
      trackedBy: normalizeAddress(account),
      contractAddress: normalizeAddress(inspection.contractAddress),
      name: inspection.name,
      symbol: inspection.symbol,
      decimals: inspection.decimals,
      declaredOwner: inspection.declaredOwner,
      codeSha256: inspection.codeSha256,
      inspectedAtUtc: inspection.inspectedAtUtc.toUtc(),
      savedAtUtc: now,
    );
  }

  /// Bytecode fingerprints help detect changes but do not see proxy upgrades
  /// behind a stable proxy bytecode. Re-inspection is not a security audit.
  bool metadataMatches(Erc20ContractInspection inspection) =>
      chainId == inspection.chainId &&
      contractAddress == normalizeAddress(inspection.contractAddress) &&
      name == inspection.name &&
      symbol == inspection.symbol &&
      decimals == inspection.decimals &&
      (codeSha256 == null || codeSha256 == inspection.codeSha256);

  /// Public Faucet claim catalog inclusion, not provisional listing/curation.
  FaucetToken? matchingActiveCatalogToken(List<FaucetToken> tokens) {
    for (final token in tokens) {
      if (token.type.toLowerCase() != 'erc20' || token.address == null) {
        continue;
      }
      if (!TokenInfo.isValidContractAddress(token.address!)) {
        continue;
      }
      if (normalizeAddress(token.address!) == contractAddress &&
          token.decimals == decimals &&
          token.symbol == symbol) {
        return token;
      }
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'chain_id': chainId,
    'tracked_by': trackedBy,
    'contract_address': contractAddress,
    'name': name,
    'symbol': symbol,
    'decimals': decimals,
    'declared_owner': declaredOwner,
    'code_sha256': codeSha256,
    'inspected_at_utc': inspectedAtUtc.toIso8601String(),
    'saved_at_utc': savedAtUtc.toIso8601String(),
  };

  factory TrackedErc20Contract.fromJson(Map<String, dynamic> json) {
    final chainId = json['chain_id'];
    final decimals = json['decimals'];
    final trackedBy = json['tracked_by'];
    final contract = json['contract_address'];
    final name = json['name'];
    final symbol = json['symbol'];
    final owner = json['declared_owner'];
    final sha = json['code_sha256'];
    final inspectedAt = DateTime.tryParse('${json['inspected_at_utc']}');
    final savedAt = DateTime.tryParse('${json['saved_at_utc']}');
    if (chainId is! int ||
        chainId <= 0 ||
        decimals is! int ||
        decimals < 0 ||
        decimals > 36 ||
        trackedBy is! String ||
        contract is! String ||
        name is! String ||
        name.isEmpty ||
        name.length > 128 ||
        symbol is! String ||
        symbol.isEmpty ||
        symbol.length > 32 ||
        inspectedAt == null ||
        savedAt == null ||
        (owner != null &&
            (owner is! String || !TokenInfo.isValidContractAddress(owner))) ||
        (sha != null &&
            (sha is! String ||
                !RegExp(r'^0x[a-fA-F0-9]{64}$').hasMatch(sha)))) {
      throw const FormatException('Invalid tracked ERC-20 record');
    }
    return TrackedErc20Contract(
      chainId: chainId,
      trackedBy: normalizeAddress(trackedBy),
      contractAddress: normalizeAddress(contract),
      name: name,
      symbol: symbol,
      decimals: decimals,
      declaredOwner: owner,
      codeSha256: sha,
      inspectedAtUtc: inspectedAt.toUtc(),
      savedAtUtc: savedAt.toUtc(),
    );
  }
}
