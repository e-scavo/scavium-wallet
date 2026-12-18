import 'package:scavium_wallet/features/faucet/domain/faucet_intent_6572.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_intent_service_6572.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_intent_ui_6572.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/assets/application/token_registry_controller.dart';
import 'package:scavium_wallet/features/assets/data/token_registry_repository_impl.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_repository.dart';
import 'package:scavium_wallet/features/faucet/application/owner_registration_recorder.dart';
import 'package:scavium_wallet/features/faucet/data/owner_registration_journal.dart';
import 'package:scavium_wallet/features/faucet/presentation/owner_registration_history_panel.dart';
import 'package:scavium_wallet/features/faucet/presentation/campaign_funding_panel.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_diagnostic.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_catalog.dart';
import 'package:scavium_wallet/features/faucet/data/tracked_contract_repository.dart';
import 'package:scavium_wallet/features/faucet/presentation/tracked_contracts_panel.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_my_tokens_panel.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_owner_campaign_tools.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_owner_mutation_status_panel.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/shared/widgets/scavium_card.dart';
import 'package:scavium_wallet/shared/widgets/scavium_scaffold.dart';

// Single source of truth for the owner tab count and labels. Keep the
// TabBarView children in the same order; widget regressions check both.
const _ownerTabs = <Tab>[
  Tab(text: 'Register ERC-20'),
  Tab(text: 'My campaigns'),
  Tab(text: 'My contracts'),
  Tab(text: 'My tokens'),
];
// Session-only tab restoration. No account data, keys or proof is persisted.
final faucetOwnerTabIndexProvider = StateProvider<int>((ref) => 0);

/// Keep the selected owner tab when a PIN redirect recreates this route.
/// A swipe and a programmatic tab selection both update this same memory.
class _OwnerTabMemory extends ConsumerStatefulWidget {
  const _OwnerTabMemory({required this.child});
  final Widget child;

  @override
  ConsumerState<_OwnerTabMemory> createState() => _OwnerTabMemoryState();
}

class _OwnerTabMemoryState extends ConsumerState<_OwnerTabMemory> {
  TabController? _tabs;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = DefaultTabController.of(context);
    if (!identical(next, _tabs)) {
      _tabs?.removeListener(_remember);
      _tabs = next;
      _tabs!.addListener(_remember);
    }
  }

  void _remember() {
    final tab = _tabs?.index;
    if (tab != null && tab >= 0 && tab < _ownerTabs.length) {
      ref.read(faucetOwnerTabIndexProvider.notifier).state = tab;
    }
  }

  @override
  void dispose() {
    _tabs?.removeListener(_remember);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// Owner self-service, never an alternate admin frontend. Nothing here assumes
// the wallet can approve, activate, or control arbitrary Faucet resources.
class FaucetOwnerScreen extends ConsumerStatefulWidget {
  const FaucetOwnerScreen({super.key});

  @override
  ConsumerState<FaucetOwnerScreen> createState() => _FaucetOwnerScreenState();
}

class _FaucetOwnerScreenState extends ConsumerState<FaucetOwnerScreen> {
  String? _seedAccount;
  String? _seedTokenId;
  String? _seedContractAddress;
  String? _seedContractAccount;
  int _contractSeedGeneration = 0;
  int _campaignSeedGeneration = 0;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(walletControllerProvider);
    final locked = ref.watch(appLockStateControllerProvider);
    final address =
        locked || profile.isLoading || profile.hasError
            ? null
            : profile.asData?.value?.activeAccount.address;
    return ScaviumScaffold(
      maxContentWidth: 1120,
      appBar: AppBar(title: const Text('My Faucet resources')),
      child:
          address == null
              ? const Center(child: Text('Unlock and select a wallet account.'))
              : DefaultTabController(
                length: _ownerTabs.length,
                initialIndex: ref
                    .read(faucetOwnerTabIndexProvider)
                    .clamp(0, _ownerTabs.length - 1),
                child: _OwnerTabMemory(
                  child: Builder(
                    builder:
                        (tabsContext) => LayoutBuilder(
                          builder:
                              (context, constraints) => Column(
                                children: [
                                  // Keep the tab bar and tab content available when the
                                  // desktop window is shortened. The owner journal
                                  // remains accessible by scrolling this header.
                                  SizedBox(
                                    height: (constraints.maxHeight * 0.28)
                                        .clamp(32.0, 192.0),
                                    child: SingleChildScrollView(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Padding(
                                            padding: const EdgeInsets.all(12),
                                            child: SelectableText(
                                              'Owner: $address',
                                            ),
                                          ),
                                          FaucetOwnerMutationStatusPanel(
                                            key: ValueKey(
                                              'owner-mutation-$address',
                                            ),
                                            owner: address,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const TabBar(
                                    isScrollable: true,
                                    tabs: _ownerTabs,
                                  ),
                                  Expanded(
                                    child: TabBarView(
                                      children: [
                                        _RegisterTokenPanel(
                                          key: ValueKey(
                                            'token-$address-$_contractSeedGeneration',
                                          ),
                                          address: address,
                                          initialContractAddress:
                                              _seedContractAccount == address
                                                  ? _seedContractAddress
                                                  : null,
                                          onCampaignForToken: (id) {
                                            setState(() {
                                              _seedAccount = address;
                                              _seedTokenId = id;
                                              _campaignSeedGeneration++;
                                            });
                                            DefaultTabController.of(
                                              tabsContext,
                                            ).animateTo(1);
                                          },
                                        ),
                                        _OwnerCampaignPanel(
                                          key: ValueKey(
                                            'campaign-$address-$_campaignSeedGeneration',
                                          ),
                                          address: address,
                                          initialTokenId:
                                              _seedAccount == address
                                                  ? _seedTokenId
                                                  : null,
                                        ),
                                        TrackedContractsPanel(
                                          key: ValueKey('tracked-$address'),
                                          address: address,
                                          onRegisterContract: (
                                            contractAddress,
                                          ) {
                                            setState(() {
                                              _seedContractAccount = address;
                                              _seedContractAddress =
                                                  contractAddress;
                                              _contractSeedGeneration++;
                                            });
                                            DefaultTabController.of(
                                              tabsContext,
                                            ).animateTo(0);
                                          },
                                          onCampaignForToken: (id) {
                                            setState(() {
                                              _seedAccount = address;
                                              _seedTokenId = id;
                                              _campaignSeedGeneration++;
                                            });
                                            DefaultTabController.of(
                                              tabsContext,
                                            ).animateTo(1);
                                          },
                                        ),
                                        FaucetMyTokensPanel(
                                          key: ValueKey('my-tokens-$address'),
                                          owner: address,
                                          onCampaignForToken: (id) {
                                            setState(() {
                                              _seedAccount = address;
                                              _seedTokenId = id;
                                              _campaignSeedGeneration++;
                                            });
                                            DefaultTabController.of(
                                              tabsContext,
                                            ).animateTo(1);
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                        ),
                  ),
                ),
              ),
    );
  }
}

String _ownerActionMessage(Object error) {
  if (error is FaucetException) {
    if (error.message ==
        'Contract inspection is missing, expired or no longer matches') {
      return 'Contract inspection expired or changed. Inspect again before signing.';
    }
    final reason = error.details['reason'];
    if (reason == 'reserved_token_id' || reason == 'token_already_exists') {
      return 'That token ID is already registered or reserved.';
    }
    if (reason == 'token_registration_pending') {
      return 'This token registration is already awaiting review.';
    }
    if (reason == 'invalid_token_registration') {
      return 'Check the deployed ERC-20 address and token metadata.';
    }
    switch (error.code) {
      case 'invalid_wallet_proof':
        return 'Faucet rejected the owner proof. Check the active account.';
      case 'reserved_token_id':
        return 'That token ID is reserved by the Faucet.';
      case 'invalid_token_registration':
        return 'Check the ERC-20 contract address and token metadata.';
      case 'campaign_version_conflict':
      case 'campaign_update_conflict':
        return 'Campaign changed. Reload your campaigns before editing.';
      case 'owner_campaigns_unavailable':
      case 'token_registration_unavailable':
        return 'This Faucet owner operation is currently unavailable.';
    }
  }
  return faucetUserMessage(error);
}

String _registrationStatusMessage(FaucetOwnerTokenRegistration result) {
  switch (result.status.trim().toLowerCase()) {
    case 'approved':
      return 'Registration approved. Check the public catalog separately; '
          'approval does not guarantee token activation or curation.';
    case 'pending':
      return 'Registration received and awaiting Faucet review.';
    case 'rejected':
      return 'Faucet rejected the registration. Review the returned status.';
    default:
      return 'Registration received. Verify its status before assuming publication.';
  }
}

class _RegisterTokenPanel extends ConsumerStatefulWidget {
  final String address;
  final ValueChanged<String> onCampaignForToken;
  final String? initialContractAddress;
  const _RegisterTokenPanel({
    super.key,
    required this.address,
    required this.onCampaignForToken,
    this.initialContractAddress,
  });

  @override
  ConsumerState<_RegisterTokenPanel> createState() =>
      _RegisterTokenPanelState();
}

class _RegisterTokenPanelState extends ConsumerState<_RegisterTokenPanel> {
  final _key = GlobalKey<FormState>();
  final _id = TextEditingController();
  final _symbol = TextEditingController();
  final _name = TextEditingController();
  final _contract = TextEditingController();
  final _decimals = TextEditingController(text: '18');
  final _amount = TextEditingController();
  final _budget = TextEditingController();
  FaucetOwnerTokenRegistration? _last;
  String? _lastSubmittedContract;
  FaucetCatalogToken? _catalogEntry;
  bool _catalogChecked = false;
  bool _checkingCatalog = false;
  bool _busy = false;
  bool _inspecting = false;
  bool _importing = false;
  int _historyVersion = 0;
  Erc20ContractInspection? _inspection;
  String? _inspectionError;

  @override
  void initState() {
    super.initState();
    _contract.text = widget.initialContractAddress ?? '';
    _contract.addListener(_onContractChanged);
  }

  void _onContractChanged() {
    final inspection = _inspection;
    if ((inspection != null && !inspection.isForContract(_contract.text)) ||
        _inspectionError != null) {
      setState(() {
        _inspection = null;
        _inspectionError = null;
      });
    }
  }

  bool get _hasCurrentInspection {
    final inspected = _inspection;
    final decimals = int.tryParse(_decimals.text.trim());
    return inspected != null &&
        inspected.chainId == AppConfig.current.chainId &&
        inspected.isFreshAt(DateTime.now().toUtc()) &&
        decimals != null &&
        inspected.matchesMetadata(
          contract: _contract.text,
          tokenName: _name.text,
          tokenSymbol: _symbol.text,
          tokenDecimals: decimals,
        );
  }

  /// Read-only contract inspection; never requests a wallet signature or
  /// sends a transaction. Metadata must be genuinely returned by the chain.
  Future<void> _inspect() async {
    if (_busy || _inspecting || _importing || _checkingCatalog) {
      return;
    }
    final address = _contract.text.trim();
    if (!validOwnerAddress(address)) {
      setState(
        () => _inspectionError = 'Enter a valid deployed ERC-20 address.',
      );
      return;
    }
    setState(() {
      _inspecting = true;
      _inspection = null;
      _inspectionError = null;
    });
    try {
      final inspected = await ref
          .read(scaviumRpcServiceProvider)
          .inspectErc20Contract(address);
      if (!mounted || !inspected.isForContract(_contract.text)) {
        return;
      }
      setState(() {
        _inspection = inspected;
        _name.text = inspected.name;
        _symbol.text = inspected.symbol;
        _decimals.text = inspected.decimals.toString();
      });
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _inspectionError =
                  'Unable to verify an ERC-20 on the configured SCAVIUM chain. '
                  'Check its contract address, RPC, network and metadata.',
        );
      }
    } finally {
      if (mounted) setState(() => _inspecting = false);
    }
  }

  Future<void> _trackInspected() async {
    final inspected = _inspection;
    if (_busy ||
        _inspecting ||
        _importing ||
        !_hasCurrentInspection ||
        inspected == null) {
      return;
    }
    setState(() => _importing = true);
    try {
      await ref
          .read(trackedContractRepositoryProvider)
          .saveInspection(inspection: inspected, account: widget.address);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Contract saved in My contracts for this account. This is not proof of ownership.',
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not save the contract to the local watchlist.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _importIntoWallet() async {
    final inspected = _inspection;
    if (_busy ||
        _inspecting ||
        _importing ||
        !_hasCurrentInspection ||
        inspected == null) {
      return;
    }
    setState(() => _importing = true);
    try {
      // Reuse the already strictly verified chain metadata. No extra sign,
      // network write or unsafe placeholder-metadata fallback is involved.
      await ref
          .read(tokenRegistryRepositoryProvider)
          .addToken(inspected.toTokenInfo());
      ref.invalidate(tokenRegistryControllerProvider);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ERC-20 added to this Wallet token list.'),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the token locally.')),
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  void dispose() {
    _contract.removeListener(_onContractChanged);
    for (final controller in [
      _id,
      _symbol,
      _name,
      _contract,
      _decimals,
      _amount,
      _budget,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || _inspecting || _importing || _checkingCatalog) {
      return;
    }
    if (!_key.currentState!.validate()) {
      return;
    }
    if (!_hasCurrentInspection) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Inspect this contract on-chain first. Its name, symbol and decimals '
            'must match the inspected values before signing.',
          ),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    String? submittedContract;
    try {
      // Capture the exact submitted contract before async signing/network work.
      // Users can edit the form while the request is in flight.
      final request = FaucetOwnerTokenRegistrationRequest(
        ownerAddress: widget.address,
        tokenId: _id.text.trim(),
        symbol: _symbol.text.trim(),
        name: _name.text.trim(),
        contractAddress: _contract.text.trim(),
        decimals: int.parse(_decimals.text.trim()),
        claimAmountWei: _amount.text.trim(),
        dailyBudgetWei: _budget.text.trim(),
      );
      submittedContract = request.contractAddress;
      final inspected = _inspection;
      if (inspected == null) return;
      // Avoid accidental duplicate owner submissions. An explicit repeat is
      // possible, but we never replay a signed request automatically.
      final earlier = await ref
          .read(ownerRegistrationJournalProvider)
          .listFor(account: widget.address);
      if (!mounted) return;
      if (earlier.any(
        (row) => row.tokenId == request.tokenId && row.needsReview,
      )) {
        final retry = await showDialog<bool>(
          context: context,
          builder:
              (context) => AlertDialog(
                title: const Text('Previous registration attempt'),
                content: const Text(
                  'A request for this token ID may already be '
                  'at Faucet. Check its status before sending another signed '
                  'request. Submit again only if you explicitly intend to.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Submit again'),
                  ),
                ],
              ),
        );
        if (!mounted || retry != true) return;
      }
      final result = await ref
          .read(ownerRegistrationRecorderProvider)
          .registerInspectedToken(request, inspected);
      if (!mounted) {
        return;
      }
      setState(() {
        _last = result;
        _lastSubmittedContract = request.contractAddress;
        _catalogEntry = null;
        _catalogChecked = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_registrationStatusMessage(result))),
      );
    } catch (error) {
      if (mounted) {
        if (error is OwnerRegistrationReceiptWriteFailure) {
          setState(() {
            _last = error.response;
            _lastSubmittedContract = submittedContract;
            _catalogEntry = null;
            _catalogChecked = false;
          });
        }
        final message =
            error is OwnerRegistrationReceiptWriteFailure
                ? 'Faucet replied, but the local receipt could not be saved. '
                    'Keep the request ID shown and do not resubmit automatically.'
                : 'Unable to confirm registration. If the HTTP operation was started, '
                    'the outcome may be uncertain. Check local history and Faucet '
                    'before submitting again. ${_ownerActionMessage(error)}';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _historyVersion++;
        });
      }
    }
  }

  Future<void> _checkPublicCatalog() async {
    final receipt = _last;
    final submittedContract = _lastSubmittedContract;
    if (_checkingCatalog ||
        _busy ||
        receipt == null ||
        submittedContract == null) {
      return;
    }
    setState(() => _checkingCatalog = true);
    try {
      // Faucet 6569 published catalog includes provisional tokens that are
      // NOT distribution-enabled; never conflate registration and curation.
      final api = ref.read(faucetClientProvider);
      FaucetCatalogToken? matched;
      for (var offset = 0; offset <= 1000000; offset += 100) {
        final page = await api.catalogTokens(limit: 100, offset: offset);
        if (!mounted) return;
        for (final token in page) {
          if (token.id == receipt.tokenId &&
              token.type == 'erc20' &&
              token.address.toLowerCase() == submittedContract.toLowerCase()) {
            matched = token;
            break;
          }
        }
        if (matched != null || page.length < 100) break;
      }
      if (!mounted) return;
      setState(() {
        _catalogChecked = true;
        _catalogEntry = matched;
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_ownerActionMessage(error))));
      }
    } finally {
      if (mounted) setState(() => _checkingCatalog = false);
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
              'Register ERC-20 with Faucet',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'Inspect a deployed ERC-20 on the configured SCAVIUM network '
              'before signing. On-chain name, symbol and decimals are loaded '
              'automatically; the owner() hint is not authoritative. Faucet '
              'independently validates owner rights and may hold registrations '
              'for review. Approval does not guarantee public distribution or curation.',
            ),
            const SizedBox(height: 12),
            Form(
              key: _key,
              child: Column(
                children: [
                  _ownerField(
                    _id,
                    'Token ID',
                    maxLength: 96,
                    validator:
                        (v) =>
                            validOwnerResourceId(v ?? '')
                                ? null
                                : 'Use letters, numbers, dot, _ or -.',
                  ),
                  _ownerField(
                    _symbol,
                    'Symbol',
                    readOnly: true,
                    maxLength: 32,
                    validator:
                        (v) => (v ?? '').trim().isNotEmpty ? null : 'Required',
                  ),
                  _ownerField(
                    _name,
                    'Name',
                    readOnly: true,
                    maxLength: 128,
                    validator:
                        (v) => (v ?? '').trim().isNotEmpty ? null : 'Required',
                  ),
                  _ownerField(
                    _contract,
                    'Deployed ERC-20 contract address',
                    maxLength: 42,
                    validator:
                        (v) =>
                            validOwnerAddress(v ?? '')
                                ? null
                                : 'Enter a valid non-zero 0x address',
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed:
                              _busy || _inspecting || _importing
                                  ? null
                                  : _inspect,
                          icon: const Icon(Icons.manage_search),
                          label: Text(
                            _inspecting
                                ? 'Inspecting RPC…'
                                : 'Inspect on-chain',
                          ),
                        ),
                        if (_inspection != null)
                          OutlinedButton.icon(
                            onPressed:
                                _busy || _importing || !_hasCurrentInspection
                                    ? null
                                    : _trackInspected,
                            icon: const Icon(Icons.bookmark_add_outlined),
                            label: const Text('Save to My contracts'),
                          ),
                        if (_inspection != null)
                          OutlinedButton.icon(
                            onPressed:
                                _busy || _importing || !_hasCurrentInspection
                                    ? null
                                    : _importIntoWallet,
                            icon: const Icon(Icons.add_circle_outline),
                            label: Text(
                              _importing
                                  ? 'Saving…'
                                  : 'Add to my Wallet tokens',
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_inspectionError != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        _inspectionError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  if (_inspection != null) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Observed on chain ${_inspection!.chainId}, '
                        'block ${_inspection!.blockNumber}. '
                        'Contract: ${_inspection!.contractAddress}',
                      ),
                    ),
                    Text(switch (_inspection!.ownerFunctionMatches(
                      widget.address,
                    )) {
                      true =>
                        'owner() matches your selected wallet address. '
                            'Faucet still independently verifies authorization.',
                      false =>
                        'owner() reports another address. '
                            'Your wallet may not be authorized to register this token; '
                            'Faucet makes the final determination.',
                      null =>
                        'No standard owner() authority hint was available. '
                            'Faucet must independently verify your rights.',
                    }),
                    if (!_hasCurrentInspection)
                      const Text(
                        'Metadata changed since inspection. '
                        'Restore the on-chain values or inspect again.',
                      ),
                    const SizedBox(height: 12),
                  ],
                  _ownerField(
                    _decimals,
                    'Decimals (0–36)',
                    readOnly: true,
                    maxLength: 2,
                    validator: (v) {
                      final d = int.tryParse((v ?? '').trim());
                      return d != null && d >= 0 && d <= 36
                          ? null
                          : 'Enter 0–36';
                    },
                  ),
                  _ownerField(
                    _amount,
                    'Amount per claim (base units / wei)',
                    maxLength: 78,
                    validator:
                        (v) =>
                            validOwnerWei(v ?? '', allowZero: false)
                                ? null
                                : 'Enter a positive integer',
                  ),
                  _ownerField(
                    _budget,
                    'Daily budget (base units, optional)',
                    maxLength: 78,
                    validator:
                        (v) =>
                            (v ?? '').trim().isEmpty || validOwnerWei(v!)
                                ? null
                                : 'Enter a non-negative integer',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (_inspection == null)
              const Text('Inspect the contract above to enable registration.'),
            FilledButton(
              onPressed:
                  _busy ||
                          _inspecting ||
                          _importing ||
                          _checkingCatalog ||
                          !_hasCurrentInspection
                      ? null
                      : _submit,
              child: Text(
                _busy ? 'Signing and submitting…' : 'Submit registration',
              ),
            ),
            if (_last != null) ...[
              const Divider(height: 24),
              SelectableText('Request: ${_last!.id}'),
              Text('Token: ${_last!.tokenId}'),
              Text('Registration state: ${_last!.status}'),
              if (_last!.reason.isNotEmpty)
                Text('Review note: ${_last!.reason}'),
              Text(_registrationStatusMessage(_last!)),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed:
                    _busy || _checkingCatalog ? null : _checkPublicCatalog,
                child: Text(
                  _checkingCatalog
                      ? 'Checking public catalog…'
                      : 'Check public catalog',
                ),
              ),
              if (_catalogChecked) ...[
                Text(
                  _catalogEntry == null
                      ? 'Not published in Faucet public discovery at this time.'
                      : 'Published: ${_catalogEntry!.published} • '
                          'Curation: ${_catalogEntry!.curationStatus} • '
                          'Distribution enabled: ${_catalogEntry!.distributionEnabled}. '
                          'Publication is not payment authorization.',
                ),
                if (_catalogEntry?.distributionEnabled == true)
                  OutlinedButton(
                    onPressed: () => widget.onCampaignForToken(_last!.tokenId),
                    child: const Text('Prepare campaign for this token'),
                  ),
              ],
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      OwnerRegistrationHistoryPanel(
        key: ValueKey(
          'registration-history-${widget.address}-$_historyVersion',
        ),
        account: widget.address,
      ),
    ],
  );
}

class _OwnerCampaignPanel extends ConsumerStatefulWidget {
  final String address;
  final String? initialTokenId;
  const _OwnerCampaignPanel({
    super.key,
    required this.address,
    this.initialTokenId,
  });

  @override
  ConsumerState<_OwnerCampaignPanel> createState() =>
      _OwnerCampaignPanelState();
}

class _OwnerCampaignPanelState extends ConsumerState<_OwnerCampaignPanel> {
  final _key = GlobalKey<FormState>();
  final _id = TextEditingController();
  final _name = TextEditingController();
  final _tokenId = TextEditingController();
  final _budget = TextEditingController();
  final _startsAt = TextEditingController();
  final _endsAt = TextEditingController();
  String _scope = 'public';
  bool _enabled = false;
  bool _busy = false;
  bool _managedAdvertised = false;
  bool _showForm = false;
  String? _selectedCampaignId;
  List<FaucetOwnerCampaign>? _campaigns;
  FaucetCampaignDiagnostic? _lastCampaignDiagnostic;
  FaucetOwnerCampaign? _editing;
  int _offset = 0;
  static const _limit = 20;

  @override
  void initState() {
    super.initState();
    if (widget.initialTokenId != null) {
      _tokenId.text = widget.initialTokenId!;
      _showForm = true;
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _id,
      _name,
      _tokenId,
      _budget,
      _startsAt,
      _endsAt,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load({int offset = 0}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      _requireCurrent6572();
      final rows = await ref
          .read(faucetOwnerRepositoryProvider)
          .listCampaigns(widget.address, limit: _limit, offset: offset);
      _requireCurrent6572();
      final advertised =
          rows.any((c) => c.ownerLifecycle?.managed == true) &&
          await ref
              .read(faucetOwnerRepositoryProvider)
              .client
              .ownerContract6572();
      _requireCurrent6572();
      setState(() {
        _managedAdvertised = advertised;
        _campaigns = rows;
        if (!rows.any((c) => c.id == _selectedCampaignId)) {
          _selectedCampaignId = rows.length == 1 ? rows.single.id : null;
        }
        _offset = offset;
        _lastCampaignDiagnostic = null;
      });
    } catch (error) {
      _notify(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _edit(FaucetOwnerCampaign item) {
    setState(() {
      _editing = item;
      _selectedCampaignId = item.id;
      _showForm = true;
      _id.text = item.id;
      _name.text = item.name;
      _tokenId.text = item.tokenId;
      _scope =
          const ['public', 'invite', 'allowlist'].contains(item.scope)
              ? item.scope
              : 'public';
      // Exact native integers are restored; unsafe Web/float values remain
      // blank, so an update requires the owner to re-enter the exact budget.
      _budget.text = item.budgetWei ?? '';
      _startsAt.text = item.startsAt;
      _endsAt.text = item.endsAt;
      _enabled = item.enabled;
    });
  }

  void _clear() {
    setState(() {
      _editing = null;
      _showForm = false;
      for (final controller in [
        _id,
        _name,
        _tokenId,
        _budget,
        _startsAt,
        _endsAt,
      ]) {
        controller.clear();
      }
      _scope = 'public';
      _enabled = false;
    });
  }

  void _notify(Object error) {
    if (!mounted) return;
    final diagnostic = FaucetCampaignDiagnostic.fromError(error);
    setState(() => _lastCampaignDiagnostic = diagnostic);
    // Debug output is strictly allowlisted; never print error.toString(),
    // an owner GET URI, raw JSON, details, proof or a wallet signature.
    if (kDebugMode) {
      debugPrint(diagnostic.safeReport);
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(_ownerActionMessage(error))));
  }

  void _requireCurrent6572() {
    if (!mounted ||
        ref.read(appLockStateControllerProvider) ||
        ref
                .read(walletControllerProvider)
                .asData
                ?.value
                ?.activeAccount
                .address
                .toLowerCase() !=
            widget.address.toLowerCase()) {
      throw StateError('Owner changed or Wallet locked');
    }
  }

  Future<void> _managedAction(FaucetOwnerCampaign c, String operation) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      _requireCurrent6572();
      final repo = ref.read(faucetOwnerRepositoryProvider);
      if (!await repo.client.ownerContract6572()) invalid6572();
      _requireCurrent6572();
      final lifecycle = c.ownerLifecycle;
      if (lifecycle == null || !lifecycle.managed) invalid6572();
      lifecycle.requireScope(
        widget.address,
        AppConfig.current.chainId,
        c.tokenId,
        campaignId: c.id,
      );
      final token = await repo.findOwnedToken(widget.address, c.tokenId);
      final parent = token?.ownerLifecycle;
      if (parent == null ||
          !parent.sameIdentity(lifecycle) ||
          parent.version != lifecycle.raw['token_resource_version']) {
        invalid6572();
      }
      if (operation == 'campaign_enable_verified') {
        final funding = await repo.campaignFunding(widget.address, c.id);
        if (!lifecycle.can('can_request_enable') ||
            !parent.can('distribution_enabled') ||
            funding.ownerLifecycle?.version != lifecycle.version ||
            !funding.solvent ||
            funding.affordableClaims < BigInt.one) {
          throw StateError('Refresh and fund at least one claim first');
        }
      } else if (!lifecycle.can('can_request_disable')) {
        invalid6572();
      }
      final intent = OwnerIntent6572.forResource(
        audience: repo.client.baseUrl,
        identity: lifecycle,
        operation: operation,
        resourceId: c.id,
        requestKey: newOwnerCampaignRequestKey(),
        parameters: {
          'expected_version': lifecycle.version,
          'expected_token_version': parent.version,
        },
      );
      _requireCurrent6572();
      final result = await ref
          .read(faucetIntentService6572Provider)
          .submit(
            intent,
            assertCurrent: _requireCurrent6572,
            confirm: (i) {
              _requireCurrent6572();
              return confirmIntent6572(context, i);
            },
          );
      if (!mounted) return;
      if (result != null) {
        _clear();
        setState(() => _busy = false);
        await _load();
      }
    } catch (error) {
      _notify(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (_busy || !_key.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final prior = _editing;
      final request = FaucetOwnerCampaignRequest(
        ownerAddress: widget.address,
        id: _id.text.trim(),
        name: _name.text.trim(),
        tokenId: _tokenId.text.trim(),
        scope: _scope,
        budgetWei: _budget.text.trim(),
        enabled: _enabled,
        startsAt: _startsAt.text.trim(),
        endsAt: _endsAt.text.trim(),
        expectedUpdatedAt: prior?.updatedAt,
        requestKey: prior == null ? null : newOwnerCampaignRequestKey(),
      );
      final service = ref.read(faucetOwnerRepositoryProvider);
      final advertised = await service.client.ownerContract6572();
      final known = prior?.ownerLifecycle;
      if (advertised || known?.managed == true) {
        _requireCurrent6572();
        final owned = await service.findOwnedToken(
          widget.address,
          request.tokenId,
        );
        final lifecycle = owned?.ownerLifecycle;
        if (lifecycle == null || (!lifecycle.managed && !lifecycle.legacy)) {
          invalid6572();
        }
        if (lifecycle.managed) {
          lifecycle.requireScope(
            widget.address,
            AppConfig.current.chainId,
            request.tokenId,
          );
          if (!advertised ||
              request.enabled ||
              prior == null && !lifecycle.can('can_create_draft') ||
              prior != null &&
                  (known == null ||
                      !known.sameIdentity(lifecycle) ||
                      !known.can('can_edit_draft') ||
                      known.can('campaign_authorized') ||
                      known.raw['token_resource_version'] !=
                          lifecycle.version)) {
            throw StateError(
              'Managed campaign requires a disabled draft and current owner capabilities',
            );
          }
          final intent = OwnerIntent6572.forResource(
            audience: service.client.baseUrl,
            identity: lifecycle,
            operation: prior == null ? 'campaign_create' : 'campaign_update',
            resourceId: request.id,
            requestKey: request.requestKey ?? newOwnerCampaignRequestKey(),
            parameters: {
              'name': request.name,
              'scope': request.scope,
              'budget_wei': request.budgetWei,
              'enabled': 'false',
              'starts_at': request.startsAt,
              'ends_at': request.endsAt,
              'expected_token_version': lifecycle.version,
              if (prior != null) ...{
                'expected_version': known!.version,
                'expected_updated_at': prior.updatedAt,
              },
            },
          );
          _requireCurrent6572();
          final result = await ref
              .read(faucetIntentService6572Provider)
              .submit(
                intent,
                assertCurrent: _requireCurrent6572,
                confirm: (i) {
                  _requireCurrent6572();
                  return confirmIntent6572(context, i);
                },
              );
          if (result == null) return;
          if (!mounted) return;
          _clear();
          setState(() => _busy = false);
          await _load();
          return;
        }
      } else if (known != null && !known.legacy) {
        invalid6572();
      }
      if (prior == null) {
        await service.createCampaign(request);
      } else {
        await service.updateCampaign(request);
      }
      if (!mounted) return;
      _clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Campaign change accepted by Faucet.')),
      );
      // Each refresh gets a new signed one-use challenge.
      setState(() => _busy = false);
      await _load();
    } catch (error) {
      _notify(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disable(FaucetOwnerCampaign campaign) async {
    if (campaign.ownerLifecycle?.managed == true) {
      await _managedAction(campaign, 'campaign_disable');
      return;
    }
    if (campaign.ownerLifecycle != null && !campaign.ownerLifecycle!.legacy) {
      return;
    }
    if (_busy || !campaign.enabled) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Disable campaign?'),
            content: Text(
              'Disable ${campaign.id}? This affects Faucet distribution.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Disable'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(faucetOwnerRepositoryProvider)
          .disableCampaign(widget.address, campaign.id);
      if (!mounted) return;
      if (_editing?.id == campaign.id) _clear();
      setState(() => _busy = false);
      await _load();
    } catch (error) {
      _notify(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 960),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ScaviumCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'My owner-scoped campaigns',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'A fresh one-use wallet challenge is signed for each operation. '
                  'Managed 6572 tokens allow disabled drafts before funding and separate verified activation. '
                  'SCAVIUM keeps administrative oversight.',
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: _busy ? null : () => _load(),
                      child: Text(_busy ? 'Working…' : 'Load my campaigns'),
                    ),
                    FilledButton.icon(
                      onPressed:
                          _busy
                              ? null
                              : () {
                                _clear();
                                setState(() => _showForm = true);
                              },
                      icon: const Icon(Icons.add),
                      label: const Text('New campaign'),
                    ),
                  ],
                ),
                if (_lastCampaignDiagnostic != null) ...[
                  const SizedBox(height: 12),
                  const Text('Campaign request diagnostic (safe to share)'),
                  const SizedBox(height: 4),
                  SelectableText(_lastCampaignDiagnostic!.safeReport),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () {
                        final report = _lastCampaignDiagnostic?.safeReport;
                        if (report != null) {
                          Clipboard.setData(ClipboardData(text: report));
                        }
                      },
                      icon: const Icon(Icons.copy_outlined),
                      label: const Text('Copy safe diagnostic'),
                    ),
                  ),
                ],
                if (_campaigns != null) ...[
                  if (_campaigns!.isEmpty)
                    const Text('No campaigns on this page.'),
                  ..._campaigns!.map(
                    (c) => Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Divider(),
                          Text(
                            c.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            '${c.id} • ${c.tokenId} • ${c.scope} • '
                            '${c.ownerLifecycle?.managed == true
                                ? c.ownerLifecycle!.state
                                : c.enabled
                                ? 'enabled'
                                : 'disabled'}',
                          ),
                          Wrap(
                            spacing: 8,
                            children: [
                              TextButton.icon(
                                onPressed:
                                    _busy
                                        ? null
                                        : () => setState(() {
                                          _selectedCampaignId =
                                              _selectedCampaignId == c.id
                                                  ? null
                                                  : c.id;
                                        }),
                                icon: Icon(
                                  _selectedCampaignId == c.id
                                      ? Icons.expand_less
                                      : Icons.expand_more,
                                ),
                                label: Text(
                                  _selectedCampaignId == c.id
                                      ? 'Hide campaign'
                                      : 'View campaign',
                                ),
                              ),
                              TextButton.icon(
                                onPressed:
                                    _busy ||
                                            (c.ownerLifecycle != null &&
                                                !c.ownerLifecycle!.legacy &&
                                                (!_managedAdvertised ||
                                                    !c.ownerLifecycle!.can(
                                                      'can_edit_draft',
                                                    )))
                                        ? null
                                        : () => _edit(c),
                                icon: const Icon(Icons.edit_outlined),
                                label: const Text('Edit'),
                              ),
                              TextButton.icon(
                                onPressed:
                                    _busy ||
                                            !(c.ownerLifecycle?.managed == true
                                                ? _managedAdvertised &&
                                                    c.ownerLifecycle!.can(
                                                      'can_request_disable',
                                                    )
                                                : c.enabled &&
                                                    (c.ownerLifecycle == null ||
                                                        c
                                                            .ownerLifecycle!
                                                            .legacy))
                                        ? null
                                        : () => _disable(c),
                                icon: const Icon(Icons.block_outlined),
                                label: const Text('Disable'),
                              ),
                              if (_managedAdvertised &&
                                  c.ownerLifecycle?.can('can_request_enable') ==
                                      true)
                                TextButton(
                                  onPressed:
                                      _busy
                                          ? null
                                          : () => _managedAction(
                                            c,
                                            'campaign_enable_verified',
                                          ),
                                  child: const Text(
                                    'Enable funded campaign (6572)',
                                  ),
                                ),
                            ],
                          ),
                          if (_selectedCampaignId == c.id) ...[
                            CampaignFundingPanel(
                              key: ValueKey(
                                'funding-${widget.address}-${c.id}',
                              ),
                              ownerAddress: widget.address,
                              campaign: c,
                            ),
                            FaucetOwnerCampaignTools(
                              key: ValueKey('tools-${widget.address}-${c.id}'),
                              owner: widget.address,
                              campaign: c,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TextButton(
                        onPressed:
                            _busy || _offset == 0
                                ? null
                                : () => _load(
                                  offset:
                                      (_offset - _limit)
                                          .clamp(0, _offset)
                                          .toInt(),
                                ),
                        child: const Text('Previous'),
                      ),
                      Text('Offset $_offset'),
                      TextButton(
                        onPressed:
                            _busy || _campaigns!.length < _limit
                                ? null
                                : () => _load(offset: _offset + _limit),
                        child: const Text('Next'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (_showForm) ...[
            const SizedBox(height: 16),
            ScaviumCard(
              child: Form(
                key: _key,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _editing == null
                          ? 'Create campaign'
                          : 'Edit ${_editing!.id}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Invite and allowlist audiences are manageable through the '
                      'owner campaign tools. '
                      'Budget amounts are exact decimal base units. '
                      'On edit, re-enter the exact budget if blank: Faucet returns '
                      'large JSON numbers that may lose precision in Web clients.',
                    ),
                    const SizedBox(height: 12),
                    _ownerField(
                      _id,
                      'Campaign ID',
                      maxLength: 96,
                      enabled: _editing == null,
                      validator:
                          (v) =>
                              validOwnerResourceId(v ?? '')
                                  ? null
                                  : 'Invalid campaign ID',
                    ),
                    _ownerField(
                      _name,
                      'Name',
                      maxLength: 128,
                      validator:
                          (v) =>
                              (v ?? '').trim().isNotEmpty ? null : 'Required',
                    ),
                    _ownerField(
                      _tokenId,
                      'My approved token ID',
                      maxLength: 96,
                      validator:
                          (v) =>
                              validOwnerResourceId(v ?? '')
                                  ? null
                                  : 'Invalid token ID',
                    ),
                    DropdownButtonFormField<String>(
                      // FormField.initialValue is not refreshed for existing state.
                      // Remount only this field when the selected campaign changes.
                      key: ValueKey('${_editing?.id ?? 'new'}:$_scope'),
                      initialValue: _scope,
                      decoration: const InputDecoration(labelText: 'Scope'),
                      items: const [
                        DropdownMenuItem(
                          value: 'public',
                          child: Text('Public'),
                        ),
                        DropdownMenuItem(
                          value: 'invite',
                          child: Text('Invitation'),
                        ),
                        DropdownMenuItem(
                          value: 'allowlist',
                          child: Text('Allowlist'),
                        ),
                      ],
                      onChanged:
                          _busy
                              ? null
                              : (v) => setState(() => _scope = v ?? 'public'),
                    ),
                    _ownerField(
                      _budget,
                      'Budget (exact base units / wei)',
                      maxLength: 78,
                      validator:
                          (v) =>
                              validOwnerWei(v ?? '')
                                  ? null
                                  : 'Enter a non-negative integer',
                    ),
                    _ownerField(
                      _startsAt,
                      'Starts at (RFC3339 UTC, optional)',
                      maxLength: 40,
                      validator: _validateUtcTime,
                    ),
                    _ownerField(
                      _endsAt,
                      'Ends at (RFC3339 UTC, optional)',
                      maxLength: 40,
                      validator: _validateUtcTime,
                    ),
                    CheckboxListTile(
                      title: const Text('Enabled'),
                      value: _enabled,
                      subtitle: const Text(
                        'Managed 6572 campaigns must be saved disabled and enabled separately.',
                      ),
                      onChanged:
                          _busy
                              ? null
                              : (v) => setState(() => _enabled = v ?? false),
                    ),
                    Wrap(
                      spacing: 12,
                      children: [
                        FilledButton(
                          onPressed: _busy ? null : _save,
                          child: Text(
                            _busy
                                ? 'Signing…'
                                : _editing == null
                                ? 'Create campaign'
                                : 'Save update',
                          ),
                        ),
                        TextButton(
                          onPressed: _busy ? null : _clear,
                          child: Text(
                            _editing == null
                                ? 'Cancel creation'
                                : 'Cancel edit',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

String? _validateUtcTime(String? raw) {
  final value = (raw ?? '').trim();
  if (value.isEmpty) return null;
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}T').hasMatch(value) ||
      !value.endsWith('Z') ||
      DateTime.tryParse(value) == null) {
    return 'Use UTC RFC3339, e.g. 2026-12-10T12:00:00Z';
  }
  return null;
}

Widget _ownerField(
  TextEditingController controller,
  String label, {
  required int maxLength,
  String? Function(String?)? validator,
  bool enabled = true,
  bool readOnly = false,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: TextFormField(
    controller: controller,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    maxLength: maxLength,
    enabled: enabled,
    readOnly: readOnly,
    validator: validator,
  ),
);
