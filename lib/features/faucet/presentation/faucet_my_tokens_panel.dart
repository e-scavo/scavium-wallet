import 'package:scavium_wallet/features/faucet/domain/faucet_intent_6572.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_intent_service_6572.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_intent_ui_6572.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_repository.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_diagnostic.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_catalog_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_registration_reverify_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_registration_reverify_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_catalog.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_mutation.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';

class FaucetMyTokensPanel extends ConsumerStatefulWidget {
  final String owner;
  final void Function(String)? onCampaignForToken;
  const FaucetMyTokensPanel({
    super.key,
    required this.owner,
    this.onCampaignForToken,
  });
  @override
  ConsumerState<FaucetMyTokensPanel> createState() =>
      _FaucetMyTokensPanelState();
}

class _FaucetMyTokensPanelState extends ConsumerState<FaucetMyTokensPanel> {
  List<FaucetCatalogToken>? _tokens;
  List<FaucetOwnerRegistrationEntry>? _registrations;
  FaucetRegistrationReverifyRecord? _unresolvedReverify;
  int _tokensOffset = 0, _registrationsOffset = 0;
  bool _busy = false;
  bool _managedAdvertised = false;
  bool _registrationJournalVerified = false;
  String? _note;
  FaucetCampaignDiagnostic? _managedDiagnostic;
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
      _managedDiagnostic = null;
    });
    try {
      _requireCurrent();
      final rows = await ref
          .read(faucetOwnerCatalogRepositoryProvider)
          .myTokens(widget.owner, offset: offset);
      _requireCurrent();
      final advertised =
          rows.any((t) => t.ownerLifecycle?.managed == true) &&
          await ref
              .read(faucetOwnerRepositoryProvider)
              .client
              .ownerContract6572();
      _requireCurrent();
      if (mounted) {
        setState(() {
          _managedAdvertised = advertised;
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
      _registrationJournalVerified = false;
      _registrations = null;
    });
    try {
      _requireCurrent();
      final rows = await ref
          .read(faucetOwnerCatalogRepositoryProvider)
          .myRegistrations(widget.owner, offset: offset);
      _requireCurrent();
      setState(() {
        _registrations = rows;
        _registrationsOffset = offset;
      });
      try {
        final saved = await ref
            .read(faucetRegistrationReverifyServiceProvider)
            .saved(widget.owner);
        _requireCurrent();
        setState(() {
          _unresolvedReverify = saved;
          _registrationJournalVerified = true;
        });
      } catch (_) {
        _requireCurrent();
        setState(
          () =>
              _note =
                  'Registrations loaded; local re-verification journal unavailable. Reverify blocked.',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _registrations = null;
          _registrationJournalVerified = false;
          _note = ownerRegistrationReadDiagnostic(error);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Explicitly reconcile a previously sent reverify using only fresh signed
  /// GETs. Never replays the mutation, even when the response was lost.
  Future<void> _recoverReverify() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      _requireCurrent();
      final result = await ref
          .read(faucetRegistrationReverifyServiceProvider)
          .reconcile(widget.owner, assertCurrent: _requireCurrent);
      _requireCurrent();
      final saved = await ref
          .read(faucetRegistrationReverifyServiceProvider)
          .saved(widget.owner);
      _requireCurrent();
      if (!mounted) return;
      setState(() {
        _unresolvedReverify = saved;
        if (result != null && _registrations != null) {
          _registrations =
              _registrations!
                  .map((v) => v.id == result.id ? result : v)
                  .toList();
        }
        _note =
            result == null
                ? 'No unresolved re-verification journal for this owner.'
                : result.status == 'approved' && saved == null
                ? 'Original registration approved and recovered by signed GET. '
                    'No new mutation was sent. Reload tokens/public catalog.'
                : 'The existing registration is still ${result.status}. '
                    'Do not resend the operation; inspect Faucet diagnostics.';
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _note =
              'Read-only recovery unavailable or identity changed. '
              'The journal is retained; do not reverify again.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Human-only, exactly one POST to the persisted internal registration ID.
  Future<void> _reverify(FaucetOwnerRegistrationEntry selected) async {
    if (_busy || !_registrationJournalVerified || !selected.canReverify) return;
    _requireCurrent();
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Reverify existing pending registration?'),
            content: SizedBox(
              width: 540,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Only after Faucet 6571 is accepted in TESTNET and the owner '
                      'expressly authorizes this exact operation. It will sign a '
                      'NEW challenge and send ONE reverify, NOT another registration.',
                    ),
                    const SizedBox(height: 12),
                    SelectableText('Internal registration ID: ${selected.id}'),
                    SelectableText('Token ID: ${selected.tokenId}'),
                    SelectableText('Contract: ${selected.address}'),
                    Text('Token: ${selected.name} (${selected.symbol})'),
                    Text('Decimals: ${selected.decimals}'),
                    SelectableText('Amount wei: ${selected.amountWei}'),
                    SelectableText(
                      'Daily budget wei: ${selected.dailyBudgetWei}',
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'A timeout, HTTP 503 or lost response may follow a commit. '
                      'The immutable intent is saved before signing. '
                      'Recover by authenticated GET; NEVER submit again. '
                      'Original registration journal is preserved.',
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
                child: const Text('Authorize one reverify'),
              ),
            ],
          ),
    );
    if (confirm != true || !mounted) return;
    _requireCurrent();
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      final result = await ref
          .read(faucetRegistrationReverifyServiceProvider)
          .reverify(widget.owner, selected, assertCurrent: _requireCurrent);
      _requireCurrent();
      if (!mounted) return;
      setState(() {
        _unresolvedReverify = null;
        _registrations =
            _registrations
                ?.map((entry) => entry.id == result.id ? result : entry)
                .toList();
        _note =
            'Existing registration ${result.id} returned HTTP 200 '
            'approved (${result.reason}). No second registration. '
            'Verify owned tokens and public provisional catalog separately.';
      });
    } catch (error) {
      FaucetRegistrationReverifyRecord? saved;
      try {
        saved = await ref
            .read(faucetRegistrationReverifyServiceProvider)
            .saved(widget.owner);
      } catch (_) {
        // Preserve the original HTTP failure; secure storage itself may fail.
      }
      if (mounted) {
        setState(() {
          _unresolvedReverify = saved;
          final correlation =
              error is FaucetException && error.requestId != null
                  ? ' HTTP request ID: ${error.requestId}.'
                  : '';
          _note =
              saved == null
                  ? 'Reverify POST was not started (or secure preflight could '
                      'not be saved).$correlation Inspect the error and request '
                      'fresh authorization; no automatic retry.'
                  : 'Reverify outcome uncertain or rejected.$correlation '
                      'Do not retry; use read-only recovery of this same internal ID.';
        });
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

  Future<void> _managedTokenAction(
    FaucetCatalogToken token,
    bool enable,
  ) async {
    if (_busy) return;
    var submissionStarted = false;
    setState(() {
      _busy = true;
      _note = null;
      _managedDiagnostic = null;
    });
    try {
      _requireCurrent();
      final repo = ref.read(faucetOwnerRepositoryProvider);
      if (!await repo.client.ownerContract6572()) invalid6572();
      _requireCurrent();
      final lifecycle = token.ownerLifecycle;
      if (lifecycle == null ||
          !lifecycle.managed ||
          !lifecycle.can(
            enable ? 'can_request_enable' : 'can_request_disable',
          )) {
        invalid6572();
      }
      lifecycle.requireScope(widget.owner, AppConfig.current.chainId, token.id);
      final params = <String, String>{'expected_version': lifecycle.version};
      if (enable) {
        final candidates = <FaucetOwnerCampaign>[];
        for (var offset = 0; offset <= 10000; offset += 100) {
          final page = await repo.listCampaigns(
            widget.owner,
            limit: 100,
            offset: offset,
          );
          candidates.addAll(
            page.where(
              (c) =>
                  c.ownerLifecycle?.sameIdentity(lifecycle) == true &&
                  c.ownerLifecycle!.raw['token_resource_version'] ==
                      lifecycle.version &&
                  !c.ownerLifecycle!.can('campaign_enabled') &&
                  !c.ownerLifecycle!.can('administrative_hold') &&
                  c.ownerLifecycle!.can('can_fund'),
            ),
          );
          if (page.length < 100) break;
          if (offset == 10000) invalid6572();
        }
        _requireCurrent();
        if (candidates.isEmpty) {
          setState(
            () =>
                _note =
                    'No eligible draft campaign found. Create and fund a draft first. No activation was submitted.',
          );
          return;
        }
        if (!mounted) return;
        final chosen = await showDialog<FaucetOwnerCampaign>(
          context: context,
          builder:
              (ctx) => SimpleDialog(
                title: const Text('Choose a candidate campaign'),
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    child: Text(
                      'Funding and solvency will be checked after selection, before any authorization.',
                    ),
                  ),
                  for (final c in candidates)
                    SimpleDialogOption(
                      onPressed: () => Navigator.pop(ctx, c),
                      child: Text('${c.name} • ${c.id}'),
                    ),
                ],
              ),
        );
        if (chosen == null) return;
        _requireCurrent();
        final snapshot = await repo.campaignFunding(widget.owner, chosen.id);
        _requireCurrent();
        if (snapshot.ownerLifecycle?.version !=
            chosen.ownerLifecycle!.version) {
          setState(
            () =>
                _note =
                    'Campaign version changed. Reload the token and campaign before trying activation. No activation was submitted.',
          );
          return;
        }
        if (!snapshot.solvent || snapshot.affordableClaims < BigInt.one) {
          setState(
            () =>
                _note =
                    'The selected campaign does not currently have verified solvency and credit for one claim. Review its funding. No activation was submitted.',
          );
          return;
        }
        params.addAll({
          'campaign_id': chosen.id,
          'expected_campaign_version': chosen.ownerLifecycle!.version,
        });
      }
      final intent = OwnerIntent6572.forResource(
        audience: repo.client.baseUrl,
        identity: lifecycle,
        operation: enable ? 'token_enable_verified' : 'token_disable',
        resourceId: token.id,
        requestKey: newOwnerCampaignRequestKey(),
        parameters: params,
      );
      _requireCurrent();
      submissionStarted = true;
      final response = await ref
          .read(faucetIntentService6572Provider)
          .submit(
            intent,
            assertCurrent: _requireCurrent,
            confirm: (i) {
              _requireCurrent();
              return confirmIntent6572(context, i);
            },
          );
      if (!mounted) return;
      setState(
        () =>
            _note =
                response == null
                    ? 'No operation authorized. Recover the saved attempt.'
                    : 'Owner operation committed. Refresh tokens and campaigns.',
      );
      if (response != null) {
        setState(() => _busy = false);
        await _loadTokens(_tokensOffset);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _managedDiagnostic = FaucetCampaignDiagnostic.fromError(error);
          _note =
              submissionStarted
                  ? 'Owner operation outcome not verified. Recover the original saved operation before another authorization.'
                  : 'Activation/disable preflight failed. No activation or disable was submitted. Reload funding and capabilities.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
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
      if (_managedDiagnostic != null)
        ExpansionTile(
          title: const Text('Owner operation diagnostic (safe to share)'),
          children: [
            SelectableText(_managedDiagnostic!.safeReport),
            TextButton.icon(
              onPressed: () {
                final report = _managedDiagnostic?.safeReport;
                if (report != null) {
                  Clipboard.setData(ClipboardData(text: report));
                }
              },
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Copy safe diagnostic'),
            ),
          ],
        ),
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
                  if (token.ownerLifecycle != null)
                    Text(
                      'Owner lifecycle: ${token.ownerLifecycle!.state} • ${token.ownerLifecycle!.raw['reason']}',
                    ),
                  if (_managedAdvertised &&
                      token.ownerLifecycle?.can('can_create_draft') == true &&
                      widget.onCampaignForToken != null)
                    TextButton(
                      onPressed:
                          _busy
                              ? null
                              : () => widget.onCampaignForToken!(token.id),
                      child: const Text('Prepare managed campaign'),
                    ),
                  if (_managedAdvertised &&
                      token.ownerLifecycle?.can('can_request_enable') == true)
                    TextButton(
                      onPressed:
                          _busy ? null : () => _managedTokenAction(token, true),
                      child: const Text('Enable distribution (6572)'),
                    ),
                  if (_managedAdvertised &&
                      token.ownerLifecycle?.can('can_request_disable') == true)
                    TextButton(
                      onPressed:
                          _busy
                              ? null
                              : () => _managedTokenAction(token, false),
                      child: const Text('Disable distribution (6572)'),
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
      FaucetIntentRecoveryPanel6572(
        key: ValueKey('managed-${widget.owner}'),
        owner: widget.owner,
      ),
      const Divider(),
      OutlinedButton(
        onPressed: _busy ? null : () => _loadRegistrations(0),
        child: const Text('Load my registrations'),
      ),
      if (_unresolvedReverify != null) ...[
        const SizedBox(height: 8),
        Text(
          'Saved re-verification awaiting reconciliation for internal ID '
          '${_unresolvedReverify!.original.id}. No new reverify is permitted.',
        ),
        OutlinedButton(
          onPressed: _busy ? null : _recoverReverify,
          child: const Text('Recover saved reverify (read-only)'),
        ),
      ],
      if (_registrations != null) ...[
        if (_registrations!.isEmpty)
          const Text('No registrations on this page.'),
        for (final registration in _registrations!)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${registration.symbol} • ${registration.tokenId}'),
                  Text(
                    'Status: ${registration.status}'
                    '${registration.reason.isEmpty ? '' : ' • ${registration.reason}'}',
                  ),
                  SelectableText('Internal ID: ${registration.id}'),
                  if (registration.amountWei != null)
                    SelectableText('Amount wei: ${registration.amountWei}'),
                  if (registration.dailyBudgetWei != null)
                    SelectableText(
                      'Daily budget wei: ${registration.dailyBudgetWei}',
                    ),
                  if (registration.status == 'pending') ...[
                    const SizedBox(height: 4),
                    const Text(
                      'Pending is not publication. No reverify runs automatically.',
                    ),
                    OutlinedButton(
                      onPressed:
                          _busy ||
                                  !_registrationJournalVerified ||
                                  !registration.canReverify ||
                                  _unresolvedReverify != null
                              ? null
                              : () => _reverify(registration),
                      child: const Text(
                        'Reverify existing registration (6571)',
                      ),
                    ),
                    if (!registration.canReverify)
                      const Text(
                        'Exact registration economics unavailable; '
                        'reverify blocked. Reload after Faucet 6571.',
                      ),
                  ],
                ],
              ),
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
