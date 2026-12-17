import 'package:scavium_wallet/features/faucet/domain/faucet_intent_6572.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_intent_service_6572.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_intent_ui_6572.dart';
import 'package:flutter/material.dart';
import 'package:scavium_wallet/shared/widgets/exact_asset_amount.dart';
import 'package:flutter/services.dart';
import 'package:scavium_wallet/features/faucet/presentation/funding_amount_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_policy_6564.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_funding_recovery_service.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_funding_transfer_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_funding_transfer_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_transfer.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_funding_recovery_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_recovery.dart';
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

/// Optional build override, enabled normally. Availability is not permission:
/// a recent 6564 policy, verified receipt, journal and explicit consent gate
/// every registration. Funding broadcast is separately gated.
const fundingDepositRegistrationAuthorized = bool.fromEnvironment(
  'FAUCET_FUNDING_DEPOSIT_REGISTRATION_ENABLED',
  defaultValue: true,
);

/// Owner-scoped funding ledger and separately reviewed transfer/recovery flow.
/// No global admin API or private key is exposed to this widget.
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
  FaucetDepositPolicy? _verifiedPolicy;
  FaucetFundingQuote? _quote;
  FaucetFundingObservation? _observation;
  FaucetFundingRecoveryRecord? _retryRecord;
  FaucetFundingOwnerBalances? _ownerBalances;
  List<FaucetFundingRecoveryRecord>? _recoveryRecords;
  List<FaucetFundingTransferRecord>? _transferRecords;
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
      _verifiedPolicy = null;
      _quote = null;
      _snapshot = null;
      _diagnostic = null;
      _note = null;
      _tokenDecimals = null;
      _tokenSymbol = null;
      _observation = null;
      _ownerBalances = null;
      _recoveryRecords = null;
      _transferRecords = null;
      _txHash.clear();
      _acknowledgeConfirmed = false;
      _evidencePrepared = false;
      _retryRecord = null;
    }
  }

  @override
  void dispose() {
    _txHash.dispose();
    super.dispose();
  }

  /// Each call creates a *fresh* wallet challenge via the existing service.
  bool get _hasUnresolvedTransfer =>
      _transferRecords?.any((r) => r.unresolved) ?? false;

  Future<void> _refresh() async {
    if (_busy || !fundingApi6562Deployed) return;
    final revision = _scopeRevision;
    setState(() {
      _busy = true;
      _diagnostic = null;
      _note = null;
      _verifiedPolicy = null;
      _quote = null;
      _snapshot = null; // Never show stale figures as an active balance.
      _ownerBalances = null;
      _transferRecords = null;
      _observation = null;
      _evidencePrepared = false;
      _retryRecord = null;
      _acknowledgeConfirmed = false;
    });
    try {
      final result = await ref
          .read(faucetOwnerRepositoryProvider)
          .campaignFunding(widget.ownerAddress, widget.campaign.id);
      if (!mounted || revision != _scopeRevision) return;
      if (result.tokenId != widget.campaign.tokenId ||
          result.enabled != widget.campaign.enabled ||
          (widget.campaign.budgetWei != null &&
              result.budgetWei.toString() != widget.campaign.budgetWei)) {
        throw const FaucetInvalidResponseError(
          'Funding snapshot differs from the selected campaign',
        );
      }

      int? decimals;
      String? symbol;
      FaucetDepositPolicy? verified;
      // The public token catalog supplies ERC20 display precision. Failure
      // does not prevent showing exact base units; never assume 18 for others.
      try {
        final managed = result.ownerLifecycle;
        if (widget.campaign.ownerLifecycle?.managed == true &&
            (managed == null ||
                !managed.sameIdentity(widget.campaign.ownerLifecycle!) ||
                managed.version != widget.campaign.ownerLifecycle!.version)) {
          invalid6572();
        }
        final tokens =
            managed?.managed == true
                ? [
                  await ref
                      .read(faucetOwnerRepositoryProvider)
                      .resolveFundingToken(
                        widget.ownerAddress,
                        widget.campaign.tokenId,
                        lifecycle: managed,
                      ),
                ]
                : await ref.read(faucetClientProvider).listTokens();
        final matches =
            tokens.where((t) => t.id == widget.campaign.tokenId).toList();
        for (final token in matches) {
          if (matches.length == 1 &&
              token.type.toLowerCase() == 'erc20' &&
              token.decimals >= 0 &&
              token.decimals <= 36) {
            decimals = token.decimals;
            symbol = token.symbol;
            final policy = result.depositPolicy;
            if (policy != null && token.address != null) {
              if (managed?.managed == true &&
                  (!managed!.can('can_fund') ||
                      !policy.durable ||
                      !await ref
                          .read(faucetClientProvider)
                          .ownerContract6572())) {
                invalid6572();
              }
              if (policy.durable && managed?.managed != true) invalid6572();
              policy.requireScope(
                chain: AppConfig.current.chainId,
                campaign: widget.campaign.id,
                token: widget.campaign.tokenId,
                contract: token.address!,
                now: DateTime.now().toUtc(),
              );
              verified = policy;
            }
            break;
          }
        }
      } catch (_) {
        // Snapshot remains authoritative; denomination remains base units.
      }
      if (!mounted || revision != _scopeRevision) return;
      List<FaucetFundingTransferRecord>? savedTransfers;
      try {
        savedTransfers = await ref
            .read(faucetFundingTransferJournalProvider)
            .listFor(AppConfig.current.chainId, widget.ownerAddress);
      } catch (_) {
        // Financial snapshot remains useful; writing remains blocked.
      }
      if (!mounted || revision != _scopeRevision) return;
      setState(() {
        _transferRecords = savedTransfers;
        _snapshot = result;
        _verifiedPolicy = verified;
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

  Future<List<FaucetFundingRecoveryRecord>> _records(
    FaucetFundingRecoveryJournal journal,
  ) => journal.listFor(
    owner: widget.ownerAddress,
    chainId: AppConfig.current.chainId,
    campaignId: widget.campaign.id,
    tokenId: widget.campaign.tokenId,
  );

  Future<void> _loadRecovery() async {
    if (_busy) return;
    final revision = _scopeRevision;
    final journal = ref.read(faucetFundingRecoveryJournalProvider);
    final transfers = ref.read(faucetFundingTransferJournalProvider);
    final owner = widget.ownerAddress;
    setState(() => _busy = true);
    try {
      final rows = await _records(journal);
      if (!mounted || revision != _scopeRevision) return;
      final sent = await transfers.listFor(AppConfig.current.chainId, owner);
      if (!mounted || revision != _scopeRevision) return;
      setState(() {
        _recoveryRecords = rows;
        _transferRecords = sent;
      });
    } catch (_) {
      if (!mounted || revision != _scopeRevision) return;
      setState(() {
        _transferRecords = null;
        _note =
            'Recovery journal unavailable. Do not retry a deposit until reconciled.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _readOwnerBalances() async {
    if (_busy) return;
    final revision = _scopeRevision;
    setState(() {
      _busy = true;
      _ownerBalances = null;
    });
    try {
      final balances = await ref
          .read(faucetFundingRecoveryServiceProvider)
          .readBalances(
            owner: widget.ownerAddress,
            tokenId: widget.campaign.tokenId,
          );
      if (!mounted || revision != _scopeRevision) return;
      setState(() => _ownerBalances = balances);
    } catch (_) {
      if (!mounted || revision != _scopeRevision) return;
      setState(
        () =>
            _note =
                'Owner balances could not be verified. No transfer or deposit request was made.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _policyReady {
    final o = _observation;
    final p = o?.request.policy;
    if (o == null || p == null) return false;
    try {
      p.requireScope(
        chain: AppConfig.current.chainId,
        campaign: widget.campaign.id,
        token: widget.campaign.tokenId,
        contract: o.contractAddress,
        now: DateTime.now().toUtc(),
        asset: o.request.asset,
      );
      return o.confirmations >= p.minConfirmations &&
          o.observedRecipient?.toLowerCase() ==
              p.recipientFor(o.request.asset).toLowerCase();
    } on FaucetException {
      return false;
    }
  }

  bool _matchesEvidence(
    FaucetFundingObservation observation,
    FaucetFundingDepositRequest request,
  ) =>
      observation.chainId == AppConfig.current.chainId &&
      observation.tokenId == widget.campaign.tokenId &&
      observation.request.ownerAddress.toLowerCase() ==
          request.ownerAddress.toLowerCase() &&
      observation.request.campaignId == request.campaignId &&
      observation.request.asset == request.asset &&
      observation.request.txHash.toLowerCase() == request.txHash.toLowerCase();

  Future<void> _prepareEvidence() async {
    if (_busy) return;
    late final FaucetFundingDepositRequest evidence;
    try {
      evidence = _preparedEvidence();
    } catch (_) {
      setState(() {
        _evidencePrepared = false;
        _retryRecord = null;
        _observation = null;
        _acknowledgeConfirmed = false;
        _note =
            'Enter a canonical 0x-prefixed 32-byte transaction hash for an existing transfer.';
      });
      return;
    }
    if (_submittedHashes.contains(evidence.txHash.toLowerCase())) {
      setState(() {
        _evidencePrepared = false;
        _retryRecord = null;
        _observation = null;
        _acknowledgeConfirmed = false;
        _note =
            'This hash was already submitted in this panel. Reconcile the original transaction with Faucet before any further action.';
      });
      return;
    }
    final revision = _scopeRevision;
    final service = ref.read(faucetFundingRecoveryServiceProvider);
    final journal = ref.read(faucetFundingRecoveryJournalProvider);
    final transfers = ref.read(faucetFundingTransferJournalProvider);
    setState(() {
      _busy = true;
      _acknowledgeConfirmed = false;
      _evidencePrepared = false;
      _retryRecord = null;
      _observation = null;
      _note = null;
      _diagnostic = null;
    });
    try {
      final previous = await _records(journal);
      if (!mounted || revision != _scopeRevision) return;
      if (previous.any(
        (r) =>
            r.request.txHash.toLowerCase() == evidence.txHash.toLowerCase() &&
            r.submissionBlocked,
      )) {
        setState(() {
          _recoveryRecords = previous;
          _note =
              'This hash was previously submitted. Check the recovery journal and reconcile; never replay.';
        });
        return;
      }
      await transfers.requireRequest(
        evidence,
        AppConfig.current.chainId,
        widget.campaign.tokenId,
      );
      if (!mounted || revision != _scopeRevision) return;
      final observation = await service.inspect(
        request: evidence,
        tokenId: widget.campaign.tokenId,
      );
      if (!mounted || revision != _scopeRevision) return;
      if (!_matchesEvidence(observation, evidence)) {
        throw const FaucetException('Deposit observation scope mismatch');
      }
      await transfers.recordObservation(observation);
      final record = await journal.recordInspection(observation);
      if (!mounted || revision != _scopeRevision) return;
      final rows = await _records(journal);
      if (!mounted || revision != _scopeRevision) return;
      setState(() {
        _recoveryRecords = rows;
        _observation = observation;
        _evidencePrepared =
            !record.submissionBlocked &&
            observation.readyForRegistration &&
            observation.request.policy?.freshAt(DateTime.now().toUtc()) == true;
        _note =
            record.submissionBlocked
                ? 'Hash already submitted. Reconcile with Faucet; do not resend.'
                : !observation.confirmed
                ? 'Transaction not yet confirmed or not found. Saved for recovery; no transfer or credit request was sent.'
                : !observation.verifiedDestination
                ? 'Direct transfer observed on the configured chain. Recipient authorization and required confirmation depth are NOT established. Registration is blocked; this is not campaign credit.'
                : 'Verified confirmed transfer evidence prepared. Registration still requires explicit authorization.';
      });
    } catch (_) {
      if (!mounted || revision != _scopeRevision) return;
      setState(() {
        _observation = null;
        _evidencePrepared = false;
        _retryRecord = null;
        _note =
            'Deposit evidence could not be verified or saved. Check the transaction, campaign, chain and recovery journal. No credit request was sent.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Reconcile an earlier submission by exact hash, not aggregate balances.
  /// This action never submits a deposit or broadcasts a transaction.
  Future<void> _reconcilePreviousDeposit() async {
    if (_busy || !fundingApi6562Deployed) return;
    late final FaucetFundingDepositRequest request;
    try {
      request = _preparedEvidence();
    } catch (_) {
      setState(() {
        _note = 'Select the original saved deposit hash before reconciliation.';
      });
      return;
    }
    final revision = _scopeRevision;
    final chain = AppConfig.current.chainId;
    final hash = request.txHash.toLowerCase();
    final journal = ref.read(faucetFundingRecoveryJournalProvider);
    final transfers = ref.read(faucetFundingTransferJournalProvider);
    final repository = ref.read(faucetOwnerRepositoryProvider);
    final service = ref.read(faucetFundingRecoveryServiceProvider);
    if (!journal.acquireOperation(hash)) {
      setState(() => _note = 'A deposit operation is already in progress.');
      return;
    }
    void assertCurrent() {
      if (!mounted ||
          revision != _scopeRevision ||
          AppConfig.current.chainId != chain ||
          _txHash.text.trim().toLowerCase() != hash ||
          _asset != request.asset ||
          ref.read(appLockStateControllerProvider) ||
          ref
                  .read(walletControllerProvider)
                  .asData
                  ?.value
                  ?.activeAccount
                  .address
                  .toLowerCase() !=
              request.ownerAddress.toLowerCase()) {
        throw const FaucetException('Funding reconciliation context changed');
      }
    }

    setState(() {
      _busy = true;
      _quote = null;
      _evidencePrepared = false;
      _retryRecord = null;
      _acknowledgeConfirmed = false;
      _observation = null;
      _diagnostic = null;
      _note = null;
    });
    try {
      assertCurrent();
      final rows = await _records(journal);
      assertCurrent();
      final previous = rows.singleWhere(
        (r) =>
            r.request.txHash.toLowerCase() == hash &&
            r.request.asset == request.asset &&
            r.submissionBlocked,
      );
      final status = await repository.fundingDepositStatus(
        previous,
        assertCurrent: assertCurrent,
      );
      assertCurrent();
      if (status.credited) {
        final credited = await journal.reconcileCredited(previous, status);
        // Keep the durable credit even if a subsequent local write fails.
        await transfers.reconcileAcknowledgement(credited);
        await _ackManagedDeposit(credited, assertCurrent);
        assertCurrent();
        final updated = await _records(journal);
        final sent = await transfers.listFor(
          previous.chainId,
          previous.request.ownerAddress,
        );
        assertCurrent();
        setState(() {
          _recoveryRecords = updated;
          _transferRecords = sent;
          _snapshot = null;
          _verifiedPolicy = null;
          _note =
              'Faucet confirms this exact deposit is credited. Journals reconciled. '
              'Refresh funding; do not repeat the deposit or transfer.';
        });
        return;
      }
      if (previous.state != FaucetFundingRecoveryState.submittedUnknown) {
        throw const FaucetException(
          'Authoritative absence conflicts with a previous credit observation',
        );
      }
      // Independently re-inspect the ORIGINAL transfer and current policy.
      await transfers.requireRequest(
        request,
        previous.chainId,
        previous.tokenId,
      );
      assertCurrent();
      final observation = await service.inspect(
        request: request,
        tokenId: previous.tokenId,
      );
      assertCurrent();
      if (!_matchesEvidence(observation, request) ||
          !previous.matchesObservation(observation) ||
          observation.request.policy?.freshAt(DateTime.now().toUtc()) != true) {
        throw const FaucetException('Original deposit evidence changed');
      }
      await transfers.recordObservation(observation);
      assertCurrent();
      // Obtain an absence lookup again after potentially slow RPC inspection.
      // No durable retry permission is stored; only an audit event.
      final current = await repository.fundingDepositStatus(
        previous,
        assertCurrent: assertCurrent,
      );
      assertCurrent();
      if (current.credited) {
        final credited = await journal.reconcileCredited(previous, current);
        await transfers.reconcileAcknowledgement(credited);
        await _ackManagedDeposit(credited, assertCurrent);
        assertCurrent();
        final updated = await _records(journal);
        final sent = await transfers.listFor(
          previous.chainId,
          previous.request.ownerAddress,
        );
        assertCurrent();
        setState(() {
          _recoveryRecords = updated;
          _transferRecords = sent;
          _snapshot = null;
          _verifiedPolicy = null;
          _note =
              'Deposit credited while checking. Journals reconciled; do not repeat.';
        });
        return;
      }
      if (widget.campaign.ownerLifecycle?.managed == true) {
        final managed = ref.read(faucetIntentService6572Provider);
        final matches =
            (await managed.saved(request.ownerAddress))
                .where((r) => r.intent['request_key'] == 'deposit:$hash')
                .toList();
        if (matches.length == 1) {
          final op = await managed.recover(
            matches.single,
            assertCurrent: assertCurrent,
          );
          if (op['status'] != 'not_committed' || op['retry_eligible'] != true) {
            throw StateError('Deposit attempt remains active or committed');
          }
        } else if (matches.isNotEmpty) {
          invalid6572();
        }
      }
      final retry = await journal.recordNotCredited(previous, current);
      assertCurrent();
      final updated = await _records(journal);
      assertCurrent();
      setState(() {
        _recoveryRecords = updated;
        _retryRecord = retry;
        _observation = observation;
        _verifiedPolicy = observation.request.policy;
        _evidencePrepared = true;
        _note =
            'Faucet reports this exact hash is not credited. Original transfer '
            'verified. Review and explicitly authorize one manual deposit '
            'registration. No transfer or deposit was sent by this check.';
      });
    } catch (error) {
      if (!mounted || revision != _scopeRevision) return;
      setState(() {
        _retryRecord = null;
        _observation = null;
        _evidencePrepared = false;
        _diagnostic = FaucetCampaignDiagnostic.fromError(error);
        _note =
            'Deposit reconciliation could not be completed. Keep the original '
            'journal and hash. Do not resend or register until resolved.';
      });
    } finally {
      journal.releaseOperation(hash);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _ackManagedDeposit(
    FaucetFundingRecoveryRecord credited,
    void Function() assertCurrent,
  ) async {
    if (widget.campaign.ownerLifecycle?.managed != true) return;
    final service = ref.read(faucetIntentService6572Provider);
    final rows = await service.saved(credited.request.ownerAddress);
    final key = 'deposit:${credited.request.txHash.toLowerCase()}';
    final matches = rows.where((r) => r.intent['request_key'] == key).toList();
    if (matches.length != 1) throw StateError('Managed deposit intent missing');
    if (!matches.single.terminal) {
      await service.acknowledgeDeposit(
        matches.single,
        credited: BigInt.parse(credited.amountWei!),
        assertCurrent: assertCurrent,
      );
    }
  }

  Future<FaucetFundingDepositResult> _managedCredit(
    FaucetFundingObservation latest,
    FaucetFundingRecoveryRecord? previous,
    void Function() assertCurrent,
  ) async {
    final lifecycle = widget.campaign.ownerLifecycle;
    if (lifecycle == null || !lifecycle.managed) invalid6572();
    final request = latest.request;
    final policy = request.policy;
    lifecycle.requireScope(
      request.ownerAddress,
      AppConfig.current.chainId,
      latest.tokenId,
      campaignId: request.campaignId,
    );
    if (policy == null || !policy.durable) invalid6572();
    final saved = await ref
        .read(faucetFundingTransferJournalProvider)
        .listFor(latest.chainId, request.ownerAddress);
    final matches =
        saved
            .where(
              (r) => r.matchesRequest(request, latest.chainId, latest.tokenId),
            )
            .toList();
    if (matches.length != 1 ||
        matches.single.originPolicy == null ||
        matches.single.ownerLifecycle == null ||
        !matches.single.ownerLifecycle!.sameIdentity(lifecycle) ||
        !matches.single.originPolicy!.compatibleOrigin(policy, request.asset) ||
        !matches.single.matchesObservation(latest)) {
      invalid6572();
    }
    final origin = matches.single.originPolicy!;
    final intent = OwnerIntent6572.forResource(
      audience: ref.read(faucetClientProvider).baseUrl,
      identity: lifecycle,
      operation: 'funding_deposit',
      resourceId: request.campaignId,
      requestKey: 'deposit:${request.txHash.toLowerCase()}',
      parameters: {
        'asset': request.asset,
        'tx_hash': request.txHash.toLowerCase(),
        'origin_policy_id': origin.policyId!,
        'policy_id': policy.policyId!,
        'policy_revision': policy.revision,
        'policy_expires_at': policy.expiresAtRaw,
        'erc20_recipient': policy.erc20Recipient.toLowerCase(),
        'scv_recipient': policy.scvRecipient.toLowerCase(),
        'min_canonical_confirmations': '${policy.minConfirmations}',
      },
    );
    final service = ref.read(faucetIntentService6572Provider);
    final existing =
        (await service.saved(request.ownerAddress))
            .where((r) => r.intent['request_key'] == intent['request_key'])
            .toList();
    if (existing.length > 1 || existing.isNotEmpty && previous == null) {
      invalid6572();
    }
    // 6566 exact-hash read before any authorization, even first credit.
    final evidence = FaucetFundingRecoveryRecord.fromObservation(
      latest,
    ).withState(FaucetFundingRecoveryState.submittedUnknown);
    final repository = ref.read(faucetOwnerRepositoryProvider);
    final status = await repository.fundingDepositStatus(
      evidence,
      assertCurrent: assertCurrent,
    );
    if (status.credited) {
      throw StateError('Credit already persisted; reconcile original hash');
    }
    assertCurrent();
    final result = await service.submit(
      intent,
      recovery: existing.isEmpty ? null : existing.single,
      depositEvidence: {
        'origin_policy': origin.toJson(),
        'current_policy': policy.toJson(),
        'transfer': matches.single.toJson(),
        'observation': {
          'amount_wei': latest.amountWei!.toString(),
          'recipient': latest.observedRecipient,
          'nonce': latest.observedNonce,
          'confirmations': latest.confirmations,
          'block_hash': latest.observedBlockHash,
          'block_number': latest.observedBlockNumber,
          'observed_at': DateTime.now().toUtc().toIso8601String(),
        },
      },
      assertCurrent: assertCurrent,
      confirm: (i) {
        assertCurrent();
        return confirmIntent6572(
          context,
          i,
          observedDepositWei: latest.amountWei,
        );
      },
    );
    if (result == null) {
      throw StateError('Credit not authorized; recover saved attempt');
    }
    final ack = FaucetFundingDepositResult.fromCreatedResponse(
      result,
      request.campaignId,
    );
    // The 201 is not sufficient to resolve managed transfer evidence.
    final credited = await repository.fundingDepositStatus(
      evidence,
      assertCurrent: assertCurrent,
    );
    if (!credited.credited) {
      throw StateError('Managed credit has not been reconciled');
    }
    final rows = await service.saved(request.ownerAddress);
    final row = rows.singleWhere(
      (r) => r.intent['request_key'] == intent['request_key'],
    );
    await service.acknowledgeDeposit(
      row,
      credited: latest.amountWei!,
      assertCurrent: assertCurrent,
    );
    return ack;
  }

  /// Only reachable after explicit consent and a fresh verified 6564 policy.
  /// Re-read owner funding and the canonical transfer before journal/POST.
  Future<void> _register() async {
    final prepared = _observation;
    final retryRecord = _retryRecord;
    if (_busy ||
        !fundingApi6562Deployed ||
        !fundingDepositRegistrationAuthorized ||
        !_evidencePrepared ||
        !_acknowledgeConfirmed ||
        prepared == null ||
        !prepared.readyForRegistration ||
        !_policyReady) {
      return;
    }
    late final FaucetFundingDepositRequest request;
    try {
      request = _preparedEvidence();
    } catch (_) {
      await _prepareEvidence();
      return;
    }
    if (!_matchesEvidence(prepared, request)) return;
    final revision = _scopeRevision;
    final chain = AppConfig.current.chainId;
    final hash = request.txHash.toLowerCase();
    if (_submittedHashes.contains(hash) && retryRecord == null) return;
    final journal = ref.read(faucetFundingRecoveryJournalProvider);
    final transfers = ref.read(faucetFundingTransferJournalProvider);
    final service = ref.read(faucetFundingRecoveryServiceProvider);
    final repository = ref.read(faucetOwnerRepositoryProvider);
    if (!journal.acquireOperation(hash)) {
      setState(() => _note = 'A deposit operation is already in progress.');
      return;
    }
    void assertCurrent() {
      if (!mounted ||
          revision != _scopeRevision ||
          AppConfig.current.chainId != chain ||
          _txHash.text.trim().toLowerCase() != hash ||
          _asset != request.asset ||
          ref.read(appLockStateControllerProvider) ||
          ref
                  .read(walletControllerProvider)
                  .asData
                  ?.value
                  ?.activeAccount
                  .address
                  .toLowerCase() !=
              request.ownerAddress.toLowerCase()) {
        throw const FaucetException('Funding context changed; reconcile first');
      }
    }

    setState(() {
      _busy = true;
      _diagnostic = null;
      _note = null;
      _verifiedPolicy = null;
      _quote = null;
      _snapshot = null;
      _acknowledgeConfirmed = false;
      _evidencePrepared = false;
      _retryRecord = null;
      _observation = null;
    });
    FaucetFundingObservation? submitting;
    try {
      assertCurrent();
      await transfers.requireRequest(
        request,
        AppConfig.current.chainId,
        widget.campaign.tokenId,
      );
      if (!mounted || revision != _scopeRevision) return;
      final latest = await service.inspect(
        request: request,
        tokenId: widget.campaign.tokenId,
      );
      if (!mounted || revision != _scopeRevision) return;
      if (!_matchesEvidence(latest, request) ||
          !latest.readyForRegistration ||
          latest.request.policy == null ||
          prepared.request.policy?.sameInstruction(latest.request.policy!) !=
              true ||
          prepared.observedRecipient?.toLowerCase() !=
              latest.observedRecipient?.toLowerCase() ||
          prepared.amountWei != latest.amountWei ||
          prepared.contractAddress.toLowerCase() !=
              latest.contractAddress.toLowerCase()) {
        throw const FaucetException('Deposit evidence changed. Review again.');
      }
      await transfers.recordObservation(latest);
      if (retryRecord != null) {
        assertCurrent();
        final status = await repository.fundingDepositStatus(
          retryRecord,
          assertCurrent: assertCurrent,
        );
        assertCurrent();
        if (status.credited) {
          final credited = await journal.reconcileCredited(retryRecord, status);
          await transfers.reconcileAcknowledgement(credited);
          await _ackManagedDeposit(credited, assertCurrent);
          assertCurrent();
          final updated = await _records(journal);
          final sent = await transfers.listFor(
            retryRecord.chainId,
            retryRecord.request.ownerAddress,
          );
          assertCurrent();
          setState(() {
            _recoveryRecords = updated;
            _transferRecords = sent;
            _note = 'Deposit already credited in this scope. No POST sent.';
          });
          return;
        }
        await journal.beginReconciledSubmission(latest, retryRecord, status);
      } else {
        await journal.beginSubmission(latest);
      }
      // The durable uncertainty stays even if the screen closes here.
      submitting = latest;
      if (!mounted || revision != _scopeRevision) return;
      _submittedHashes.add(hash);
      final result =
          widget.campaign.ownerLifecycle?.managed == true
              ? await _managedCredit(latest, retryRecord, assertCurrent)
              : await repository.registerConfirmedFundingDeposit(
                latest.request,
                assertCurrent: assertCurrent,
              );
      if (result.tokenId != latest.tokenId ||
          result.campaignId != request.campaignId) {
        throw const FaucetInvalidResponseError(
          'Funding credit identity mismatch',
        );
      }
      final pending = result.status == 'credited_chain_snapshot_pending';
      final creditState =
          pending
              ? FaucetFundingRecoveryState.creditedSnapshotPending
              : FaucetFundingRecoveryState.credited;
      await journal.acknowledge(latest, creditState);
      var transferLinked = true;
      try {
        await transfers.reconcileAcknowledgement(
          FaucetFundingRecoveryRecord.fromObservation(
            latest,
          ).withState(creditState),
        );
      } catch (_) {
        // The backend credit was already acknowledged. Do not turn it into
        // a failed POST or replay it; operator review must resolve the journals.
        transferLinked = false;
      }
      if (!mounted || revision != _scopeRevision) return;
      final rows = await _records(journal);
      if (!mounted || revision != _scopeRevision) return;
      setState(() {
        _recoveryRecords = rows;
        _snapshot = pending ? null : result.snapshot;
        _txHash.clear();
        _note =
            !transferLinked
                ? 'Deposit credit committed. Secure transfer journal needs operator reconciliation. DO NOT repeat the transfer or deposit.'
                : pending
                ? 'Deposit credit committed. Live chain balance snapshot is pending: DO NOT register the same transaction again.'
                : 'Faucet accepted the deposit credit. Verify the signed funding snapshot separately before any activation.';
        _transferRecords = null;
      });
    } catch (error) {
      var definiteRejectionRecorded = false;
      if (submitting != null &&
          widget.campaign.ownerLifecycle?.managed != true &&
          retryRecord == null &&
          error is FaucetException &&
          error.statusCode == 409 &&
          const {
            'funding_policy_stale',
            'funding_deposit_unconfirmed',
          }.contains(error.code)) {
        try {
          await journal.rejectWithoutCredit(submitting);
          _submittedHashes.remove(hash);
          definiteRejectionRecorded = true;
        } catch (_) {
          // If persistence failed, preserve the uncertainty barrier.
        }
      }
      if (submitting != null &&
          error is FaucetException &&
          error.statusCode == 422 &&
          error.code == 'funding_deposit_invalid') {
        try {
          await journal.recordInvalidRejection(submitting);
        } catch (_) {
          // Existing durable uncertainty remains fail-closed.
        }
      }
      if (submitting != null &&
          error is FaucetException &&
          error.statusCode == 409 &&
          error.code == 'funding_deposit_already_credited') {
        try {
          await journal.acknowledge(
            submitting,
            FaucetFundingRecoveryState.alreadyCredited,
          );
        } catch (_) {
          // Existing durable submittedUnknown remains fail-closed.
        }
      }
      if (!mounted || revision != _scopeRevision) return;
      setState(() {
        _diagnostic = FaucetCampaignDiagnostic.fromError(error);
        _note =
            submitting == null
                ? 'Evidence or journal not verified; no deposit POST attempted.'
                : error is FaucetException &&
                    error.code == 'funding_deposit_already_credited'
                ? 'The hash is already credited; attribution is not verified. Reconcile this exact hash with Faucet.'
                : error is FaucetException &&
                    error.statusCode == 422 &&
                    error.code == 'funding_deposit_invalid'
                ? 'Faucet rejected deposit evidence (422). The original hash '
                    'remains blocked. Use Reconcile previous deposit with Faucet '
                    'after the rejection has been investigated. Do not resend.'
                : definiteRejectionRecorded
                ? 'Faucet explicitly rejected the credit (409). Refresh funding, re-inspect the same hash and obtain new consent before a manual registration. Never resend the transfer.'
                : 'Deposit registration outcome requires investigation. Do not replay the POST or resend the transfer.';
      });
    } finally {
      journal.releaseOperation(hash);
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _fundingPolicyDetails() {
    final p = _verifiedPolicy;
    if (p == null) {
      return const Text(
        'Authorized destination not verified. Refresh signed funding and catalog; no transfer.',
      );
    }
    return ExpansionTile(
      initiallyExpanded: true,
      tilePadding: EdgeInsets.zero,
      title: Text(
        p.freshAt(DateTime.now().toUtc())
            ? 'Authorized funding policy (6564)'
            : 'Expired funding policy — refresh',
      ),
      children: [
        SelectableText(
          'Chain ID: ${p.chainId}\nCampaign: ${p.campaignId}\n'
          'Token: ${p.tokenId}\nERC-20 contract: ${p.tokenContract}\n'
          'ERC-20 recipient: ${p.erc20Recipient}\nSCV recipient: ${p.scvRecipient}\n'
          'Confirmations: ${p.minConfirmations}\n'
          'ERC-20 credit allowed: ${p.canCreditErc20}\nSCV credit allowed: ${p.canCreditScv}\n'
          'Direct transfers only: ${p.directTransfersOnly}\n'
          'Revision: ${p.revision}\nExpires (UTC): ${p.expiresAtRaw}',
        ),
        const Text(
          'Policy is time-limited. Refresh before review or registration. No spending authorization is implied.',
        ),
      ],
    );
  }

  Future<void> _prepareQuote(String asset) async {
    if (_busy || _verifiedPolicy == null) return;
    final reviewed = _verifiedPolicy!;
    final revision = _scopeRevision;
    final repository = ref.read(faucetOwnerRepositoryProvider);
    final client = ref.read(faucetClientProvider);
    final rpc = ref.read(scaviumRpcServiceProvider);
    final owner = widget.ownerAddress;
    final campaign = widget.campaign.id;
    final token = widget.campaign.tokenId;
    setState(() {
      _busy = true;
      _quote = null;
      _note = null;
      _verifiedPolicy = null;
      _evidencePrepared = false;
      _retryRecord = null;
      _acknowledgeConfirmed = false;
      _observation = null;
    });
    try {
      final snapshot = await repository.campaignFunding(owner, campaign);
      final policy = snapshot.depositPolicy;
      if (policy == null ||
          !reviewed.sameInstruction(policy) ||
          snapshot.tokenId != token ||
          snapshot.enabled != widget.campaign.enabled ||
          (widget.campaign.budgetWei != null &&
              snapshot.budgetWei.toString() != widget.campaign.budgetWei)) {
        throw const FaucetException(
          'Funding instruction changed; refresh and review again.',
        );
      }
      final lifecycle = snapshot.ownerLifecycle;
      if (widget.campaign.ownerLifecycle?.managed == true &&
          (lifecycle == null ||
              !lifecycle.sameIdentity(widget.campaign.ownerLifecycle!) ||
              lifecycle.version != widget.campaign.ownerLifecycle!.version)) {
        invalid6572();
      }
      if (lifecycle?.managed == true &&
          (!lifecycle!.can('can_fund') ||
              !policy.durable ||
              !await client.ownerContract6572())) {
        invalid6572();
      }
      if (policy.durable && lifecycle?.managed != true) invalid6572();
      final tokens =
          lifecycle?.managed == true
              ? [
                await repository.resolveFundingToken(
                  owner,
                  token,
                  lifecycle: lifecycle,
                ),
              ]
              : await client.listTokens();
      final matches =
          tokens.where((t) => t.id == token && t.type == 'erc20').toList();
      if (matches.length != 1 ||
          matches.single.address == null ||
          await client.claimChainId() != AppConfig.current.chainId) {
        throw const FaucetException('Token or network cannot be verified.');
      }
      policy.requireScope(
        chain: AppConfig.current.chainId,
        campaign: campaign,
        token: token,
        contract: matches.single.address!,
        now: DateTime.now().toUtc(),
        asset: asset,
      );
      final plan = FaucetCampaignFundingPlan.fromSnapshot(snapshot);
      var amount =
          asset == 'erc20'
              ? plan?.tokenCreditShortfallWei
              : plan?.gasCreditShortfallWei;
      if (lifecycle?.managed == true) {
        if (!mounted || revision != _scopeRevision) return;
        // Planning suggestions are not authorization. Both remain editable.
        final nextShortfall =
            FaucetCampaignFundingPlan.nextClaimCreditShortfall(snapshot, asset);
        final chosen = await showDialog<BigInt>(
          context: context,
          builder:
              (_) => FundingAmountDialog(
                asset: asset,
                fullBudgetShortfall: amount,
                nextClaimShortfall: nextShortfall,
                decimals:
                    asset == 'erc20'
                        ? matches.single.decimals
                        : AppConfig.current.nativeDecimals,
                symbol:
                    asset == 'erc20'
                        ? matches.single.symbol
                        : AppConfig.current.nativeSymbol,
              ),
        );
        if (!mounted || revision != _scopeRevision) return;
        if (chosen == null) {
          // Cancel is read-only. Reuse only the fresh, verified scoped policy.
          if (policy.freshAt(DateTime.now().toUtc())) {
            setState(() {
              _snapshot = snapshot;
              _verifiedPolicy = policy;
            });
          }
          return;
        }
        amount = chosen;
      }
      if (amount == null || amount <= BigInt.zero) {
        throw const FaucetException(
          'No positive current funding shortfall to prepare.',
        );
      }
      if (!mounted || revision != _scopeRevision) return;
      final quote = await rpc.quoteFaucetFunding(
        owner: owner,
        policy: policy,
        asset: asset,
        amountWei: amount,
      );
      if (!mounted || revision != _scopeRevision) return;
      setState(() {
        _snapshot = snapshot;
        _verifiedPolicy = policy;
        _quote = quote;
        _tokenDecimals = matches.single.decimals;
        _tokenSymbol = matches.single.symbol;
      });
    } catch (error) {
      if (!mounted || revision != _scopeRevision) return;
      setState(() {
        _diagnostic = FaucetCampaignDiagnostic.fromError(error);
        _note =
            'Cannot prepare funding quote. Refresh funding and check owner balances; no transfer attempted.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reviewFundingTransfer() async {
    final quote = _quote;
    final policy = _verifiedPolicy;
    final snapshot = _snapshot;
    if (_busy ||
        !fundingApi6562Deployed ||
        !faucetFundingTransferEnabled ||
        quote == null ||
        policy == null ||
        snapshot == null) {
      return;
    }
    final revision = _scopeRevision;
    final owner = widget.ownerAddress;
    final intent = FaucetFundingTransferIntent(
      quote: quote,
      policy: policy,
      chainId: AppConfig.current.chainId,
      campaignId: widget.campaign.id,
      tokenId: widget.campaign.tokenId,
      contractAddress: policy.tokenContract,
      budgetWei: snapshot.budgetWei,
      perClaimWei: snapshot.perClaimWei,
      enabled: snapshot.enabled,
      ownerLifecycle:
          snapshot.ownerLifecycle?.managed == true
              ? snapshot.ownerLifecycle
              : null,
    );
    void assertCurrent() {
      if (!mounted ||
          revision != _scopeRevision ||
          ref.read(appLockStateControllerProvider) ||
          ref
                  .read(walletControllerProvider)
                  .asData
                  ?.value
                  ?.activeAccount
                  .address
                  .toLowerCase() !=
              owner.toLowerCase() ||
          _quote != quote ||
          _verifiedPolicy != policy) {
        throw StateError('Funding review context changed');
      }
    }

    setState(() {
      _busy = true;
      _note = null;
      _diagnostic = null;
    });
    try {
      intent.validate(DateTime.now().toUtc());
      assertCurrent();
      final transferJournal = ref.read(faucetFundingTransferJournalProvider);
      final saved = await transferJournal.listFor(intent.chainId, owner);
      assertCurrent();
      setState(() => _transferRecords = saved);
      if (saved.any((record) => record.unresolved)) {
        setState(() {
          _quote = null;
          _note =
              'Unresolved funding transfer. Reconcile its original hash and '
              'credit before another transfer.';
        });
        return;
      }
      final transferService = ref.read(faucetFundingTransferServiceProvider);
      if (!mounted) {
        return;
      }
      final confirmed = await showDialog<bool>(
        context: context,
        builder:
            (dialogContext) => AlertDialog(
              title: const Text('Authorize one TESTNET funding transfer'),
              content: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SelectableText(
                      'Chain ID: ${intent.chainId}\n'
                      'Campaign: ${intent.campaignId}\n'
                      'Token: ${intent.tokenId}\n'
                      'Asset: ${quote.asset.toUpperCase()}\n'
                      'Owner: $owner\n'
                      'Recipient: ${quote.recipient}\n'
                      'Contract: ${intent.contractAddress}',
                    ),
                    if (quote.asset == 'erc20' && _tokenDecimals == null)
                      SelectableText('Amount: ${quote.amountWei} base units')
                    else
                      ExactAssetAmount(
                        prefix: 'Amount: ',
                        units: quote.amountWei,
                        decimals:
                            quote.asset == 'erc20'
                                ? _tokenDecimals!
                                : AppConfig.current.nativeDecimals,
                        symbol:
                            quote.asset == 'erc20'
                                ? (_tokenSymbol ?? widget.campaign.tokenId)
                                : AppConfig.current.nativeSymbol,
                        selectable: true,
                      ),
                    SelectableText('Exact base units: ${quote.amountWei}'),
                    ExactAssetAmount(
                      prefix: 'Maximum transfer fee: ',
                      units: quote.feeWei,
                      decimals: AppConfig.current.nativeDecimals,
                      symbol: AppConfig.current.nativeSymbol,
                      selectable: true,
                    ),
                    SelectableText(
                      'Gas limit: ${quote.gasLimit}\n'
                      'Gas price: ${quote.gasPriceWei} wei\n'
                      'Revision: ${quote.revision}\n'
                      'Expires: ${quote.expiresAtRaw}\n\n'
                      'This moves funds to the shared Faucet distributor; it is not a credit, '
                      'refund or escrow. There is no owner withdrawal API; a hold or rotation may require supervised resolution. Only proceed with explicit operator authorization. '
                      'A signed hash will be saved before the single broadcast. '
                      'Never send again when the result is uncertain. Registration is separate.',
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Authorize and send once'),
                ),
              ],
            ),
      );
      if (confirmed != true || !mounted) return;
      assertCurrent();
      final record = await transferService.sendReviewed(
        intent,
        assertCurrent: assertCurrent,
      );
      if (!mounted || revision != _scopeRevision) return;
      setState(() {
        _asset = record.asset;
        _txHash.text = record.txHash;
        _quote = null;
        _verifiedPolicy = null;
        _snapshot = null;
        _ownerBalances = null;
        _observation = null;
        _evidencePrepared = false;
        _retryRecord = null;
        _acknowledgeConfirmed = false;
        _transferRecords = null;
        _note =
            'Funding transfer submitted. Saved hash: ${record.txHash}. '
            'Validate evidence locally when confirmed; no deposit was registered.';
      });
    } catch (error) {
      if (!mounted || revision != _scopeRevision) return;
      List<FaucetFundingTransferRecord>? saved;
      try {
        saved = await ref
            .read(faucetFundingTransferJournalProvider)
            .listFor(intent.chainId, owner);
      } catch (_) {
        // A missing journal cannot permit sending.
      }
      if (!mounted || revision != _scopeRevision) return;
      setState(() {
        _quote = null;
        _verifiedPolicy = null;
        _observation = null;
        _evidencePrepared = false;
        _retryRecord = null;
        _acknowledgeConfirmed = false;
        _transferRecords = saved;
        if (error is FaucetFundingTransferUncertain) {
          _asset = quote.asset;
          _txHash.text = error.hash;
          _note =
              'Funding outcome uncertain. Original hash: ${error.hash}. '
              'Load recovery journal and inspect; never send again.';
        } else if (saved?.any((record) => record.unresolved) == true) {
          _note =
              'Unresolved funding transfer. Reconcile the original hash and '
              'credit before another transfer.';
        } else {
          _note =
              'Funding transfer not accepted for sending. Refresh funding '
              'and load recovery journal before a new review.';
        }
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

  Widget _metric(String label, String value, {String? note}) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 215),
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
          key: const ValueKey('funding-token-credit-progress'),
          semanticsLabel: 'Cumulative token funding toward campaign budget',
          value: f.creditProgressPermille / 1000, // bounded UI only
          minHeight: 6,
        ),
        const SizedBox(height: 5),
        Text('Verified owner deposit credit: ${_token(f.tokenCreditedWei)}'),
        const SizedBox(height: 12),
        Text(
          'Estimated full-budget gas credit: ${plan?.fullBudgetGasTargetWei == null ? 'Not available' : _native(plan!.fullBudgetGasTargetWei!)}',
        ),
        if (plan?.fullBudgetGasTargetWei != null) ...[
          const SizedBox(height: 6),
          LinearProgressIndicator(
            key: const ValueKey('funding-gas-credit-progress'),
            value:
                FaucetCampaignFunding.progressPermille(
                  f.gasCreditedWei,
                  plan!.fullBudgetGasTargetWei!,
                ) /
                1000,
            minHeight: 6,
            semanticsLabel:
                'Cumulative gas funding toward estimated full budget',
          ),
        ],
        const SizedBox(height: 5),
        Text('Verified gas deposit credit: ${_native(f.gasCreditedWei)}'),
        const Text(
          'Both bars show cumulative deposits, not remaining spendable credit.',
        ),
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
            'planning targets. Managed campaigns can be activated with partial funding if Faucet permits. These targets do not measure available credit, guarantee '
            'solvency, or authorize a transfer. Refresh the quote before any separate '
            'operator-approved funding. The owner also needs SCV for transaction fees.',
          ),
        ],
        const Divider(height: 24),
        Wrap(
          spacing: 10,
          children: [
            _metric('Available campaign credit', _token(f.tokenAvailableWei)),
            _metric('Distributed token credit', _token(f.tokenSpentWei)),
            _metric('Available gas credit', _native(f.gasAvailableWei)),
            _metric('Gas consumed', _native(f.gasSpentWei)),
            _metric('Confirmed claims', f.claimsConfirmed.toString()),
            _metric('Affordable claims', f.affordableClaims.toString()),
          ],
        ),
        Text('Next step', style: Theme.of(context).textTheme.titleMedium),
        Text(
          plan == null
              ? 'Refresh and verify the funding snapshot.'
              : f.canDisplayFunded && f.ownerLifecycle?.managed == true
              ? (f.enabled
                  ? 'At least one claim is financially supported now. No additional deposit is required for that claim; Faucet checks admission separately.'
                  : (f.ownerLifecycle!.can('distribution_enabled')
                      ? 'At least one claim is financially supported. Review separate campaign activation; full-budget funding is optional for managed activation.'
                      : 'At least one claim is financially supported. Review token distribution activation first, then separate campaign activation.'))
              : plan.tokenCreditShortfallWei > BigInt.zero
              ? 'Review the ERC-20 credit target, owner balance and current authorized policy.'
              : plan.gasCreditShortfallWei == null
              ? 'Refresh the gas quote; no SCV target is available.'
              : plan.gasCreditShortfallWei! > BigInt.zero
              ? 'Review the separate SCV credit target, owner balance and current authorized policy.'
              : 'Reconcile credited deposits, available funds and solvency with Faucet. Activation requires separate authorization.',
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text(
            'Advanced ledger, exact base units and shared balances',
          ),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                    _metric(
                      'Available campaign credit',
                      _token(f.tokenAvailableWei),
                    ),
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
                      f.latestDepositAt?.toIso8601String() ??
                          'No credited deposit',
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

                const Divider(),
                SelectableText(
                  'Exact base units (wei):\n'
                  'Budget: ${f.budgetWei}\n'
                  'Token credited / pending / spent / available: '
                  '${f.tokenCreditedWei} / ${f.tokenPendingWei} / ${f.tokenSpentWei} / ${f.tokenAvailableWei}\n'
                  'Gas credited / pending / spent / available: '
                  '${f.gasCreditedWei} / ${f.gasPendingWei} / ${f.gasSpentWei} / ${f.gasAvailableWei}\n'
                  'Per claim: ${f.perClaimWei}\n'
                  'Gas ceiling: ${f.nextClaimGasCeilingWei ?? "Not verified"}\n'
                  'Global token / native: ${f.distributorTokenBalanceWei ?? "Not verified"} / ${f.distributorNativeBalanceWei ?? "Not verified"}',
                ),
              ],
            ),
          ],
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
            'Funding preparation',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const Text(
            'Step 1: refresh the signed ledger and review exact ERC-20 and SCV credit targets separately.',
          ),
          const Text(
            'Step 2: check owner balances. The transfer fee is separate from SCV credit for future claims.',
          ),
          OutlinedButton.icon(
            onPressed: _busy ? null : _readOwnerBalances,
            icon: const Icon(Icons.account_balance_wallet_outlined),
            label: const Text('Read owner balances'),
          ),
          if (_ownerBalances != null) ...[
            SelectableText(
              'Owner ERC-20 balance: ${_ownerBalances!.decimals == null ? '${_ownerBalances!.tokenWei} base units' : '${FaucetCampaignFunding.formatUnits(_ownerBalances!.tokenWei, _ownerBalances!.decimals!)} ${_ownerBalances!.symbol ?? widget.campaign.tokenId}'}',
            ),
            SelectableText(
              'Owner SCV balance: ${_native(_ownerBalances!.nativeWei)}',
            ),
            SelectableText(
              'Token contract: ${_ownerBalances!.contractAddress}',
            ),
          ],
          _fundingPolicyDetails(),
          const Text(
            'Step 3: prepare one asset at a time. Resolve its saved hash and credit before another funding transfer.',
          ),
          const Text(
            faucetFundingTransferEnabled
                ? 'Prepare a quote, then separately authorize one transfer. Registration is never automatic.'
                : 'Transfer preparation is read-only in this build. Guided broadcast is disabled by configuration.',
          ),
          if (_hasUnresolvedTransfer)
            const Text(
              'Unresolved funding transfer. Reconcile the original hash and '
              'credit before preparing another transfer.',
            )
          else if (_transferRecords == null && _verifiedPolicy != null)
            const Text(
              'Load the recovery journal before authorizing a transfer.',
            ),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed:
                    _busy || _hasUnresolvedTransfer || _verifiedPolicy == null
                        ? null
                        : () => _prepareQuote('erc20'),
                child: const Text('Prepare ERC-20 funding quote'),
              ),
              OutlinedButton(
                onPressed:
                    _busy || _hasUnresolvedTransfer || _verifiedPolicy == null
                        ? null
                        : () => _prepareQuote('scv'),
                child: const Text('Prepare SCV funding quote'),
              ),
            ],
          ),
          if (_quote != null) ...[
            SelectableText(
              'Prepared ${_quote!.asset.toUpperCase()} transfer (not sent)\n'
              'Owner: ${_quote!.owner}\n'
              'Recipient: ${_quote!.recipient}\n'
              'Amount: ${_quote!.asset == "erc20" ? _token(_quote!.amountWei) : _native(_quote!.amountWei)}\n'
              'Estimated transfer fee: ${_native(_quote!.feeWei)}\n'
              'Gas limit estimate: ${_quote!.gasLimit}\n'
              'Policy revision: ${_quote!.revision}\n'
              'Expires: ${_quote!.expiresAtRaw}\n'
              'Refresh before any authorized transfer; this quote is not a guarantee.',
            ),
            FilledButton(
              onPressed:
                  _busy ||
                          !faucetFundingTransferEnabled ||
                          _hasUnresolvedTransfer ||
                          _transferRecords == null ||
                          _verifiedPolicy?.freshAt(DateTime.now().toUtc()) !=
                              true
                      ? null
                      : _reviewFundingTransfer,
              child: const Text('Review and send funding transfer'),
            ),
          ],
          const Divider(height: 28),
          Text(
            'Recover existing deposit evidence (no on-chain transfer)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          const Text(
            'Faucet accepts only confirmed direct owner deposits. Inspect an existing '
            'transaction without sending funds. A decoded recipient is NOT a trusted '
            'destination; verify it against the fresh owner policy.',
          ),
          const SizedBox(height: 8),
          DropdownButton<String>(
            isExpanded: true,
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
                      _retryRecord = null;
                      _observation = null;
                    }),
          ),
          TextField(
            controller: _txHash,
            enabled: !_busy,
            onChanged:
                (_) => setState(() {
                  _acknowledgeConfirmed = false;
                  _evidencePrepared = false;
                  _retryRecord = null;
                  _observation = null;
                }),
            maxLength: 66,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Existing transaction hash (not a new transfer)',
              hintText: '0x…',
              border: OutlineInputBorder(),
            ),
          ),
          OutlinedButton(
            onPressed: _busy ? null : _prepareEvidence,
            child: const Text('Validate evidence locally'),
          ),
          const Text(
            'For a previously submitted hash, reconcile its exact ledger '
            'attribution. This check never sends funds or registers a deposit.',
          ),
          OutlinedButton(
            onPressed:
                _busy || !fundingApi6562Deployed
                    ? null
                    : _reconcilePreviousDeposit,
            child: const Text('Reconcile previous deposit with Faucet'),
          ),
          if (_observation?.confirmed == true) ...[
            SelectableText(
              'Observed recipient: ${_observation!.observedRecipient} (${_observation!.verifiedDestination ? "matches policy at inspection" : "not authorized"})',
            ),
            SelectableText(
              'Observed transfer: ${_observation!.request.asset == 'erc20' ? '${_observation!.amountWei!} base units' : _native(_observation!.amountWei!)}',
            ),
            Text(
              'Observed confirmations: ${_observation!.confirmations} (required: ${_observation!.request.policy?.minConfirmations ?? "not verified"})',
            ),
          ],
          OutlinedButton(
            onPressed: _busy ? null : _loadRecovery,
            child: const Text('Load recovery journal'),
          ),
          if (_transferRecords != null)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              initiallyExpanded: true,
              title: Text(
                'Saved funding transfers (${_transferRecords!.length})',
              ),
              children: [
                if (_transferRecords!.isEmpty)
                  const Text(
                    'No guided transfers saved for this owner and chain.',
                  ),
                for (final record in _transferRecords!)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${record.campaignId} • ${record.asset.toUpperCase()} • ${record.state.name}',
                      ),
                      SelectableText(record.txHash),
                      SelectableText('Recipient: ${record.recipient}'),
                      SelectableText(
                        'Amount: ${record.amountWei} base units • Nonce: ${record.nonce}',
                      ),
                      if (record.unresolved)
                        const Text(
                          'Unresolved. Do not send again; inspect this original hash.',
                        ),
                      if (record.unresolved &&
                          record.campaignId == widget.campaign.id &&
                          record.tokenId == widget.campaign.tokenId)
                        TextButton(
                          onPressed:
                              _busy
                                  ? null
                                  : () => setState(() {
                                    _asset = record.asset;
                                    _txHash.text = record.txHash;
                                    _observation = null;
                                    _evidencePrepared = false;
                                    _retryRecord = null;
                                    _acknowledgeConfirmed = false;
                                  }),
                          child: const Text(
                            'Use original funding hash for inspection',
                          ),
                        ),
                      const Divider(),
                    ],
                  ),
              ],
            ),
          if (_recoveryRecords != null)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(
                'Saved deposit observations (${_recoveryRecords!.length})',
              ),
              children: [
                if (_recoveryRecords!.isEmpty)
                  const Text('No saved observations for this campaign.'),
                for (final record in _recoveryRecords!)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        '${record.request.asset.toUpperCase()} • ${record.state.name}',
                      ),
                      SelectableText(record.request.txHash),
                      for (final event in record.history)
                        Text(
                          '${event.atUtc} • ${event.reason} • ${event.to.name}',
                        ),
                      if (record.submissionBlocked)
                        const Text(
                          'Do not replay; reconcile the original transaction and credit.',
                        ),
                      TextButton(
                        onPressed:
                            _busy
                                ? null
                                : () => setState(() {
                                  _asset = record.request.asset;
                                  _txHash.text = record.request.txHash;
                                  _evidencePrepared = false;
                                  _retryRecord = null;
                                  _acknowledgeConfirmed = false;
                                  _observation = null;
                                }),
                        child: Text(
                          record.submissionBlocked
                              ? 'Select hash for reconciliation'
                              : 'Recover and recheck this hash',
                        ),
                      ),
                      const Divider(),
                    ],
                  ),
              ],
            ),
          const SizedBox(height: 4),
          const Text(
            'The deposit API verifies an existing canonical confirmed '
            'transaction; it does not send tokens and never accepts a '
            'client-selected credit amount. A duplicate deposit returns '
            'HTTP 409. Never auto-replay after an uncertain result.',
          ),
          if (_retryRecord != null)
            const Text(
              'Previous submission reconciled as not credited. A new explicit '
              'authorization and another exact-hash check are required.',
            ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _acknowledgeConfirmed,
            onChanged:
                fundingApi6562Deployed &&
                        fundingDepositRegistrationAuthorized &&
                        _evidencePrepared &&
                        _observation?.readyForRegistration == true &&
                        _policyReady &&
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
                        _observation?.readyForRegistration == true &&
                        _policyReady &&
                        _acknowledgeConfirmed &&
                        !_busy
                    ? _register
                    : null,
            child: const Text('Register verified deposit with Faucet'),
          ),
          if (!fundingDepositRegistrationAuthorized)
            const Text(
              'Deposit registration disabled by optional build override.',
            )
          else if (!_policyReady || _observation?.readyForRegistration != true)
            const Text(
              'Deposit registration requires a fresh verified 6564 policy and confirmed evidence. No transfer, credit registration, campaign activation or claim is performed automatically.',
            ),
        ],
      ],
    ),
  );
}
