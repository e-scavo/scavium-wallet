import 'faucet_asset_import.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_catalog_repository.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_catalog.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';

/// Public discovery is advisory. Before creating a claim the original
/// compatibility + admission gates must be checked again against live data.
class FaucetPublicCatalogPanel extends ConsumerStatefulWidget {
  final String? selectedTokenId;
  final List<FaucetToken> distributableTokens;
  final String? recipient;
  final bool importEnabled;
  final void Function(String tokenId, String campaignId) onSelected;

  const FaucetPublicCatalogPanel({
    super.key,
    required this.selectedTokenId,
    required this.distributableTokens,
    required this.recipient,
    required this.onSelected,
    this.importEnabled = true,
  });

  @override
  ConsumerState<FaucetPublicCatalogPanel> createState() =>
      _FaucetPublicCatalogPanelState();
}

class _FaucetPublicCatalogPanelState
    extends ConsumerState<FaucetPublicCatalogPanel> {
  List<FaucetCatalogToken>? _tokens;
  List<FaucetCatalogCampaign>? _campaigns;
  String? _browsingToken;
  String? _error;
  bool _busy = false;
  int _tokensOffset = 0;
  int _campaignsOffset = 0;
  static const _page = 20;

  @override
  void didUpdateWidget(covariant FaucetPublicCatalogPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.recipient != oldWidget.recipient) {
      _campaigns = null;
      _campaignsOffset = 0;
      _error = null;
      _browsingToken = null;
    }
  }

  Future<void> _loadTokens(int offset) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final rows = await ref
          .read(faucetOwnerCatalogRepositoryProvider)
          .publicTokens(offset: offset);
      if (!mounted) return;
      setState(() {
        _tokens = rows;
        _tokensOffset = offset;
        _campaigns = null;
        _browsingToken = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error =
                  'Cannot load published token catalog. No claim has been sent.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadCampaigns(String tokenId, int offset) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final rows = await ref
          .read(faucetOwnerCatalogRepositoryProvider)
          .publicCampaigns(tokenId, address: widget.recipient, offset: offset);
      if (!mounted) return;
      setState(() {
        _campaigns = rows;
        _browsingToken = tokenId;
        _campaignsOffset = offset;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'Cannot load public campaigns. No claim has been sent.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _campaignAmount(FaucetCatalogCampaign campaign) {
    for (final token in _tokens ?? const <FaucetCatalogToken>[]) {
      if (token.id == campaign.tokenId) {
        return FaucetAmountText(
          raw: campaign.amountWei,
          decimals: token.decimals,
          symbol: token.symbol,
        );
      }
    }
    return Text('${campaign.amountWei} base units');
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.distributableTokens.map((x) => x.id).toSet();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Discover published tokens and campaigns',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const Text(
              'Publication is separate from curation and distribution. '
              'Eligibility is indicative; the live claim policy and funding '
              'will be verified again before a claim.',
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _busy ? null : () => _loadTokens(0),
              child: const Text('Browse published tokens'),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_error != null) Text(_error!),
            if (_tokens != null) ...[
              if (_tokens!.isEmpty)
                const Text('No published tokens on this page.'),
              for (final t in _tokens!)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${t.symbol} • ${t.id}'),
                      if (t.id == widget.selectedTokenId)
                        const Text('Current claim token'),
                      Text(
                        '${t.curationStatus} • published=${t.published} • '
                        'distribution=${t.distributionEnabled}',
                      ),
                      if (t.published)
                        FaucetAssetImport(
                          key: ValueKey('public-import-${t.id}-${t.address}'),
                          account: widget.recipient,
                          contract: t.address,
                          type: t.type,
                          symbol: t.symbol,
                          decimals: t.decimals,
                          enabled: widget.importEnabled && !_busy,
                        ),
                      TextButton(
                        onPressed:
                            _busy || !t.published
                                ? null
                                : () => _loadCampaigns(t.id, 0),
                        child: const Text('View public campaigns'),
                      ),
                    ],
                  ),
                ),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed:
                        _busy || _tokensOffset == 0
                            ? null
                            : () => _loadTokens(_tokensOffset - _page),
                    child: const Text('Previous tokens'),
                  ),
                  Text('Offset $_tokensOffset'),
                  TextButton(
                    onPressed:
                        _busy || _tokens!.length < _page
                            ? null
                            : () => _loadTokens(_tokensOffset + _page),
                    child: const Text('Next tokens'),
                  ),
                ],
              ),
            ],
            if (_campaigns != null) ...[
              const Divider(),
              Text('Public campaigns for ${_browsingToken ?? ""}'),
              if (_campaigns!.isEmpty)
                const Text('No public campaigns on this page.'),
              for (final c in _campaigns!)
                ListTile(
                  title: Text(c.name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${c.id} • ${c.publicEligibleNow ? 'Eligible (indicative)' : faucetEligibilityLabel(c.reason)}',
                      ),
                      _campaignAmount(c),
                    ],
                  ),
                  trailing: OutlinedButton(
                    onPressed:
                        !_busy &&
                                c.publicEligibleNow &&
                                widget.recipient != null &&
                                active.contains(c.tokenId)
                            ? () => widget.onSelected(c.tokenId, c.id)
                            : null,
                    child: const Text('Select campaign'),
                  ),
                ),
              if (_campaigns!.any((c) => !active.contains(c.tokenId)))
                const Text(
                  'An unpublished-for-distribution or unavailable token '
                  'cannot be selected for a claim.',
                ),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed:
                        _busy || _campaignsOffset == 0
                            ? null
                            : () => _loadCampaigns(
                              _browsingToken!,
                              _campaignsOffset - _page,
                            ),
                    child: const Text('Previous campaigns'),
                  ),
                  Text('Offset $_campaignsOffset'),
                  TextButton(
                    onPressed:
                        _busy || _campaigns!.length < _page
                            ? null
                            : () => _loadCampaigns(
                              _browsingToken!,
                              _campaignsOffset + _page,
                            ),
                    child: const Text('Next campaigns'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
