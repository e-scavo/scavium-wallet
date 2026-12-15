import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/assets/application/token_registry_controller.dart';
import 'package:scavium_wallet/features/assets/domain/asset_account_context.dart';
import 'package:scavium_wallet/features/assets/domain/asset_item.dart';
import 'package:scavium_wallet/features/assets/domain/asset_kind.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';

final assetsControllerProvider =
    AsyncNotifierProvider<AssetsController, List<AssetItem>>(
      AssetsController.new,
    );

// Exact display, including tiny nonzero amounts. Never use double for money.
String formatAssetUnits(BigInt value, int decimals, {int minimumFraction = 0}) {
  if (value.isNegative ||
      decimals < 0 ||
      decimals > 255 ||
      minimumFraction < 0 ||
      minimumFraction > decimals) {
    throw ArgumentError('Invalid balance precision');
  }
  if (decimals == 0) return value.toString();
  final divisor = BigInt.from(10).pow(decimals);
  final whole = value ~/ divisor;
  final fraction = (value % divisor).toString().padLeft(decimals, '0');
  final trimmed = fraction
      .replaceFirst(RegExp(r'0+$'), '')
      .padRight(minimumFraction, '0');
  return trimmed.isEmpty ? '$whole' : '$whole.$trimmed';
}

class AssetsController extends AsyncNotifier<List<AssetItem>> {
  String? _lastScope;
  List<AssetItem>? _lastGood;
  int _revision = 0;

  @override
  Future<List<AssetItem>> build() async {
    final account =
        ref.watch(walletControllerProvider).valueOrNull?.activeAccount;
    final registry = ref.watch(tokenRegistryControllerProvider);
    final rpc = ref.read(scaviumRpcServiceProvider);
    final revision = ++_revision;
    if (account == null) {
      _lastScope = null;
      _lastGood = null;
      return [];
    }
    final scope =
        '${AppConfig.current.chainId}|${account.id}|${account.address.toLowerCase()}';
    if (_lastScope != scope) {
      _lastScope = scope;
      _lastGood = null;
    }
    final accountContext = AssetAccountContext.fromWalletAccount(account);
    try {
      final tokens =
          registry.hasValue
              ? registry.requireValue
              : await ref.read(tokenRegistryControllerProvider.future);
      final balances = await rpc.readPortfolioBalances(
        owner: account.address,
        contracts: tokens.map((t) => t.contractAddress).toList(),
      );
      final native = balances['native']!;
      final items = <AssetItem>[
        AssetItem(
          kind: AssetKind.native,
          accountContext: accountContext,
          title: 'SCAVIUM',
          symbol: AppConfig.current.nativeSymbol,
          contractAddress: null,
          decimals: AppConfig.current.nativeDecimals,
          rawBalance: native,
          displayBalance: formatAssetUnits(
            native,
            AppConfig.current.nativeDecimals,
            minimumFraction: 6,
          ),
        ),
        for (final token in tokens)
          AssetItem(
            kind: AssetKind.erc20,
            accountContext: accountContext,
            title: token.name,
            symbol: token.symbol,
            contractAddress: token.contractAddress,
            decimals: token.decimals,
            rawBalance: balances[token.contractAddress.toLowerCase()]!,
            displayBalance: formatAssetUnits(
              balances[token.contractAddress.toLowerCase()]!,
              token.decimals,
            ),
          ),
      ];
      if (revision == _revision && scope == _lastScope) {
        _lastGood = List.unmodifiable(items);
      }
      return items;
    } catch (error, stack) {
      if (revision == _revision && scope == _lastScope && _lastGood != null) {
        return _lastGood!.map((i) => i.asStale()).toList(growable: false);
      }
      Error.throwWithStackTrace(error, stack);
    }
  }

  Future<void> refreshAssets() async {
    ref.invalidate(tokenRegistryControllerProvider);
    ref.invalidateSelf();
    try {
      await future;
    } catch (_) {
      /* state exposes the failure */
    }
  }
}
