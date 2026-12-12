import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_catalog_repository.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_catalog.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_mutation.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';

/// Uses owner-scoped APIs only. Never an administrative audience bypass.
class FaucetOwnerCampaignTools extends ConsumerStatefulWidget {
  final String owner;
  final FaucetOwnerCampaign campaign;
  const FaucetOwnerCampaignTools({
    super.key,
    required this.owner,
    required this.campaign,
  });
  @override
  ConsumerState<FaucetOwnerCampaignTools> createState() =>
      _FaucetOwnerCampaignToolsState();
}

class _FaucetOwnerCampaignToolsState
    extends ConsumerState<FaucetOwnerCampaignTools> {
  static const _page = 20;
  List<FaucetOwnerInvitation>? _invites;
  List<FaucetOwnerAllowlistEntry>? _allowlist;
  List<FaucetOwnerClaimEntry>? _claims;
  int _invOffset = 0, _allowOffset = 0, _claimsOffset = 0;
  bool _busy = false;
  String? _note;
  String? _newInvitationCode;

  void _requireCurrent() {
    final address =
        ref.read(walletControllerProvider).asData?.value?.activeAccount.address;
    if (!mounted ||
        ref.read(appLockStateControllerProvider) ||
        address?.toLowerCase() != widget.owner.toLowerCase()) {
      throw const FaucetException(
        'Wallet locked or owner changed; operation not submitted.',
      );
    }
  }

  Future<void> _load(String kind, int offset) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      _requireCurrent();
      final repo = ref.read(faucetOwnerCatalogRepositoryProvider);
      switch (kind) {
        case 'invitations':
          final rows = await repo.invitations(
            widget.owner,
            widget.campaign.id,
            offset: offset,
          );
          _requireCurrent();
          if (mounted) {
            setState(() {
              _invites = rows;
              _invOffset = offset;
            });
          }
          break;
        case 'allowlist':
          final rows = await repo.allowlist(
            widget.owner,
            widget.campaign.id,
            offset: offset,
          );
          _requireCurrent();
          if (mounted) {
            setState(() {
              _allowlist = rows;
              _allowOffset = offset;
            });
          }
          break;
        case 'claims':
          final rows = await repo.claims(
            widget.owner,
            widget.campaign.id,
            offset: offset,
          );
          _requireCurrent();
          if (mounted) {
            setState(() {
              _claims = rows;
              _claimsOffset = offset;
            });
          }
          break;
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _note =
                  'Owner data unavailable. No financial or audience change was sent.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _mutate(
    FaucetOwnerMutationIntent intent, {
    String? newCode,
  }) async {
    if (_busy) return;
    try {
      _requireCurrent();
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _note = 'Wallet locked or owner changed. Nothing was submitted.',
        );
      }
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Review campaign resource change'),
            content: Text(
              'Action: ${intent.payload['action']}\n'
              'Campaign: ${widget.campaign.id}\n'
              'This sends one signed owner mutation. If uncertain, its exact '
              'request_key and payload will remain in the secure journal. '
              'Do not generate another request to work around an error.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Authorize mutation'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      _requireCurrent();
      final result = await ref
          .read(faucetOwnerCatalogRepositoryProvider)
          .submit(intent, assertCurrent: _requireCurrent);
      _requireCurrent();
      if (mounted) {
        setState(() {
          _note =
              result.replayed
                  ? 'Previous mutation acknowledged (replayed). Refresh list.'
                  : 'Mutation acknowledged. Refresh the resource list.';
          if (newCode != null) _newInvitationCode = newCode;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _note =
                  'Outcome uncertain or rejected. Check Owner mutation recovery '
                  'before any new operation; retain original request_key.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createInvite() async {
    if (widget.campaign.scope != 'invite') return;
    final value = TextEditingController(text: '1');
    try {
      final consent = await showDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('Create invitation'),
              content: SizedBox(
                width: 400,
                child: TextField(
                  controller: value,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Max uses (1 to 1000000)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Review'),
                ),
              ],
            ),
      );
      if (consent != true || !mounted) return;
      final uses = int.tryParse(value.text);
      if (uses == null || uses < 1 || uses > 1000000) {
        setState(() => _note = 'Invalid invitation use limit.');
        return;
      }
      final code = newOwnerInvitationCode();
      await _mutate(
        FaucetOwnerMutationIntent.invitation(
          baseUrl: AppConfig.current.faucetBaseUrl,
          owner: widget.owner,
          chain: AppConfig.current.chainId,
          campaignId: widget.campaign.id,
          code: code,
          disable: false,
          maxUses: uses,
        ),
        newCode: code,
      );
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      value.dispose();
    }
  }

  Future<void> _disableInvite(String code) async => _mutate(
    FaucetOwnerMutationIntent.invitation(
      baseUrl: AppConfig.current.faucetBaseUrl,
      owner: widget.owner,
      chain: AppConfig.current.chainId,
      campaignId: widget.campaign.id,
      code: code,
      disable: true,
    ),
  );

  Future<void> _addAddress() async {
    if (widget.campaign.scope != 'allowlist') return;
    final address = TextEditingController();
    final note = TextEditingController();
    try {
      final consent = await showDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('Add allowed recipient'),
              content: SizedBox(
                width: 450,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: address,
                        maxLength: 42,
                        decoration: const InputDecoration(
                          labelText: 'Recipient address',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: note,
                        maxLength: 512,
                        decoration: const InputDecoration(
                          labelText: 'Note (optional)',
                          border: OutlineInputBorder(),
                        ),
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
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Review'),
                ),
              ],
            ),
      );
      if (consent != true || !mounted) return;
      if (!validOwnerAddress(address.text.trim())) {
        setState(() => _note = 'Invalid recipient address.');
        return;
      }
      await _mutate(
        FaucetOwnerMutationIntent.allowlist(
          baseUrl: AppConfig.current.faucetBaseUrl,
          owner: widget.owner,
          chain: AppConfig.current.chainId,
          campaignId: widget.campaign.id,
          address: address.text.trim(),
          remove: false,
          note: note.text,
        ),
      );
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      address.dispose();
      note.dispose();
    }
  }

  Future<void> _removeAddress(String address) async => _mutate(
    FaucetOwnerMutationIntent.allowlist(
      baseUrl: AppConfig.current.faucetBaseUrl,
      owner: widget.owner,
      chain: AppConfig.current.chainId,
      campaignId: widget.campaign.id,
      address: address,
      remove: true,
    ),
  );

  Widget _pages(String kind, int offset, int count) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      TextButton(
        onPressed:
            _busy || offset == 0 ? null : () => _load(kind, offset - _page),
        child: const Text('Previous'),
      ),
      Text('Offset $offset'),
      TextButton(
        onPressed:
            _busy || count < _page ? null : () => _load(kind, offset + _page),
        child: const Text('Next'),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Owner campaign audiences and claim history',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const Text(
            'Invitation and allowlist writes require matching '
            'campaign scope. Claim history is read-only and does not '
            'certify final financial reconciliation.',
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_note != null) SelectableText(_note!),
          const Divider(),
          OutlinedButton(
            onPressed: _busy ? null : () => _load('invitations', 0),
            child: const Text('Load invitations'),
          ),
          if (widget.campaign.scope == 'invite')
            OutlinedButton(
              onPressed: _busy ? null : _createInvite,
              child: const Text('Create invitation'),
            ),
          if (_newInvitationCode != null) ...[
            const Text(
              'New invitation code (share only with an authorized recipient):',
            ),
            SelectableText(_newInvitationCode!),
            TextButton(
              onPressed:
                  () => Clipboard.setData(
                    ClipboardData(text: _newInvitationCode!),
                  ),
              child: const Text('Copy new invitation code'),
            ),
          ],
          if (_invites != null) ...[
            if (_invites!.isEmpty) const Text('No invitations on this page.'),
            for (final invite in _invites!)
              ListTile(
                title: SelectableText(invite.code),
                subtitle: Text(
                  '${invite.uses}/${invite.maxUses} uses • '
                  '${invite.enabled ? 'enabled' : 'disabled'}',
                ),
                trailing: TextButton(
                  onPressed:
                      _busy || !invite.enabled
                          ? null
                          : () => _disableInvite(invite.code),
                  child: const Text('Disable'),
                ),
              ),
            _pages('invitations', _invOffset, _invites!.length),
          ],
          const Divider(),
          OutlinedButton(
            onPressed: _busy ? null : () => _load('allowlist', 0),
            child: const Text('Load allowlist'),
          ),
          if (widget.campaign.scope == 'allowlist')
            OutlinedButton(
              onPressed: _busy ? null : _addAddress,
              child: const Text('Add address'),
            ),
          if (_allowlist != null) ...[
            if (_allowlist!.isEmpty)
              const Text('No allowlist addresses on this page.'),
            for (final entry in _allowlist!)
              ListTile(
                title: SelectableText(entry.address),
                subtitle: Text(entry.note),
                trailing: TextButton(
                  onPressed: _busy ? null : () => _removeAddress(entry.address),
                  child: const Text('Remove'),
                ),
              ),
            _pages('allowlist', _allowOffset, _allowlist!.length),
          ],
          const Divider(),
          OutlinedButton(
            onPressed: _busy ? null : () => _load('claims', 0),
            child: const Text('Load owner claim history'),
          ),
          if (_claims != null) ...[
            if (_claims!.isEmpty) const Text('No claims on this page.'),
            for (final entry in _claims!)
              ListTile(
                title: Text('${entry.claimId} • ${entry.status}'),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(entry.address),
                    Text('${entry.amountWei} base units • ${entry.tokenId}'),
                    if (entry.txHash.isNotEmpty) SelectableText(entry.txHash),
                  ],
                ),
              ),
            _pages('claims', _claimsOffset, _claims!.length),
          ],
        ],
      ),
    ),
  );
}
