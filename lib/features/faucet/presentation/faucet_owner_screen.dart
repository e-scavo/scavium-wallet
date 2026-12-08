import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/shared/widgets/scavium_card.dart';
import 'package:scavium_wallet/shared/widgets/scavium_scaffold.dart';

// Owner self-service, never an alternate admin frontend. Nothing here assumes
// the wallet can approve, activate, or control arbitrary Faucet resources.
class FaucetOwnerScreen extends ConsumerWidget {
  const FaucetOwnerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final address =
        ref.watch(walletControllerProvider).valueOrNull?.activeAccount.address;
    return ScaviumScaffold(
      appBar: AppBar(title: const Text('My Faucet resources')),
      child:
          address == null
              ? const Center(child: Text('Unlock and select a wallet account.'))
              : DefaultTabController(
                length: 2,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: SelectableText('Owner: $address'),
                    ),
                    const TabBar(
                      tabs: [
                        Tab(text: 'Register ERC-20'),
                        Tab(text: 'My campaigns'),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          _RegisterTokenPanel(
                            key: ValueKey('token-$address'),
                            address: address,
                          ),
                          _OwnerCampaignPanel(
                            key: ValueKey('campaign-$address'),
                            address: address,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
    );
  }
}

String _ownerActionMessage(Object error) {
  if (error is FaucetException) {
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
  const _RegisterTokenPanel({super.key, required this.address});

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
  bool? _listedInPublicCatalog;
  bool _checkingCatalog = false;
  bool _busy = false;

  @override
  void dispose() {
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
    if (!_key.currentState!.validate() || _busy || _checkingCatalog) return;
    setState(() => _busy = true);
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
      final result = await ref
          .read(faucetOwnerRepositoryProvider)
          .registerToken(request);
      if (!mounted) return;
      setState(() {
        _last = result;
        _lastSubmittedContract = request.contractAddress;
        _listedInPublicCatalog = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_registrationStatusMessage(result))),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_ownerActionMessage(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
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
      // The public endpoint contains enabled tokens, never privileged owner
      // status or curatorship. It requires no wallet signature or admin token.
      final catalog = await ref.read(faucetClientProvider).listTokens();
      if (!mounted) return;
      setState(() {
        _listedInPublicCatalog = receipt.isInPublicCatalog(
          catalog,
          submittedContract,
        );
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
              'Submit an already-deployed ERC-20 contract. A wallet signature '
              'authenticates your account, while Faucet independently checks '
              'contract authority when automatic verification is available. '
              'Even approved registrations can remain disabled until activated. '
              'SCAVIUM retains review, curation and moderation.',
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
                    maxLength: 32,
                    validator:
                        (v) => (v ?? '').trim().isNotEmpty ? null : 'Required',
                  ),
                  _ownerField(
                    _name,
                    'Name',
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
                  _ownerField(
                    _decimals,
                    'Decimals (0–36)',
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
            FilledButton(
              onPressed: _busy || _checkingCatalog ? null : _submit,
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
              if (_listedInPublicCatalog != null)
                Text(
                  _listedInPublicCatalog!
                      ? 'Listed in the active public Faucet catalog. '
                          'This is not SCAVIUM curation or a guarantee of funds.'
                      : 'Not listed as an active public Faucet token at this time. '
                          'An approval alone is not activation.',
                ),
            ],
          ],
        ),
      ),
    ],
  );
}

class _OwnerCampaignPanel extends ConsumerStatefulWidget {
  final String address;
  const _OwnerCampaignPanel({super.key, required this.address});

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
  List<FaucetOwnerCampaign>? _campaigns;
  FaucetOwnerCampaign? _editing;
  int _offset = 0;
  static const _limit = 20;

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
      final rows = await ref
          .read(faucetOwnerRepositoryProvider)
          .listCampaigns(widget.address, limit: _limit, offset: offset);
      if (!mounted) return;
      setState(() {
        _campaigns = rows;
        _offset = offset;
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
      _id.text = item.id;
      _name.text = item.name;
      _tokenId.text = item.tokenId;
      _scope =
          const ['public', 'invite', 'allowlist'].contains(item.scope)
              ? item.scope
              : 'public';
      // 6558 encodes Go *big.Int* as JSON number; parsing through JS double
      // would destroy precision. Force the owner to supply the exact amount.
      _budget.text = item.budgetWei ?? '';
      _startsAt.text = item.startsAt;
      _endsAt.text = item.endsAt;
      _enabled = item.enabled;
    });
  }

  void _clear() {
    setState(() {
      _editing = null;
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
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_ownerActionMessage(error))));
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
    if (confirmed != true || !mounted) return;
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
  Widget build(BuildContext context) => ListView(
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
              'Only enabled, approved dynamic tokens owned by this account are eligible. '
              'SCAVIUM keeps administrative oversight.',
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy ? null : () => _load(),
              child: Text(_busy ? 'Working…' : 'Load my campaigns'),
            ),
            if (_campaigns != null) ...[
              if (_campaigns!.isEmpty) const Text('No campaigns on this page.'),
              ..._campaigns!.map(
                (c) => ListTile(
                  title: Text(c.name),
                  subtitle: Text(
                    '${c.id} • ${c.tokenId} • ${c.scope} • '
                    '${c.enabled ? 'enabled' : 'disabled'}',
                  ),
                  isThreeLine: false,
                  trailing: Wrap(
                    spacing: 4,
                    children: [
                      IconButton(
                        tooltip: 'Edit',
                        onPressed: _busy ? null : () => _edit(c),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        tooltip: 'Disable',
                        onPressed:
                            _busy || !c.enabled ? null : () => _disable(c),
                        icon: const Icon(Icons.block_outlined),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  TextButton(
                    onPressed:
                        _busy || _offset == 0
                            ? null
                            : () => _load(
                              offset:
                                  (_offset - _limit).clamp(0, _offset).toInt(),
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
      const SizedBox(height: 16),
      ScaviumCard(
        child: Form(
          key: _key,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _editing == null ? 'Create campaign' : 'Edit ${_editing!.id}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Invite and allowlist audiences currently require SCAVIUM administration. '
                'Use public scope for self-service until owner audience APIs are available. '
                'Budget amounts are exact decimal base units. '
                'On edit, re-enter the exact budget if blank: 6558 returns '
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
                    (v) => (v ?? '').trim().isNotEmpty ? null : 'Required',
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
                  DropdownMenuItem(value: 'public', child: Text('Public')),
                  DropdownMenuItem(value: 'invite', child: Text('Invitation')),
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
                onChanged:
                    _busy ? null : (v) => setState(() => _enabled = v ?? false),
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
                  if (_editing != null)
                    TextButton(
                      onPressed: _busy ? null : _clear,
                      child: const Text('Cancel edit'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    ],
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
    validator: validator,
  ),
);
