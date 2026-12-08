import 'package:scavium_wallet/features/assets/domain/token_info.dart';

/// One read-only snapshot of an ERC-20 on the configured SCAVIUM chain.
///
/// An owner() result is an advisory hint, NOT a proof of token ownership:
/// ERC-20 does not standardize ownership and contracts may use AccessControl,
/// proxies, governance, multisigs, or other authorization rules. Faucet must
/// independently verify the signed submitting account and on-chain authority.
class Erc20ContractInspection {
  final int chainId;
  final int blockNumber;
  final DateTime inspectedAtUtc;
  final String contractAddress;
  final String name;
  final String symbol;
  final int decimals;
  final String? declaredOwner;

  /// SHA-256 of observed runtime bytecode, not an audit or proxy guarantee.
  final String? codeSha256;

  const Erc20ContractInspection({
    required this.chainId,
    required this.blockNumber,
    required this.inspectedAtUtc,
    required this.contractAddress,
    required this.name,
    required this.symbol,
    required this.decimals,
    required this.declaredOwner,
    this.codeSha256,
  });

  /// A local UX freshness bound. Backend always rechecks authority and code.
  bool isFreshAt(
    DateTime nowUtc, {
    Duration maximumAge = const Duration(minutes: 5),
  }) {
    final age = nowUtc.toUtc().difference(inspectedAtUtc.toUtc());
    return !age.isNegative && age <= maximumAge;
  }

  bool isForContract(String value) {
    if (!TokenInfo.isValidContractAddress(value)) {
      return false;
    }
    return TokenInfo.normalizeContractAddress(value) ==
        TokenInfo.normalizeContractAddress(contractAddress);
  }

  bool matchesMetadata({
    required String contract,
    required String tokenName,
    required String tokenSymbol,
    required int tokenDecimals,
  }) =>
      isForContract(contract) &&
      name == tokenName.trim() &&
      symbol == tokenSymbol.trim() &&
      decimals == tokenDecimals;

  bool? ownerFunctionMatches(String activeAccount) {
    if (declaredOwner == null ||
        !TokenInfo.isValidContractAddress(activeAccount)) {
      return null;
    }
    return declaredOwner!.toLowerCase() == activeAccount.trim().toLowerCase();
  }

  TokenInfo toTokenInfo() => TokenInfo(
    contractAddress: TokenInfo.normalizeContractAddress(contractAddress),
    name: name,
    symbol: symbol,
    decimals: decimals,
  );
}
