import 'package:flutter/material.dart';
import 'package:scavium_wallet/shared/widgets/copyable_asset_balance.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:scavium_wallet/app/router/route_names.dart';
import 'package:scavium_wallet/app/theme/tokens/scavo_tokens.dart';
import 'package:scavium_wallet/features/assets/application/token_registry_controller.dart';
import 'package:scavium_wallet/features/assets/domain/asset_item.dart';
import 'package:scavium_wallet/features/assets/domain/asset_kind.dart';
import 'package:scavium_wallet/features/assets/domain/token_info.dart';
import 'package:scavium_wallet/shared/widgets/feedback/app_snackbar.dart';
import 'package:scavium_wallet/shared/widgets/feedback/confirm_dialog.dart';
import 'package:scavium_wallet/shared/widgets/scavium_card.dart';
import 'package:scavium_wallet/shared/widgets/scavium_primary_button.dart';
import 'package:scavium_wallet/shared/widgets/scavium_scaffold.dart';

class AssetDetailScreen extends ConsumerWidget {
  final AssetItem asset;

  const AssetDetailScreen({super.key, required this.asset});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ScaviumScaffold(
      appBar: AppBar(
        title: Text(asset.symbol),
        actions: [
          if (asset.kind == AssetKind.erc20)
            IconButton(
              onPressed: () async {
                await showDialog<void>(
                  context: context,
                  builder:
                      (context) => ConfirmDialog(
                        title: 'Remove token',
                        message:
                            'This will remove the token from your local list. It will not affect your on-chain funds.',
                        confirmText: 'Remove',
                        destructive: true,
                        onConfirm: () async {
                          await ref
                              .read(tokenRegistryControllerProvider.notifier)
                              .removeToken(asset.contractAddress!);

                          if (context.mounted) {
                            AppSnackbar.showInfo(context, 'Token removed');
                            context.pop();
                          }
                        },
                      ),
                );
              },
              icon: const Icon(LucideIcons.trash2, size: ScavoIconSize.action),
            ),
        ],
      ),
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          ScaviumCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  asset.title,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                CopyableAssetBalance(
                  enabled: !asset.stale,
                  prefix: 'Balance: ',
                  units: asset.rawBalance,
                  decimals: asset.decimals,
                  symbol: asset.symbol,
                ),
                const SizedBox(height: 8),
                Text('Decimals: ${asset.decimals}'),
                if (asset.contractAddress != null) ...[
                  const SizedBox(height: 8),
                  SelectableText('Contract: ${asset.contractAddress}'),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          ScaviumPrimaryButton(
            text: 'Send',
            onPressed: () {
              if (asset.kind == AssetKind.native) {
                context.push(RouteNames.send);
              } else {
                context.push(
                  RouteNames.sendToken,
                  extra: TokenInfo(
                    contractAddress: asset.contractAddress!,
                    name: asset.title,
                    symbol: asset.symbol,
                    decimals: asset.decimals,
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }
}
