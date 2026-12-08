import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/data/owner_registration_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:scavium_wallet/features/faucet/domain/owner_registration_record.dart';
import 'package:scavium_wallet/shared/widgets/scavium_card.dart';

/// A read-only local history. Only public, active catalog membership can be
/// checked without an owner-status API; never present it as curation/review.
class OwnerRegistrationHistoryPanel extends ConsumerStatefulWidget {
  final String account;
  const OwnerRegistrationHistoryPanel({super.key, required this.account});

  @override
  ConsumerState<OwnerRegistrationHistoryPanel> createState() =>
      _OwnerRegistrationHistoryPanelState();
}

class _OwnerRegistrationHistoryPanelState
    extends ConsumerState<OwnerRegistrationHistoryPanel> {
  List<OwnerRegistrationRecord>? _items;
  String? _error;
  bool _loading = false;
  String? _checking;
  final Map<String, bool> _active = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reload();
    });
  }

  Future<void> _reload() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await ref
          .read(ownerRegistrationJournalProvider)
          .listFor(account: widget.account);
      if (mounted) setState(() => _items = rows);
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error =
                  'Local history could not be read. No records were reset or overwritten.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _checkCatalog(OwnerRegistrationRecord item) async {
    if (_checking != null) return;
    setState(() => _checking = item.attemptId);
    try {
      final catalog = await ref.read(faucetClientProvider).listTokens();
      if (!mounted) return;
      final present = FaucetOwnerTokenRegistration(
        id: item.requestId ?? item.attemptId,
        tokenId: item.tokenId,
        status: item.serverStatus ?? 'unknown',
        reason: item.reason,
      ).isInPublicCatalog(catalog, item.contractAddress);
      setState(() => _active[item.attemptId] = present);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to query the active public Faucet catalog.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _checking = null);
    }
  }

  @override
  Widget build(BuildContext context) => ScaviumCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Local registration history',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            TextButton(
              onPressed: _loading ? null : _reload,
              child: const Text('Refresh'),
            ),
          ],
        ),
        const Text(
          'Stored on this device for the selected account and chain. '
          'A saved response is not a live administrative status. A missing '
          'response is an uncertain outcome, not proof of rejection.',
        ),
        if (_loading) const LinearProgressIndicator(),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (_items?.isEmpty ?? false)
          const Text('No recorded registrations for this account.'),
        ...?_items?.map(
          (item) => Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(),
                Text(
                  '${item.symbol} · ${item.tokenId}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                SelectableText('Contract: ${item.contractAddress}'),
                SelectableText(
                  item.hasResponse
                      ? 'Faucet replied: ${item.serverStatus} · ${item.requestId}'
                      : 'No response recorded: outcome uncertain',
                ),
                if (item.reason.isNotEmpty) Text('Note: ${item.reason}'),
                Text('Attempt: ${item.createdAtUtc.toIso8601String()}'),
                OutlinedButton(
                  onPressed:
                      _checking != null ? null : () => _checkCatalog(item),
                  child: Text(
                    _checking == item.attemptId
                        ? 'Checking…'
                        : 'Check active public catalog',
                  ),
                ),
                if (_active.containsKey(item.attemptId))
                  Text(
                    _active[item.attemptId]!
                        ? 'Present in the active public catalog; not proof of curation.'
                        : 'Not in the active catalog. This does not imply rejection.',
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
