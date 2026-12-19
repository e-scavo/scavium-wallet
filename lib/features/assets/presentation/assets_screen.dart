import 'package:flutter/material.dart';
import 'package:scavium_wallet/shared/widgets/copyable_asset_balance.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:scavium_wallet/app/router/route_names.dart';
import 'package:scavium_wallet/app/theme/tokens/scavo_tokens.dart';
import 'package:scavium_wallet/features/assets/application/assets_controller.dart';
import 'package:scavium_wallet/features/assets/domain/asset_account_context.dart';
import 'package:scavium_wallet/features/assets/domain/asset_item.dart';
import 'package:scavium_wallet/features/assets/domain/asset_kind.dart';
import 'package:scavium_wallet/features/assets/domain/portfolio_summary.dart';
import 'package:scavium_wallet/shared/widgets/feedback/state_message.dart';
import 'package:scavium_wallet/shared/widgets/scavium_card.dart';
import 'package:scavium_wallet/shared/widgets/scavium_scaffold.dart';

class AssetsScreen extends ConsumerWidget {
  const AssetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assetsState = ref.watch(assetsControllerProvider);

    return ScaviumScaffold(
      appBar: AppBar(
        title: const Text('Assets'),
        actions: [
          IconButton(
            onPressed: () => context.push(RouteNames.addToken),
            icon: const Icon(LucideIcons.plus, size: ScavoIconSize.action),
          ),
          IconButton(
            onPressed:
                () =>
                    ref.read(assetsControllerProvider.notifier).refreshAssets(),
            icon: const Icon(LucideIcons.refreshCw, size: ScavoIconSize.action),
          ),
        ],
      ),
      child: assetsState.when(
        data: (items) {
          if (items.isEmpty) {
            return const StateMessage(
              icon: LucideIcons.wallet,
              title: 'No assets available',
              subtitle: 'Your assets will appear here once loaded.',
            );
          }

          return RefreshIndicator(
            onRefresh:
                () =>
                    ref.read(assetsControllerProvider.notifier).refreshAssets(),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final horizontalPadding =
                    constraints.maxWidth >= 720 ? 32.0 : 20.0;

                return ListView.separated(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: 20,
                  ),
                  itemCount: items.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final child =
                        index == 0
                            ? _PortfolioSummaryCard(
                              summary: PortfolioSummary.fromAssets(items),
                              accountContext: items.first.accountContext,
                              stale: items.any((i) => i.stale),
                            )
                            : _AssetTile(item: items[index - 1]);

                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: child,
                      ),
                    );
                  },
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error:
            (e, _) => StateMessage(
              icon: LucideIcons.alertCircle,
              title: 'Error loading assets',
              subtitle:
                  'Cannot refresh balances. Check network and RPC connectivity, then refresh.',
            ),
      ),
    );
  }
}

class _PortfolioSummaryCard extends StatelessWidget {
  final PortfolioSummary summary;
  final AssetAccountContext? accountContext;
  final bool stale;

  const _PortfolioSummaryCard({
    required this.summary,
    required this.accountContext,
    required this.stale,
  });

  @override
  Widget build(BuildContext context) {
    return ScaviumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Portfolio summary',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          if (stale) ...[
            const SizedBox(height: 8),
            const Text(
              'Offline or RPC unavailable. Last known balances — not current. Refresh before sending.',
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _SummaryMetric(
                  label: 'Assets',
                  value: summary.totalAssets.toString(),
                ),
              ),
              Expanded(
                child: _SummaryMetric(
                  label: 'With balance',
                  value: summary.nonZeroAssetCount.toString(),
                ),
              ),
              Expanded(
                child: _SummaryMetric(
                  label: 'Tokens',
                  value: summary.erc20AssetCount.toString(),
                ),
              ),
            ],
          ),
          if (accountContext != null) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),
            Text(
              accountContext!.displayName,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              accountContext!.shortAddress,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _AssetTile extends StatelessWidget {
  final AssetItem item;

  const _AssetTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ScaviumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundColor: colorScheme.primary.withValues(alpha: 0.16),
              foregroundColor: colorScheme.primary,
              child: Text(
                item.symbol.characters.first,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            title: Text(item.title),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _AssetKindChip(kind: item.kind),
                  if (item.kind == AssetKind.erc20 &&
                      item.contractAddress != null)
                    Text(
                      _shortAddress(item.contractAddress!),
                      style: Theme.of(context).textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            onTap:
                item.stale
                    ? null
                    : () {
                      context.push(RouteNames.assetDetail, extra: item);
                    },
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: CopyableAssetBalance(
              enabled: !item.stale,
              units: item.rawBalance,
              decimals: item.decimals,
              symbol: item.symbol,
              suffix: item.stale ? ' (stale)' : '',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  String _shortAddress(String address) {
    final trimmed = address.trim();
    if (trimmed.length <= 14) {
      return trimmed;
    }
    return '${trimmed.substring(0, 8)}...${trimmed.substring(trimmed.length - 6)}';
  }
}

class _AssetKindChip extends StatelessWidget {
  final AssetKind kind;

  const _AssetKindChip({required this.kind});

  @override
  Widget build(BuildContext context) {
    final isNative = kind == AssetKind.native;

    return Chip(
      label: Text(isNative ? 'Native' : 'ERC-20'),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}
