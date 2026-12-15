import 'package:scavium_wallet/features/assets/domain/asset_account_context.dart';
import 'package:scavium_wallet/features/assets/domain/asset_kind.dart';

class AssetItem {
  final AssetKind kind;
  final AssetAccountContext? accountContext;
  final String title;
  final String symbol;
  final String? contractAddress;
  final int decimals;
  final BigInt rawBalance;
  final String displayBalance;
  final bool stale;

  const AssetItem({
    required this.kind,
    this.accountContext,
    required this.title,
    required this.symbol,
    required this.contractAddress,
    required this.decimals,
    required this.rawBalance,
    required this.displayBalance,
    this.stale = false,
  });

  AssetItem asStale() => AssetItem(
    kind: kind,
    accountContext: accountContext,
    title: title,
    symbol: symbol,
    contractAddress: contractAddress,
    decimals: decimals,
    rawBalance: rawBalance,
    displayBalance: displayBalance,
    stale: true,
  );
}
