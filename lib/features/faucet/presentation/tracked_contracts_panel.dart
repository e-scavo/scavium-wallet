import 'faucet_asset_import.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_catalog_repository.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/assets/domain/token_info.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/data/tracked_contract_repository.dart';
import 'package:scavium_wallet/features/contracts/presentation/contract_deploy_screen.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/faucet/domain/tracked_erc20_contract.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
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
  Erc20ContractInspection? _publicationInspection;
  String? _publicationId;
  (int, int)? _publicationRevision;
  int _scopeEpoch = 0;

  bool _currentScope((int, int) revision) {
    if (!mounted || ref.read(appLockStateControllerProvider)) return false;
    final profile = ref.read(walletControllerProvider);
    return (_lockRevision == revision) &&
        !profile.isLoading &&
        !profile.hasError &&
        profile.asData?.value?.activeAccount.address.toLowerCase() ==
            widget.address.toLowerCase();
  }

  (int, int) get _lockRevision => (
    ref.read(appLockStateControllerProvider.notifier).lockRevision,
    _scopeEpoch,
  );

  void _clearPublicationInspection() {
    _publicationInspection = null;
    _publicationId = null;
    _publicationRevision = null;
  }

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

  Future<void> _load({bool keepOwnerPublications = false}) async {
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
        if (!keepOwnerPublications) _ownedPublications = null;
        _clearPublicationInspection();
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
    if (_busy || !_currentScope(_lockRevision)) return;
    final revision = _lockRevision;
    setState(() {
      _busy = true;
      _ownedPublications = null;
      _operationNote = null;
      _clearPublicationInspection();
    });
    try {
      final repo = ref.read(faucetOwnerCatalogRepositoryProvider);
      final all = <FaucetCatalogToken>[];
      final ids = <String>{};
      for (var offset = 0; offset <= 10000; offset += 20) {
        if (!_currentScope(revision)) return;
        final page = await repo.myTokens(widget.address, offset: offset);
        if (!_currentScope(revision)) return;
        if (page.length > 20 || page.any((token) => !ids.add(token.id))) {
          throw StateError('Inconsistent owner pagination');
        }
        all.addAll(page);
        if (page.length < 20) break;
        if (offset == 10000) throw StateError('Pagination incomplete');
      }
      if (_currentScope(revision)) {
        setState(() => _ownedPublications = all);
      }
    } catch (_) {
      if (_currentScope(revision)) {
        _notify(
          'Unable to verify owner publications. No resource was changed.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _trackedHere(FaucetCatalogToken token) => _records.any(
    (record) =>
        record.contractAddress.toLowerCase() == token.address.toLowerCase(),
  );

  bool _matchesPublication(
    FaucetCatalogToken token,
    Erc20ContractInspection inspection,
  ) =>
      inspection.chainId == AppConfig.current.chainId &&
      inspection.isFreshAt(DateTime.now().toUtc()) &&
      inspection.matchesMetadata(
        contract: token.address,
        tokenName: token.name,
        tokenSymbol: token.symbol,
        tokenDecimals: token.decimals,
      );

  Future<void> _inspectPublication(FaucetCatalogToken token) async {
    final revision = _lockRevision;
    if (_busy ||
        _error != null ||
        _trackedHere(token) ||
        !_currentScope(revision)) {
      return;
    }
    setState(() {
      _busy = true;
      _operationNote = null;
      _clearPublicationInspection();
    });
    try {
      final inspection = await ref
          .read(scaviumRpcServiceProvider)
          .inspectErc20Contract(token.address);
      if (!_currentScope(revision)) return;
      if (!_matchesPublication(token, inspection)) {
        _notify(
          'On-chain metadata differs from the Faucet record or is stale. No contract saved. Inspect manually if needed.',
        );
        return;
      }
      setState(() {
        _publicationInspection = inspection;
        _publicationId = token.id;
        _publicationRevision = revision;
      });
    } catch (_) {
      if (_currentScope(revision)) {
        _notify(
          'Unable to inspect this published contract. Nothing was saved.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _savePublication(FaucetCatalogToken token) async {
    final inspection = _publicationInspection;
    final revision = _publicationRevision;
    if (_busy ||
        _error != null ||
        inspection == null ||
        revision == null ||
        _publicationId != token.id ||
        !_currentScope(revision)) {
      return;
    }
    if (!_matchesPublication(token, inspection)) {
      setState(_clearPublicationInspection);
      _notify('Inspection expired or changed. Inspect again before saving.');
      return;
    }
    setState(() => _busy = true);
    try {
      final repo = ref.read(trackedContractRepositoryProvider);
      final saved = await repo.saveIfAbsent(
        inspection: inspection,
        account: widget.address,
      );
      final persisted = await repo.listFor(account: widget.address);
      if (!_currentScope(revision)) return;
      if (!persisted.any(
        (record) =>
            record.contractAddress.toLowerCase() ==
                token.address.toLowerCase() &&
            (!saved || record.metadataMatches(inspection)),
      )) {
        throw StateError('Saved contract could not be verified');
      }
      await _load(keepOwnerPublications: true);
      if (_currentScope(revision)) {
        _notify(
          saved
              ? 'Verified contract saved locally. No Faucet resource changed.'
              : 'Contract already tracked here. Existing observation preserved.',
        );
      }
    } catch (_) {
      if (_currentScope(revision)) {
        _notify('Local save not confirmed. No Faucet resource changed.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _ownerPublicationList(BuildContext context) {
    final tokens =
        _ownedPublications?.where((token) => token.type == 'erc20').toList();
    if (tokens == null) return const SizedBox.shrink();
    return ScaviumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'My Faucet ERC-20 records (${tokens.length})',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'Signed Faucet results, independent of this device’s local watchlist. Publication and distribution are separate; an on-chain inspection does not prove authority.',
          ),
          if (tokens.isEmpty)
            const Text('No ERC-20 records returned for this owner.'),
          for (final token in tokens) ...[
            const Divider(),
            Text('${token.name} (${token.symbol}) • ${token.id}'),
            SelectableText(token.address),
            Text(
              'Published: ${token.published} • ${token.curationStatus} • Distribution: ${token.distributionEnabled}',
            ),
            Text(
              _error != null
                  ? 'Local watchlist unavailable'
                  : _trackedHere(token)
                  ? 'Tracked on this device'
                  : 'Not tracked on this device',
            ),
            if (!_trackedHere(token) && _error == null)
              OutlinedButton(
                onPressed: _busy ? null : () => _inspectPublication(token),
                child: const Text('Inspect published contract'),
              ),
            if (_publicationId == token.id &&
                _publicationInspection != null &&
                !_trackedHere(token)) ...[
              Text(
                'On-chain review: ${_publicationInspection!.name} (${_publicationInspection!.symbol}) • ${_publicationInspection!.decimals} decimals • Block ${_publicationInspection!.blockNumber}',
              ),
              Text(
                faucetOwnerHint(
                  _publicationInspection!.declaredOwner,
                  widget.address,
                ),
              ),
              FilledButton(
                onPressed: _busy ? null : () => _savePublication(token),
                child: const Text('Save verified contract locally'),
              ),
            ],
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locked = ref.watch(appLockStateControllerProvider);
    final profile = ref.watch(walletControllerProvider);
    ref.listen(appLockStateControllerProvider, (previous, next) {
      if (previous != next) {
        _scopeEpoch++;
        _ownedPublications = null;
        _clearPublicationInspection();
        _operationNote = null;
      }
    });
    ref.listen(walletControllerProvider, (previous, next) {
      if (next.isLoading ||
          next.hasError ||
          previous?.asData?.value?.activeAccount.address !=
              next.asData?.value?.activeAccount.address) {
        _scopeEpoch++;
        _ownedPublications = null;
        _clearPublicationInspection();
        _operationNote = null;
      }
    });
    if (locked ||
        profile.isLoading ||
        profile.hasError ||
        profile.asData?.value?.activeAccount.address.toLowerCase() !=
            widget.address.toLowerCase()) {
      return const Center(child: Text('Unlock and select a wallet account.'));
    }
    return ListView(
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
                'Saved contracts are local to this device/browser and account on chain ${AppConfig.current.chainId}. '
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
                                    onRegisterContract:
                                        widget.onRegisterContract,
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
                  '${faucetOwnerHint(_candidate!.declaredOwner, widget.address)}',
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
        _ownerPublicationList(context),
        const SizedBox(height: 8),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_error != null)
          Text(_error!)
        else if (_records.isEmpty)
          const Text(
            'No ERC-20 contracts saved on this device for this account and network. Check my Faucet publications to find registered tokens; private watchlists are not synchronized.',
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
            final knownAddress =
                (_ownedPublications ?? const <FaucetCatalogToken>[]).any(
                  (t) =>
                      t.type == 'erc20' &&
                      t.address.toLowerCase() ==
                          record.contractAddress.toLowerCase(),
                );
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

                    Text(
                      '${record.decimals} decimals · inspected ${record.inspectedAtUtc.toIso8601String()}',
                    ),
                    Text(faucetOwnerHint(record.declaredOwner, widget.address)),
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
                    FaucetAssetImport(
                      key: ValueKey('tracked-import-${record.contractAddress}'),
                      account: widget.address,
                      contract: record.contractAddress,
                      type: 'erc20',
                      symbol: record.symbol,
                      decimals: record.decimals,
                      expectedName: record.name,
                      expectedCodeSha256: record.codeSha256,
                      enabled: !_busy,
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
                        if (_ownedPublications != null &&
                            publication == null &&
                            catalogToken == null &&
                            !knownAddress)
                          OutlinedButton(
                            onPressed:
                                _busy
                                    ? null
                                    : () => widget.onRegisterContract(
                                      record.contractAddress,
                                    ),
                            child: const Text('Register with Faucet'),
                          ),
                        if (_ownedPublications == null && catalogToken == null)
                          const Text(
                            'Check my Faucet publications before registering.',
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
}
