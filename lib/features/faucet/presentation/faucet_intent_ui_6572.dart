import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_intent_service_6572.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_intent_journal_6572.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_intent_6572.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';

Future<bool> confirmIntent6572(
  BuildContext context,
  OwnerIntent6572 intent, {
  BigInt? observedDepositWei,
}) async =>
    await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Authorize one owner operation (6572)'),
            content: SingleChildScrollView(
              child: SelectableText(
                intent.deposit
                    ? 'Register an existing confirmed deposit with Faucet. No new blockchain transfer or claim is sent.\n'
                        'Deposit asset: ${intent['asset'].toUpperCase()}\n'
                        'Observed deposit: ${observedDepositWei == null ? 'See verified transaction evidence' : '$observedDepositWei base units'}\n'
                        'The amount_wei and daily_budget_wei below describe the token/claim configuration, not the deposit credit. Faucet derives the credit from the canonical receipt.\n\n'
                        '${intent.fields.entries.map((e) => '${e.key}: ${e.value}').join('\n')}\n\nThe original intent will be retained. Do not retry an uncertain result.'
                    : 'This signs the exact operation below. It does not send a blockchain transaction or a claim.\n\n${intent.fields.entries.map((e) => '${e.key}: ${e.value}').join('\n')}\n\nThe original intent will be retained. Do not retry an uncertain result.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Authorize and sign once'),
              ),
            ],
          ),
    ) ==
    true;

/// Explicit, local journal and read-only recovery UI. Never auto-run on mount.
class FaucetIntentRecoveryPanel6572 extends ConsumerStatefulWidget {
  final String owner;
  const FaucetIntentRecoveryPanel6572({super.key, required this.owner});
  @override
  ConsumerState<FaucetIntentRecoveryPanel6572> createState() =>
      _FaucetIntentRecoveryPanel6572State();
}

class _FaucetIntentRecoveryPanel6572State
    extends ConsumerState<FaucetIntentRecoveryPanel6572> {
  bool _busy = false;
  int _scopeRevision = 0;
  int? _operationRevision;
  String? _note;
  List<OwnerIntentRecord6572>? _rows;
  final _status = <String, Map<String, dynamic>>{};
  void _require() {
    if (!mounted ||
        _operationRevision != _scopeRevision ||
        ref.read(appLockStateControllerProvider) ||
        ref
                .read(walletControllerProvider)
                .asData
                ?.value
                ?.activeAccount
                .address
                .toLowerCase() !=
            widget.owner.toLowerCase()) {
      throw StateError('Owner changed or locked');
    }
  }

  Future<void> _run(
    Future<void> Function(FaucetIntentService6572) action,
  ) async {
    if (_busy) return;
    final revision = _scopeRevision;
    _operationRevision = revision;
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      _require();
      final s = ref.read(faucetIntentService6572Provider);
      await action(s);
      _require();
      final rows = await s.saved(widget.owner);
      _require();
      if (revision == _scopeRevision) setState(() => _rows = rows);
    } catch (_) {
      if (mounted && revision == _scopeRevision) {
        setState(
          () =>
              _note =
                  'Operation not resolved. Keep original key and evidence; no automatic replay.',
        );
      }
    } finally {
      _operationRevision = null;
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _read(OwnerIntentRecord6572 r) => _run((s) async {
    final status = await s.recover(r, assertCurrent: _require);
    _require();
    setState(() {
      _status[r.intent['request_key']] = status;
      _note = '${status['status']} ${status['execution_state'] ?? ''}';
    });
  });
  Future<void> _retry(OwnerIntentRecord6572 r) => _run((s) async {
    if (r.intent.deposit) {
      throw StateError('Use original deposit hash and policy');
    }
    if (r.intent['chain_id'] != '${AppConfig.current.chainId}') {
      throw StateError('Chain changed');
    }
    final result = await s.submit(
      r.intent,
      recovery: r,
      assertCurrent: _require,
      confirm: (i) {
        _require();
        return confirmIntent6572(context, i);
      },
    );
    _require();
    setState(
      () =>
          _note =
              result == null
                  ? 'No execution authorized. Recover saved issuance before retry.'
                  : 'Committed. Refresh owner resources.',
    );
  });
  @override
  Widget build(BuildContext context) {
    final locked = ref.watch(appLockStateControllerProvider);
    final profile = ref.watch(walletControllerProvider);
    ref.listen(appLockStateControllerProvider, (a, b) {
      if (a != b) {
        _scopeRevision++;
        _rows = null;
        _note = null;
        _status.clear();
      }
    });
    ref.listen(walletControllerProvider, (a, b) {
      if (b.isLoading ||
          b.hasError ||
          a?.valueOrNull?.activeAccount.address !=
              b.valueOrNull?.activeAccount.address) {
        _scopeRevision++;
        _rows = null;
        _note = null;
        _status.clear();
      }
    });
    if (locked ||
        profile.isLoading ||
        profile.hasError ||
        profile.valueOrNull?.activeAccount.address.toLowerCase() !=
            widget.owner.toLowerCase()) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Managed owner operation recovery (6572)'),
        const Text(
          'Local recovery journal for this installation; not synchronized across devices.',
        ),
        OutlinedButton(
          onPressed: _busy ? null : () => _run((_) async {}),
          child: const Text('Load managed operation journal'),
        ),
        if (_busy) const LinearProgressIndicator(),
        if (_note != null) Text(_note!),
        if (_rows?.isEmpty == true)
          const Text(
            'No managed operations saved on this device for this account and network.',
          ),
        if (_rows != null)
          for (final r in _rows!) ...[
            Text(
              '${r.intent['operation']} • ${r.intent['resource_id']} • ${r.phase}',
            ),
            SelectableText('Key: ${r.intent['request_key']}'),
            if (!r.terminal)
              OutlinedButton(
                onPressed: _busy ? null : () => _read(r),
                child: const Text('Recover operation (read-only)'),
              ),
            if (!r.terminal &&
                !r.intent.deposit &&
                _status[r.intent['request_key']]?['retry_eligible'] == true)
              OutlinedButton(
                onPressed: _busy ? null : () => _retry(r),
                child: const Text('Prepare same intention with fence'),
              ),
            if (r.intent.deposit && !r.terminal)
              const Text(
                'Recover deposits from the campaign funding panel using the original hash; never resend funds.',
              ),
          ],
      ],
    );
  }
}
