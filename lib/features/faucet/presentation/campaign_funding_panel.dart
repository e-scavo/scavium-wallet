import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_diagnostic.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:scavium_wallet/shared/widgets/scavium_card.dart';

/// The signed, read-only funding API is enabled by default in normal builds.
/// Disable only when targeting a Faucet backend without funding support:
///   --dart-define=FAUCET_FUNDING_API_6562_ENABLED=false
/// This does not start network requests automatically and never enables
/// deposit registration or transfers.
const fundingApi6562Deployed = bool.fromEnvironment(
  'FAUCET_FUNDING_API_6562_ENABLED',
  defaultValue: true,
);

/// Separate, OFF by default. Requires explicit *future* operator approval
/// after on-chain deposits exist and 6562 is operational. Never moves assets.
const fundingDepositRegistrationAuthorized = bool.fromEnvironment(
  'FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED',
  defaultValue: false,
);

/// Non-custodial display of the authoritative per-campaign funding ledger.
/// No global admin API, private key, or transfer destination is requested.
class CampaignFundingPanel extends ConsumerStatefulWidget {
  final String ownerAddress;
  final FaucetOwnerCampaign campaign;

  const CampaignFundingPanel({
    super.key,
    required this.ownerAddress,
    required this.campaign,
  });

  @override
  ConsumerState<CampaignFundingPanel> createState() =>
      _CampaignFundingPanelState();
}

class _CampaignFundingPanelState extends ConsumerState<CampaignFundingPanel> {
  bool _expanded = false;
  bool _busy = false;
  bool _acknowledgeConfirmed = false;
  bool _evidencePrepared = false;
  int _scopeRevision = 0;
  final Set<String> _submittedHashes = <String>{};
  String _asset = 'erc20';
  String? _note;
  FaucetCampaignDiagnostic? _diagnostic;
  FaucetCampaignFunding? _snapshot;
  int? _tokenDecimals;
  String? _tokenSymbol;
  final TextEditingController _txHash = TextEditingController();

  @override
  void didUpdateWidget(covariant CampaignFundingPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ownerAddress.toLowerCase() !=
            widget.ownerAddress.toLowerCase() ||
        oldWidget.campaign.id != widget.campaign.id ||
        oldWidget.campaign.tokenId != widget.campaign.tokenId ||
        oldWidget.campaign.budgetWei != widget.campaign.budgetWei ||
        oldWidget.campaign.updatedAt != widget.campaign.updatedAt ||
        oldWidget.campaign.enabled != widget.campaign.enabled) {
      // In-flight responses from a prior campaign revision must not be shown.
      _scopeRevision++;
      // A cached credit must not be used after a campaign mutation.
      _snapshot = null;
      _diagnostic = null;
      _note = null;
      _tokenDecimals = null;
      _tokenSymbol = null;
      _txHash.clear();
      _acknowledgeConfirmed = false;
      _evidencePrepared = false;
    }
  }

  @override
  void dispose() {
    _txHash.dispose();
    super.dispose();
  }

  /// Each call creates a *fresh* wallet challenge via the existing service.
  Future<void> _refresh() async {
    if (_busy || !fundingApi6562Deployed) return;
    final revision = _scopeRevision;
    setState(() {
      _busy = true;
      _diagnostic = null;
      _note = null;
      _snapshot = null; // Never show stale figures as an active balance.
    });
    try {
      final result = await ref
          .read(faucetOwnerRepositoryProvider)
          .campaignFunding(widget.ownerAddress, widget.campaign.id);
      if (!mounted || revision != _scopeRevision) return;
      if (result.tokenId != widget.campaign.tokenId ||
          result.enabled != widget.campaign.enabled) {
        throw const FaucetInvalidResponseError(
          'Funding snapshot differs from the selected campaign',
        );
      }

      int? decimals;
      String? symbol;
      // The public token catalog supplies ERC20 display precision. Failure
      // does not prevent showing exact base units; never assume 18 for others.
      try {
        final tokens = await ref.read(faucetClientProvider).listTokens();
        for (final token in tokens) {
          if (token.id == widget.campaign.tokenId &&
              token.type.toLowerCase() == 'erc20' &&
              token.decimals >= 0 &&
              token.decimals <= 36) {
            decimals = token.decimals;
            symbol = token.symbol;
            break;
          }
        }
      } catch (_) {
        // Snapshot remains authoritative; denomination remains base units.
      }
      if (!mounted || revision != _scopeRevision) return;
      setState(() {
        _snapshot = result;
        _tokenDecimals = decimals;
        _tokenSymbol = symbol;
      });
    } catch (error) {
      if (!mounted || revision != _scopeRevision) return;
      setState(() {
        _diagnostic = FaucetCampaignDiagnostic.fromError(error);
        if (error is FaucetException && error.statusCode == 404) {
          _note =
              error.code == 'campaign_not_found'
                  ? 'This campaign is unavailable for the selected owner. '
                      'Check the account and do not assume authorization.'
                  : 'Funding API unavailable or campaign not visible. Faucet '
                      '6562 may not yet be deployed; a 404 does not prove that '
                      'your existing campaign was deleted.';
        } else {
          _note =
              'Funding status could not be verified. No transfer or '
              'deposit registration was attempted.';
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  FaucetFundingDepositRequest _preparedEvidence() {
    return FaucetFundingDepositRequest(
      ownerAddress: widget.ownerAddress,
      campaignId: widget.campaign.id,
      asset: _asset,
      txHash: _txHash.text.trim(),
    )..validate();
  }

  void _prepareEvidence() {
    try {
      final evidence = _preparedEvidence();
      setState(() {
        _acknowledgeConfirmed = false;
        _evidencePrepared =
            !_submittedHashes.contains(evidence.txHash.toLowerCase());
        if (!_evidencePrepared) {
          _note =
              'This hash was already submitted in this panel. Reconcile '
              'the original transaction with Faucet before any further action.';
          return;
        }
        _note =
            'Prepared ${evidence.asset.toUpperCase()} transaction '
            'evidence for ${evidence.campaignId}. No transfer or credit '
            'request has been sent. The Faucet must independently verify '
            'the owner, token, receiver, receipt, and confirmation depth.';
      });
    } catch (_) {
      setState(() {
        _evidencePrepared = false;
        _acknowledgeConfirmed = false;
        _note =
            'Enter a canonical 0x-prefixed 32-byte transaction hash '
            'for an already confirmed transfer.';
      });
    }
  }

  /// Only reachable in a future separately authorized build. No retries,
  /// including after 409, timeout, 503 or an unknown outcome.
  Future<void> _register() async {
    if (_busy ||
        !fundingApi6562Deployed ||
        !fundingDepositRegistrationAuthorized ||
        !_evidencePrepared ||
        !_acknowledgeConfirmed) {
      return;
    }
    late final FaucetFundingDepositRequest request;
    try {
      request = _preparedEvidence();
    } catch (_) {
      _prepareEvidence();
      return;
    }
    final revision = _scopeRevision;
    final hash = request.txHash.toLowerCase();
    if (_submittedHashes.contains(hash)) return;
    setState(() {
      _submittedHashes.add(hash);
      _busy = true;
      _diagnostic = null;
      _note = null;
      _snapshot = null;
      _acknowledgeConfirmed = false;
      _evidencePrepared = false;
    });
    try {
      final result = await ref
          .read(faucetOwnerRepositoryProvider)
          .registerConfirmedFundingDeposit(request);
      if (!mounted || revision != _scopeRevision) return;
      if (result.tokenId != widget.campaign.tokenId ||
          result.campaignId != widget.campaign.id) {
        throw const FaucetInvalidResponseError(
          'Funding credit identity mismatch',
        );
      }
      setState(() {
        _snapshot =
            result.status == 'credited_chain_snapshot_pending'
                ? null
                : result.snapshot;
        _txHash.clear();
        _acknowledgeConfirmed = false;
        _note =
            result.status == 'credited_chain_snapshot_pending'
                ? 'Deposit credit committed. Live chain balance snapshot is '
                    'pending: DO NOT register the same transaction again.'
                : 'Faucet accepted the deposit credit. Verify the signed '
                    'funding snapshot separately before any activation.';
      });
    } catch (error) {
      if (!mounted || revision != _scopeRevision) return;
      setState(() {
        _diagnostic = FaucetCampaignDiagnostic.fromError(error);
        _note =
            error is FaucetException &&
                    error.code == 'funding_deposit_already_credited'
                ? 'The transaction was already credited. Do not retry; '
                    'consult a fresh funding snapshot.'
                : error is FaucetException &&
                    error.code == 'funding_deposit_unconfirmed'
                ? 'The transaction lacks required confirmations. Do not '
                    'retry automatically; verify the receipt first.'
                : 'Deposit registration outcome requires investigation. '
                    'Do not replay the POST or resend the transfer.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _token(BigInt amount) {
    final decimals = _tokenDecimals;
    if (decimals == null) return '$amount base units';
    return '${FaucetCampaignFunding.formatUnits(amount, decimals)} '
        '${_tokenSymbol ?? widget.campaign.tokenId}';
  }

  String _native(BigInt amount) =>
      '${FaucetCampaignFunding.formatUnits(amount, AppConfig.current.nativeDecimals)} '
      '${AppConfig.current.nativeSymbol}';

  Widget _metric(String label, String value, {String? note}) => SizedBox(
    width: 215,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 3),
          SelectableText(value, style: Theme.of(context).textTheme.titleSmall),
          if (note != null) ...[
            const SizedBox(height: 3),
            Text(note, style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    ),
  );

  Widget _summary(FaucetCampaignFunding f) {
    final funded = f.canDisplayFunded;
    final plan = FaucetCampaignFundingPlan.fromSnapshot(f);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Financing status: ${f.status} • '
          '${f.enabled ? 'enabled' : 'disabled'}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          funded
              ? 'Ledger reports enough currently available credit for '
                  'at least one claim; final permission is decided by Faucet.'
              : 'Do not activate or submit claims based on this panel. '
                  'Logical budget is not proof of available funds.',
        ),
        const SizedBox(height: 12),
        Text('Logical campaign budget: ${_token(f.budgetWei)}'),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: f.creditProgressPermille / 1000, // bounded UI only
          minHeight: 6,
        ),
        const SizedBox(height: 5),
        Text('Verified owner deposit credit: ${_token(f.tokenCreditedWei)}'),
        const Divider(height: 24),
        Text(
          'Full-budget funding estimate',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (plan == null)
          const Text(
            'A current finite-budget ledger is required to calculate funding targets.',
          )
        else ...[
          Wrap(
            spacing: 10,
            children: [
              _metric(
                'Budget gas reservation slots',
                plan.fullBudgetClaimSlots.toString(),
                note:
                    'Rounded up for gas policy, not the number of payable claims.',
              ),
              _metric(
                'Additional token credit target',
                _token(plan.tokenCreditShortfallWei),
              ),
              _metric(
                'Full-budget gas credit target',
                plan.fullBudgetGasTargetWei == null
                    ? 'Not available'
                    : _native(plan.fullBudgetGasTargetWei!),
              ),
              _metric(
                'Additional gas credit target',
                plan.gasCreditShortfallWei == null
                    ? 'Not available'
                    : _native(plan.gasCreditShortfallWei!),
              ),
            ],
          ),
          const Text(
            'Targets compare cumulative accredited deposits with the full-budget '
            'activation thresholds. They do not measure available credit, guarantee '
            'solvency, or authorize a transfer. Refresh the quote before any separate '
            'operator-approved funding. The owner also needs SCV for transaction fees.',
          ),
        ],
        const Divider(height: 24),
        Text(
          'ERC-20 campaign ledger',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Wrap(
          spacing: 10,
          children: [
            _metric('Credited', _token(f.tokenCreditedWei)),
            _metric('Pending / reserved', _token(f.tokenPendingWei)),
            _metric('Confirmed distributed', _token(f.tokenSpentWei)),
            _metric('Available campaign credit', _token(f.tokenAvailableWei)),
            _metric('Per claim', _token(f.perClaimWei)),
          ],
        ),
        const Divider(height: 24),
        Text(
          'Gas ledger (attributed SCV)',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Wrap(
          spacing: 10,
          children: [
            _metric('Gas credited', _native(f.gasCreditedWei)),
            _metric('Gas reserved / pending', _native(f.gasPendingWei)),
            _metric('Gas spent (receipts)', _native(f.gasSpentWei)),
            _metric('Gas available', _native(f.gasAvailableWei)),
            _metric(
              'Current gas price',
              f.currentGasPriceWei == null
                  ? 'Not available'
                  : '${f.currentGasPriceWei} wei / gas',
            ),
            _metric(
              'Next claim gas ceiling',
              f.nextClaimGasCeilingWei == null
                  ? 'Not available'
                  : _native(f.nextClaimGasCeilingWei!),
              note: 'Estimate only; not a guaranteed fee.',
            ),
          ],
        ),
        const Divider(height: 24),
        Text(
          'Claim capacity and solvency',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Wrap(
          spacing: 10,
          children: [
            _metric('Affordable claims', f.affordableClaims.toString()),
            _metric('Confirmed claims', f.claimsConfirmed.toString()),
            _metric('Pending claims', f.claimsPending.toString()),
            _metric(
              'Shared-account solvency',
              f.solvent ? 'Solvent now' : 'Not verified / insolvent',
            ),
            _metric(
              'Last credited deposit',
              f.latestDepositAt?.toIso8601String() ?? 'No credited deposit',
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Shared distributor balances (GLOBAL, not owner credit):',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        Wrap(
          spacing: 10,
          children: [
            _metric(
              'Distributor ERC-20 balance',
              f.distributorTokenBalanceWei == null
                  ? 'Not verified'
                  : _token(f.distributorTokenBalanceWei!),
            ),
            _metric(
              'Distributor native balance',
              f.distributorNativeBalanceWei == null
                  ? 'Not verified'
                  : _native(f.distributorNativeBalanceWei!),
            ),
          ],
        ),
        const Text(
          'Funds occupy a shared distributor account. These global balances '
          'are NOT a campaign reserve, escrow, or refundable balance. '
          'On-chain payouts remain subject to live backend solvency checks.',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ScaviumCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Campaign financing • ${widget.campaign.id}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            OutlinedButton(
              onPressed:
                  () => setState(() {
                    _expanded = !_expanded;
                    _diagnostic = null;
                  }),
              child: Text(_expanded ? 'Hide finances' : 'Funding details'),
            ),
          ],
        ),
        if (_expanded) ...[
          const SizedBox(height: 8),
          Text(
            'Owner-only. Chain ID ${AppConfig.current.chainId}. '
            'Viewing requires a fresh signed wallet challenge. '
            'No global admin privileges are used.',
          ),
          const SizedBox(height: 10),
          if (!fundingApi6562Deployed)
            const Text(
              'Funding API read-only consultation is disabled in this '
              'build. Rebuild without overrides to enable it (default), '
              'or use FAUCET_FUNDING_API_6562_ENABLED=true. '
              'The backend must support funding 6562 before consulting.',
            )
          else
            OutlinedButton.icon(
              onPressed: _busy ? null : _refresh,
              icon: const Icon(Icons.refresh),
              label: Text(_busy ? 'Signing / loading…' : 'Refresh funding'),
            ),
          const SizedBox(height: 8),
          if (_snapshot == null) ...[
            Text(
              'Logical budget (campaign listing): '
              '${widget.campaign.budgetWei ?? 'unknown'} base units. '
              'Accredited deposits, reservations, spending and available '
              'funds have NOT been verified.',
            ),
            const Text(
              'Financial state: awaiting a signed backend snapshot. '
              'Never infer zero funding from missing data or HTTP 404.',
            ),
          ] else
            _summary(_snapshot!),
          if (_diagnostic != null) ...[
            const SizedBox(height: 12),
            const Text('Safe request diagnostic:'),
            SelectableText(_diagnostic!.safeReport),
            TextButton.icon(
              onPressed:
                  () => Clipboard.setData(
                    ClipboardData(text: _diagnostic!.safeReport),
                  ),
              icon: const Icon(Icons.copy),
              label: const Text('Copy safe diagnostic'),
            ),
          ],
          if (_note != null) ...[const SizedBox(height: 8), Text(_note!)],
          const Divider(height: 28),
          Text(
            'Prepare confirmed deposit evidence (no on-chain transfer)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          const Text(
            'Faucet 6562 accepts only direct owner deposits to a separately '
            'verified distributor address. This signed snapshot does not '
            'contain a trusted transfer destination. Do not infer or hardcode '
            'the destination and do not transfer any assets yet.',
          ),
          const SizedBox(height: 8),
          DropdownButton<String>(
            value: _asset,
            items: const [
              DropdownMenuItem(
                value: 'erc20',
                child: Text('ERC-20 token transfer'),
              ),
              DropdownMenuItem(
                value: 'scv',
                child: Text('Native SCV gas transfer'),
              ),
            ],
            onChanged:
                _busy
                    ? null
                    : (v) => setState(() {
                      _asset = v ?? 'erc20';
                      _acknowledgeConfirmed = false;
                      _evidencePrepared = false;
                    }),
          ),
          TextField(
            controller: _txHash,
            enabled: !_busy,
            onChanged:
                (_) => setState(() {
                  _acknowledgeConfirmed = false;
                  _evidencePrepared = false;
                }),
            maxLength: 66,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Confirmed transaction hash (not yet sent)',
              hintText: '0x…',
              border: OutlineInputBorder(),
            ),
          ),
          OutlinedButton(
            onPressed: _busy ? null : _prepareEvidence,
            child: const Text('Validate evidence locally'),
          ),
          const SizedBox(height: 4),
          const Text(
            'The deposit API verifies an existing canonical confirmed '
            'transaction; it does not send tokens and never accepts a '
            'client-selected credit amount. A duplicate deposit returns '
            'HTTP 409. Never auto-replay after an uncertain result.',
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _acknowledgeConfirmed,
            onChanged:
                fundingApi6562Deployed &&
                        fundingDepositRegistrationAuthorized &&
                        _evidencePrepared &&
                        !_busy
                    ? (v) => setState(() => _acknowledgeConfirmed = v ?? false)
                    : null,
            title: const Text(
              'I have independently verified the confirmed direct deposit '
              'and have explicit operator authorization to register it.',
            ),
          ),
          FilledButton(
            onPressed:
                fundingApi6562Deployed &&
                        fundingDepositRegistrationAuthorized &&
                        _evidencePrepared &&
                        _acknowledgeConfirmed &&
                        !_busy
                    ? _register
                    : null,
            child: const Text('Register verified deposit with Faucet'),
          ),
          if (!fundingDepositRegistrationAuthorized)
            const Text(
              'Deposit registration is locked in this build. A future '
              'separately approved acceptance must explicitly enable '
              'FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED. No transfer, '
              'credit registration, campaign activation or claim is '
              'performed here.',
            ),
        ],
      ],
    ),
  );
}
