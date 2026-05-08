import 'package:scavium_wallet/core/config/app_flavor.dart';

class AppConfig {
  final AppFlavor flavor;
  final String appName;
  final List<String> rpcUrls;
  final String explorerBaseUrl;
  final int chainId;
  final String nativeSymbol;
  final int nativeDecimals;
  final String faucetBaseUrl;
  final bool faucetEnableWalletProof;
  final bool faucetChallengeRetryOnExpired;

  const AppConfig({
    required this.flavor,
    required this.appName,
    required this.rpcUrls,
    required this.explorerBaseUrl,
    required this.chainId,
    required this.nativeSymbol,
    required this.nativeDecimals,
    required this.faucetBaseUrl,
    required this.faucetEnableWalletProof,
    required this.faucetChallengeRetryOnExpired,
  });

  /// Compatibilidad total con el código existente.
  /// Durante esta fase seguimos usando el primer endpoint como primario.
  String get rpcUrl {
    if (rpcUrls.isEmpty) {
      throw StateError('AppConfig.rpcUrls no puede estar vacío');
    }
    return rpcUrls.first;
  }

  String get addressExplorerPath => '$explorerBaseUrl/address';
  String get txExplorerPath => '$explorerBaseUrl/tx';

  static const current = AppConfig(
    flavor: AppFlavor.dev,
    appName: 'SCAVIUM Wallet',
    rpcUrls: [
      'https://r01.testnet.scavium.network',
      'https://r02.testnet.scavium.network',
    ],
    explorerBaseUrl: 'https://explorer.testnet.scavium.network',
    chainId: 1987374788,
    nativeSymbol: 'SCV',
    nativeDecimals: 18,
    faucetBaseUrl: String.fromEnvironment(
      'FAUCET_BASE_URL',
      defaultValue: 'https://faucet.testnet.scavium.network',
    ),
    faucetEnableWalletProof: bool.fromEnvironment(
      'FAUCET_ENABLE_WALLET_PROOF',
      defaultValue: true,
    ),
    faucetChallengeRetryOnExpired: bool.fromEnvironment(
      'FAUCET_CHALLENGE_RETRY_ON_EXPIRED',
      defaultValue: true,
    ),
  );
}
