import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_catalog_repository.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_catalog.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_mutation.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';

class FaucetMyTokensPanel extends ConsumerStatefulWidget {
  final String owner;
  const FaucetMyTokensPanel({super.key, required this.owner});
  @override
  ConsumerState<FaucetMyTokensPanel> createState() =>
      _FaucetMyTokensPanelState();
}

class _FaucetMyTokensPanelState extends ConsumerState<FaucetMyTokensPanel> {
  List<FaucetCatalogToken>? _tokens;
  List<FaucetOwnerRegistrationEntry>? _registrations;
  int _tokensOffset = 0, _registrationsOffset = 0;
  bool _busy = false;
  String? _note;
  static const _page = 20;

  void _requireCurrent() {
    final address =
        ref.read(walletControllerProvider).asData?.value?.activeAccount.address;
    if (!mounted ||
        ref.read(appLockStateControllerProvider) ||
        address?.toLowerCase() != widget.owner.toLowerCase()) {
      throw const FaucetException('Active owner changed or Wallet locked');
    }
  }

  Future<void> _loadTokens(int offset) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      _requireCurrent();
      final rows = await ref
          .read(faucetOwnerCatalogRepositoryProvider)
          .myTokens(widget.owner, offset: offset);
      _requireCurrent();
      if (mounted) {
        setState(() {
          _tokens = rows;
          _tokensOffset = offset;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _note = 'Owner token list unavailable. No resource was changed.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadRegistrations(int offset) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      _requireCurrent();
      final rows = await ref
          .read(faucetOwnerCatalogRepositoryProvider)
          .myRegistrations(widget.owner, offset: offset);
      _requireCurrent();
      if (mounted) {
        setState(() {
          _registrations = rows;
          _registrationsOffset = offset;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _note =
                  'Owner registration list unavailable. No resource was changed.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(FaucetCatalogToken token) async {
    if (_busy || ref.read(appLockStateControllerProvider)) return;
    final desc = TextEditingController(text: token.description);
    final site = TextEditingController(text: token.website);
    bool published = token.published;
    try {
      final consent = await showDialog<bool>(
        context: context,
        builder:
            (context) => StatefulBuilder(
              builder:
                  (context, update) => AlertDialog(
                    title: Text('Edit ${token.id} metadata'),
                    content: SizedBox(
                      width: 440,
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Publication does not authorize distribution '
                              'or administrative curation.',
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: desc,
                              maxLength: 2000,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Description',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: site,
                              maxLength: 512,
                              decoration: const InputDecoration(
                                labelText: 'HTTPS website (optional)',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 12),
                            CheckboxListTile(
                              value: published,
                              title: const Text('Published'),
                              subtitle: const Text(
                                'Visible in public discovery; '
                                'independent of payment authorization.',
                              ),
                              onChanged:
                                  token.curationStatus == 'suspended'
                                      ? null
                                      : (v) =>
                                          update(() => published = v ?? false),
                            ),
                            if (token.distributionEnabled && !published)
                              const Text(
                                'Disable token distribution through the '
                                'verified Faucet flow before unpublishing.',
                              ),
                          ],
                        ),
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed:
                            token.distributionEnabled && !published
                                ? null
                                : () => Navigator.pop(context, true),
                        child: const Text('Review and save'),
                      ),
                    ],
                  ),
            ),
      );
      if (consent != true || !mounted) return;
      late final FaucetOwnerMutationIntent request;
      try {
        _requireCurrent();
        request = FaucetOwnerMutationIntent.token(
          baseUrl: AppConfig.current.faucetBaseUrl,
          owner: widget.owner,
          chain: AppConfig.current.chainId,
          tokenId: token.id,
          description: desc.text,
          website: site.text.trim(),
          published: published == token.published ? null : published,
        );
      } catch (_) {
        if (mounted) {
          setState(
            () =>
                _note =
                    'Invalid metadata or the active account changed. '
                    'Nothing was submitted.',
          );
        }
        return;
      }
      setState(() => _busy = true);
      try {
        final response = await ref
            .read(faucetOwnerCatalogRepositoryProvider)
            .submit(request, assertCurrent: _requireCurrent);
        _requireCurrent();
        if (mounted) {
          setState(
            () =>
                _note =
                    response.replayed
                        ? 'Original token update acknowledged again. Reload tokens.'
                        : 'Token metadata update acknowledged. Reload tokens.',
          );
        }
      } catch (_) {
        if (mounted) {
          setState(
            () =>
                _note =
                    'Outcome uncertain or rejected. '
                    'Inspect the saved owner mutation before another edit.',
          );
        }
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    } finally {
      // Controllers are owned by this dialog, not the underlying state.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      desc.dispose();
      site.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text(
        'My published and registered tokens',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      const Text(
        'Owner-scoped records. Provisional, curated, suspended, '
        'legacy and configured are distinct statuses. '
        'Published does not mean distribution-enabled.',
      ),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: _busy ? null : () => _loadTokens(0),
        child: const Text('Load my tokens'),
      ),
      if (_busy) const LinearProgressIndicator(),
      if (_note != null) Text(_note!),
      if (_tokens != null) ...[
        if (_tokens!.isEmpty) const Text('No owned tokens on this page.'),
        for (final token in _tokens!)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${token.symbol} • ${token.id}'),
                  Text(
                    'Publication: ${token.published} • '
                    'Curated state: ${token.curationStatus} • '
                    'Distribution: ${token.distributionEnabled}',
                  ),
                  if (token.description.isNotEmpty) Text(token.description),
                  if (token.website.isNotEmpty) SelectableText(token.website),
                  TextButton(
                    onPressed:
                        _busy || token.curationStatus == 'configured'
                            ? null
                            : () => _edit(token),
                    child: const Text('Edit description / site / visibility'),
                  ),
                ],
              ),
            ),
          ),
        Wrap(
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
      const Divider(),
      OutlinedButton(
        onPressed: _busy ? null : () => _loadRegistrations(0),
        child: const Text('Load my registrations'),
      ),
      if (_registrations != null) ...[
        if (_registrations!.isEmpty)
          const Text('No registrations on this page.'),
        for (final registration in _registrations!)
          ListTile(
            title: Text('${registration.symbol} • ${registration.tokenId}'),
            subtitle: Text(
              'Status: ${registration.status}'
              '${registration.reason.isEmpty ? '' : ' • ${registration.reason}'}',
            ),
          ),
        Wrap(
          children: [
            TextButton(
              onPressed:
                  _busy || _registrationsOffset == 0
                      ? null
                      : () => _loadRegistrations(_registrationsOffset - _page),
              child: const Text('Previous registrations'),
            ),
            Text('Offset $_registrationsOffset'),
            TextButton(
              onPressed:
                  _busy || _registrations!.length < _page
                      ? null
                      : () => _loadRegistrations(_registrationsOffset + _page),
              child: const Text('Next registrations'),
            ),
          ],
        ),
      ],
    ],
  );
}
