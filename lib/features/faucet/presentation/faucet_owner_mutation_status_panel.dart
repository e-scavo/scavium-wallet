import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_catalog_repository.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_mutation.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';

/// Explicit owner recovery. Unlike claim recovery, a replay MAY be a mutation;
/// Faucet's atomic request_key + original payload protects against duplication.
class FaucetOwnerMutationStatusPanel extends ConsumerStatefulWidget {
  final String owner;
  const FaucetOwnerMutationStatusPanel({super.key, required this.owner});
  @override
  ConsumerState<FaucetOwnerMutationStatusPanel> createState() =>
      _FaucetOwnerMutationStatusPanelState();
}

class _FaucetOwnerMutationStatusPanelState
    extends ConsumerState<FaucetOwnerMutationStatusPanel> {
  FaucetOwnerMutationIntent? _pending;
  bool _busy = false;
  String? _note;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(faucetOwnerCatalogRepositoryProvider)
          .unresolved(widget.owner);
      if (!mounted) return;
      setState(() {
        _pending = result;
        _note = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _note =
                  'Secure owner journal unavailable. Do not start a mutation.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _requireCurrent() {
    final account =
        ref.read(walletControllerProvider).asData?.value?.activeAccount.address;
    if (!mounted ||
        ref.read(appLockStateControllerProvider) ||
        account?.toLowerCase() != widget.owner.toLowerCase()) {
      throw const FaucetException(
        'Wallet locked or active owner changed. Mutation not sent.',
      );
    }
  }

  Future<void> _retry() async {
    final item = _pending;
    if (item == null || _busy) return;
    try {
      _requireCurrent();
    } catch (_) {
      if (mounted) {
        setState(
          () => _note = 'Wallet locked or owner changed. Nothing was sent.',
        );
      }
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Retry exact saved owner mutation?'),
            content: const Text(
              'This sends the original mutation again using the SAME request_key '
              'and payload, with a fresh owner signature. Faucet deduplicates '
              'an already committed operation. Never create a new intention '
              'while this one is unresolved.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Retry original request'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(faucetOwnerCatalogRepositoryProvider)
          .retrySaved(widget.owner, assertCurrent: _requireCurrent);
      if (!mounted) return;
      setState(() {
        _pending = null;
        _note =
            result.replayed
                ? 'Faucet acknowledged the original operation (replayed). '
                    'Reload the affected resource.'
                : 'Faucet acknowledged the original operation. '
                    'Reload the affected resource.';
      });
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _note =
                  'Outcome still uncertain. Original intent remains saved; '
                  'do not create a replacement.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = ref.watch(appLockStateControllerProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Owner mutation recovery',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (_pending != null) ...[
              const Text(
                'An owner operation has an uncertain outcome. '
                'Other owner catalog mutations remain blocked.',
              ),
              Text('Saved operation: ${_pending!.method} ${_pending!.path}'),
              const Text(
                'Invitation codes, signatures and one-time challenges '
                'are never included in the diagnostic.',
              ),
              OutlinedButton(
                onPressed: _busy || locked ? null : _retry,
                child: const Text('Review retry of saved owner operation'),
              ),
            ] else
              const Text('No pending catalog mutation shown for this account.'),
            if (_note != null) Text(_note!),
            OutlinedButton(
              onPressed: _busy ? null : _load,
              child: const Text('Refresh owner journal'),
            ),
          ],
        ),
      ),
    );
  }
}
