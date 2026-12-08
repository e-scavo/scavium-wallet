import 'package:scavium_wallet/core/config/app_config.dart';

/// Time-limited network observation. Not a signed transaction or guarantee
/// of inclusion. No private key, mnemonic, signature or raw bytecode stored.
class ContractDeploymentQuote {
  final String sender;
  final String rpcUrl;
  final int chainId;
  final String payloadSha256;
  final int nonce;
  final int gasLimit;
  final BigInt gasPriceWei;
  final BigInt maximumFeeWei;
  final DateTime observedAtUtc;

  const ContractDeploymentQuote({
    required this.sender,
    required this.rpcUrl,
    required this.chainId,
    required this.payloadSha256,
    required this.nonce,
    required this.gasLimit,
    required this.gasPriceWei,
    required this.maximumFeeWei,
    required this.observedAtUtc,
  });

  bool isFreshAt(DateTime now) {
    final age = now.toUtc().difference(observedAtUtc);
    return chainId == AppConfig.current.chainId &&
        !age.isNegative &&
        age <= const Duration(seconds: 90) &&
        nonce >= 0 &&
        gasLimit > 21000 &&
        gasLimit <= 10000000 &&
        gasPriceWei > BigInt.zero &&
        maximumFeeWei == BigInt.from(gasLimit) * gasPriceWei;
  }
}
