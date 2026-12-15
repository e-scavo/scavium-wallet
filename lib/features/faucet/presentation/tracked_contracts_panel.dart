import 'package:scavium_wallet/features/faucet/application/faucet_owner_catalog_repository.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/assets/application/token_registry_controller.dart';
import 'package:scavium_wallet/features/assets/data/token_registry_repository_impl.dart';
import 'package:scavium_wallet/features/assets/domain/token_info.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/data/tracked_contract_repository.dart';
import 'package:scavium_wallet/features/contracts/presentation/contract_deploy_screen.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/faucet/domain/tracked_erc20_contract.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/shared/widgets/scavium_card.dart';

/// Private-to-this-installation watchlist for the selected account and chain.
/// No listed contract is asserted to be controlled by the account.
class TrackedContractsPanel extends ConsumerStatefulWidget {
  final String address;
  final ValueChanged<String> onRegisterContract;
  final ValueChanged<String> onCampaignForToken;

  const TrackedContractsPanel({
    super.key,
    required this.address,
    required this.onRegisterContract,
    required this.onCampaignForToken,
  });

  @override
  ConsumerState<TrackedContractsPanel> createState() =>
      _TrackedContractsPanelState();
}

class _TrackedContractsPanelState extends ConsumerState<TrackedContractsPanel> {
  final _addressController = TextEditingController();
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _operationNote;
  List<FaucetCatalogToken>? _ownedPublications;
  Erc20ContractInspection? _candidate;
  List<TrackedErc20Contract> _records = const [];
  List<FaucetToken>? _activeCatalog;

  @override
  void initState() {
    super.initState();
    _addressController.addListener(_onAddressChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  void _onAddressChanged() {
    if (_candidate != null &&
        !_candidate!.isForContract(_addressController.text)) {
      setState(() => _candidate = null);
    }
  }

  @override
  void dispose() {
    _addressController.removeListener(_onAddressChanged);
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) {
      return;
    }
    try {
      final records = await ref
          .read(trackedContractRepositoryProvider)
          .listFor(account: widget.address);
      if (!mounted) {
        return;
      }
      setState(() {
        _records = records;
        _activeCatalog =
            null; // Never keep a stale catalog match after changes.
        _error = null;
        _ownedPublications = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error =
                  'Cannot load the local contract list. No data was replaced.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _notify(String message) {
    if (!mounted) {
      return;
    }
    setState(() => _operationNote = message);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _inspect() async {
    if (_busy) {
      return;
    }
    if (!TokenInfo.isValidContractAddress(_addressController.text)) {
      _notify('Enter a valid ERC-20 contract address.');
      return;
    }
    setState(() {
      _busy = true;
      _candidate = null;
    });
    try {
      final observation = await ref
          .read(scaviumRpcServiceProvider)
          .inspectErc20Contract(_addressController.text.trim());
      if (!mounted) {
        return;
      }
      if (!observation.isForContract(_addressController.text)) {
        _notify('Contract address changed while inspecting. Inspect again.');
        return;
      }
      setState(() => _candidate = observation);
    } catch (_) {
      _notify(
        'Inspection failed. Verify the configured network, RPC and deployed ERC-20 contract.',
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _saveCandidate() async {
    if (_busy || _candidate == null) {
      return;
    }
    final observation = _candidate!;
    if (!observation.isForContract(_addressController.text) ||
        !observation.isFreshAt(DateTime.now().toUtc())) {
      _notify('Inspection changed or expired. Inspect again.');
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(trackedContractRepositoryProvider)
          .saveInspection(inspection: observation, account: widget.address);
      if (!mounted) {
        return;
      }
      _notify(
        'Contract saved locally for this account and SCAVIUM chain. Ownership is not verified.',
      );
      await _load();
    } catch (_) {
      _notify(
        'Could not save this contract. The previous records remain available.',
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _refreshContract(TrackedErc20Contract record) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final observation = await ref
          .read(scaviumRpcServiceProvider)
          .inspectErc20Contract(record.contractAddress);
      if (!mounted) {
        return;
      }
      if (!record.metadataMatches(observation)) {
        final accepted = await showDialog<bool>(
          context: context,
          builder:
              (context) => AlertDialog(
                title: const Text('Contract data changed'),
                content: const Text(
                  'The observed contract metadata or bytecode fingerprint differs from the saved copy. '
                  'This can indicate a contract change. Updating this local record does NOT audit code, '
                  'prove ownership or approve it in Faucet. Replace your local observation?',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Keep saved data'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Update observation'),
                  ),
                ],
              ),
        );
        if (accepted != true || !mounted) {
          return;
        }
      }
      await ref
          .read(trackedContractRepositoryProvider)
          .saveInspection(inspection: observation, account: widget.address);
      if (!mounted) {
        return;
      }
      await _load();
      _notify('Read-only observation refreshed. No Faucet permission changed.');
    } catch (_) {
      _notify('Could not re-inspect the contract. Saved data was not changed.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _importIntoAssets(TrackedErc20Contract record) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      // Always re-read chain state; a previously saved watchlist row alone is
      // not sufficient to import metadata into the user's asset registry.
      final fresh = await ref
          .read(scaviumRpcServiceProvider)
          .inspectErc20Contract(record.contractAddress);
      if (!mounted) {
        return;
      }
      final activeAccount =
          ref.read(walletControllerProvider).valueOrNull?.activeAccount.address;
      if (activeAccount == null ||
          TrackedErc20Contract.normalizeAddress(activeAccount) !=
              TrackedErc20Contract.normalizeAddress(widget.address)) {
        return; // Account changed while RPC was in flight.
      }
      if (!record.metadataMatches(fresh)) {
        _notify(
          'On-chain metadata changed. Re-inspect this contract before importing.',
        );
        return;
      }
      await ref
          .read(tokenRegistryRepositoryProvider)
          .addToken(fresh.toTokenInfo());
      ref.invalidate(tokenRegistryControllerProvider);
      _notify(
        'Verified ERC-20 imported into Wallet assets. No Faucet registration was sent.',
      );
    } catch (_) {
      _notify(
        'Import not confirmed. Check Internet/RPC connectivity and contract metadata, then retry. No Faucet registration was sent.',
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _remove(TrackedErc20Contract record) async {
    if (_busy) {
      return;
    }
    final accepted = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Remove tracked contract?'),
            content: const Text(
              'Only this account\'s local watchlist record will be removed. '
              'No on-chain contract, Wallet asset or Faucet resource is deleted.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Remove local record'),
              ),
            ],
          ),
    );
    if (accepted != true || !mounted) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(trackedContractRepositoryProvider)
          .remove(
            account: widget.address,
            contractAddress: record.contractAddress,
          );
      if (!mounted) {
        return;
      }
      await _load();
    } catch (_) {
      _notify('Unable to remove the local record.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _checkCatalog() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final catalog = await ref.read(faucetClientProvider).listTokens();
      if (!mounted) {
        return;
      }
      setState(() => _activeCatalog = catalog);
    } catch (_) {
      _notify(
        'Unable to check the currently active public Faucet claim catalog.',
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _checkOwnedPublications() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _ownedPublications = null;
    });
    try {
      final repo = ref.read(faucetOwnerCatalogRepositoryProvider);
      final all = <FaucetCatalogToken>[];
      for (var offset = 0; offset <= 10000; offset += 20) {
        if (!mounted ||
            ref
                    .read(walletControllerProvider)
                    .valueOrNull
                    ?.activeAccount
                    .address
                    .toLowerCase() !=
                widget.address.toLowerCase()) {
          return;
        }
        final page = await repo.myTokens(widget.address, offset: offset);
        all.addAll(page);
        if (page.length < 20) break;
        if (offset == 10000) throw StateError('Pagination incomplete');
      }
      if (mounted &&
          ref
                  .read(walletControllerProvider)
                  .valueOrNull
                  ?.activeAccount
                  .address
                  .toLowerCase() ==
              widget.address.toLowerCase()) {
        setState(() => _ownedPublications = all);
      }
    } catch (_) {
      _notify('Unable to verify owner publications. No resource was changed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      ScaviumCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tracked ERC-20 contracts',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Read-only local list for the selected account on chain ${AppConfig.current.chainId}. '
              'You may watch any contract: tracking, owner() and importing assets do not '
              'prove ownership, register a token or authorize Faucet campaigns.',
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed:
                  _busy
                      ? null
                      : () async {
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder:
                                (_) => ContractDeployScreen(
                                  account: widget.address,
                                  onRegisterContract: widget.onRegisterContract,
                                ),
                          ),
                        );
                        if (mounted) await _load();
                      },
              icon: const Icon(Icons.add_circle_outline),
              label: const Text('Create and deploy an ERC-20 token'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _addressController,
              enabled: !_busy,
              maxLength: 42,
              decoration: const InputDecoration(
                labelText: 'Deployed ERC-20 address',
                border: OutlineInputBorder(),
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: _busy ? null : _inspect,
                  child: Text(_busy ? 'Checking…' : 'Inspect on-chain'),
                ),
                if (_candidate != null)
                  FilledButton(
                    onPressed: _busy ? null : _saveCandidate,
                    child: const Text('Save to my contracts'),
                  ),
              ],
            ),
            if (_candidate != null) ...[
              const SizedBox(height: 12),
              SelectableText(
                '${_candidate!.name} (${_candidate!.symbol}) · ${_candidate!.decimals} decimals\n'
                'Block ${_candidate!.blockNumber} · Code SHA-256: ${_candidate!.codeSha256 ?? 'unavailable'}\n'
                'owner() hint: ${_candidate!.declaredOwner ?? 'not available'}',
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (_operationNote != null) ...[
        Text(_operationNote!),
        const SizedBox(height: 8),
      ],
      Row(
        children: [
          Expanded(
            child: Text(
              'Saved contracts (${_records.length})',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          TextButton(
            onPressed: _busy ? null : _checkCatalog,
            child: const Text('Check public catalog'),
          ),
        ],
      ),
      OutlinedButton(
        onPressed: _busy ? null : _checkOwnedPublications,
        child: const Text('Check my Faucet publications'),
      ),
      if (_loading)
        const Center(child: CircularProgressIndicator())
      else if (_error != null)
        Text(_error!)
      else if (_records.isEmpty)
        const Text(
          'No ERC-20 contracts tracked for this account on this network.',
        )
      else
        ..._records.map((record) {
          final catalogToken = record.matchingActiveCatalogToken(
            _activeCatalog ?? const <FaucetToken>[],
          );
          final owned =
              (_ownedPublications ?? const <FaucetCatalogToken>[])
                  .where(
                    (t) =>
                        t.type == 'erc20' &&
                        t.address.toLowerCase() ==
                            record.contractAddress.toLowerCase() &&
                        t.decimals == record.decimals,
                  )
                  .toList();
          final publication = owned.length == 1 ? owned.single : null;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ScaviumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${record.name} (${record.symbol})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  SelectableText(record.contractAddress),
                  Text(
                    '${record.decimals} decimals · inspected ${record.inspectedAtUtc.toIso8601String()}',
                  ),
                  Text(
                    'owner() hint: ${record.declaredOwner ?? 'unavailable'} · not authoritative',
                  ),
                  if (record.codeSha256 != null)
                    SelectableText(
                      'Runtime code SHA-256: ${record.codeSha256}',
                    ),
                  if (_activeCatalog != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      catalogToken == null
                          ? 'Not in active public claim catalog (provisional listings are separate).'
                          : 'Active Faucet claim token: ${catalogToken.id}. Not proof of curatorship.',
                    ),
                  ],
                  if (publication != null)
                    Text(
                      'Owner token: ${publication.id} • ${publication.curationStatus} • Distribution: ${publication.distributionEnabled}',
                    ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed:
                            _busy ? null : () => _refreshContract(record),
                        child: const Text('Re-inspect'),
                      ),
                      OutlinedButton(
                        onPressed:
                            _busy ? null : () => _importIntoAssets(record),
                        child: const Text('Add to Wallet assets'),
                      ),
                      if (publication == null && catalogToken == null)
                        OutlinedButton(
                          onPressed:
                              _busy
                                  ? null
                                  : () => widget.onRegisterContract(
                                    record.contractAddress,
                                  ),
                          child: const Text('Register with Faucet'),
                        ),
                      if (catalogToken != null ||
                          publication?.ownerLifecycle?.can(
                                'can_create_draft',
                              ) ==
                              true)
                        OutlinedButton(
                          onPressed:
                              _busy
                                  ? null
                                  : () => widget.onCampaignForToken(
                                    publication?.id ?? catalogToken!.id,
                                  ),
                          child: const Text('Prepare campaign'),
                        ),
                      TextButton(
                        onPressed: _busy ? null : () => _remove(record),
                        child: const Text('Remove tracking'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
    ],
  );
}
