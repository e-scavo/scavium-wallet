import 'faucet_asset_import.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:scavium_wallet/shared/widgets/exact_asset_amount.dart';
import 'web_captcha_bridge.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_claim_journal.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_legacy_claim_recovery_dialog.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_public_catalog_panel.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_claim_admission.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:scavium_wallet/app/theme/tokens/scavo_tokens.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_claim_review.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_policy_6564.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/shared/widgets/feedback/app_snackbar.dart';
import 'package:scavium_wallet/shared/widgets/scavium_card.dart';
import 'package:scavium_wallet/shared/widgets/scavium_primary_button.dart';
import 'package:scavium_wallet/shared/widgets/scavium_scaffold.dart';
import 'package:scavium_wallet/shared/widgets/scavium_secondary_button.dart';

final faucetClaimAdmissionProvider =
    FutureProvider.autoDispose<FaucetClaimAdmission>(
      (ref) => ref.read(faucetClientProvider).claimAdmission(),
    );

class FaucetScreen extends ConsumerStatefulWidget {
  const FaucetScreen({super.key});

  @override
  ConsumerState<FaucetScreen> createState() => _FaucetScreenState();
}

class _FaucetScreenState extends ConsumerState<FaucetScreen> {
  final _campaignController = TextEditingController();
  final _invitationController = TextEditingController();
  final _captchaController = TextEditingController();
  final _fingerprintController = TextEditingController();
  String? _selectedTokenId;
  bool _reviewing = false;
  bool _captchaSolving = false;
  DateTime? _captchaValidUntil;
  Timer? _captchaExpiry;
  String? _captchaSiteKey;

  bool get _hasFreshCaptcha =>
      _captchaController.text.isNotEmpty &&
      _captchaValidUntil?.isAfter(DateTime.now()) == true;

  void _invalidateCaptcha() {
    cancelWebCaptcha();
    _captchaExpiry?.cancel();
    _captchaExpiry = null;
    _captchaController.clear();
    _captchaValidUntil = null;
    _captchaSiteKey = null;
  }

  Future<void> _solveCaptcha(FaucetClaimAdmission admission) async {
    final siteKey = admission.captchaSiteKey;
    if (!kIsWeb ||
        _reviewing ||
        _captchaSolving ||
        siteKey == null ||
        !admission.known ||
        !admission.captchaRequired ||
        admission.chainId != AppConfig.current.chainId ||
        ref.read(appLockStateControllerProvider)) {
      return;
    }
    final revision = _contextRevision;
    final address = _activeAddress();
    setState(() {
      _invalidateCaptcha();
      _captchaSolving = true;
    });
    final token = await solveWebCaptcha(siteKey);
    if (!mounted) return;
    setState(() {
      _captchaSolving = false;
      if (token != null &&
          revision == _contextRevision &&
          address != null &&
          address == _activeAddress() &&
          !ref.read(appLockStateControllerProvider)) {
        _captchaController.text = token;
        // Conservative bound below the provider's 300s token TTL.
        _captchaValidUntil = DateTime.now().add(const Duration(minutes: 4));
        _captchaSiteKey = siteKey;
        _captchaExpiry = Timer(const Duration(minutes: 4), () {
          if (mounted) setState(_invalidateCaptcha);
        });
      }
    });
    if (!_hasFreshCaptcha) {
      AppSnackbar.showError(
        context,
        'CAPTCHA cancelled or unavailable. Use the public Faucet if needed.',
      );
    }
  }

  int _contextRevision = 0;
  int _recoveryContextRevision = 0;
  FaucetClaimReview? _checkedReview;
  FaucetCampaignCompatibility? _compatibility;
  String? _compatibilityError;
  String? _claimDiagnostic;
  DateTime? _challengeRetryAfter;

  FaucetClaimAdmissionMode _selectAdmission(
    FaucetClaimAdmission admission,
    String captcha,
  ) => admission.select(
    isWeb: kIsWeb,
    proofEnabled: AppConfig.current.faucetEnableWalletProof,
    expectedChain: AppConfig.current.chainId,
    captchaToken: captcha,
  );

  Future<FaucetClaimAdmissionMode> _freshAdmission(String captcha) async {
    final admission = await ref.read(faucetClientProvider).claimAdmission();
    if (kIsWeb &&
        admission.captchaRequired &&
        (!_hasFreshCaptcha || _captchaSiteKey != admission.captchaSiteKey)) {
      throw const FaucetException(
        'CAPTCHA expired or configuration changed. Verify again.',
      );
    }
    return _selectAdmission(admission, captcha);
  }

  String _safeDiagnostic(Object error) {
    final e = error is FaucetException ? error : null;
    final code = e?.code;
    final id = e?.requestId;
    return 'SCAVIUM Wallet / Faucet claim diagnostic\n'
        'UTC: ${DateTime.now().toUtc().toIso8601String()}\n'
        'HTTP: ${e?.statusCode ?? "no HTTP response"}\n'
        'Code: ${code != null && RegExp(r"^[a-z][a-z0-9_]{0,79}$").hasMatch(code) ? code : "not provided"}\n'
        'Request ID: ${id != null && RegExp(r"^(?:[a-f0-9]{32}|[0-9]{13,20})$").hasMatch(id) ? id : "not provided"}';
  }

  void _clearCompatibility() {
    _checkedReview = null;
    _compatibility = null;
    _compatibilityError = null;
  }

  bool _requiresPair() {
    final tokens = _currentCatalog();
    final selected = _selectedToken(tokens ?? [], _selectedTokenId);
    return (selected != null && !selected.isNative) ||
        _campaignController.text.trim().isNotEmpty;
  }

  Future<FaucetCampaignCompatibility?> _checkPair(
    FaucetClaimReview review,
  ) async {
    if (review.campaignId.isEmpty) return null;
    if (review.selection == legacyNativeClaimSelection) {
      throw const FaucetException(
        'Select an explicit token for a campaign claim.',
      );
    }
    final result = await ref
        .read(faucetClientProvider)
        .campaignCompatibility(review.token.id, review.campaignId);
    result.requireIdentity(
      chain: review.chainId,
      token: review.token.id,
      campaign: review.campaignId,
      type: review.token.type.toLowerCase(),
      amount: review.token.amountWei,
    );
    return result;
  }

  Future<void> _checkCompatibility(String address) async {
    if (_reviewing) return;
    final revision = _contextRevision;
    setState(() {
      _reviewing = true;
      _clearCompatibility();
    });
    try {
      final review = await _freshReview(address);
      if (!mounted || revision != _contextRevision) return;
      final result = await _checkPair(review);
      if (!mounted ||
          revision != _contextRevision ||
          _activeAddress()?.toLowerCase() != address.toLowerCase()) {
        return;
      }
      setState(() {
        _checkedReview = review;
        _compatibility = result;
      });
    } catch (error) {
      if (mounted && revision == _contextRevision) {
        setState(() => _compatibilityError = faucetUserMessage(error));
      }
    } finally {
      if (mounted) setState(() => _reviewing = false);
    }
  }

  List<FaucetToken>? _currentCatalog() {
    final state = ref.read(faucetTokenCatalogProvider);
    return state.isLoading || state.hasError ? null : state.asData?.value;
  }

  String? _activeAddress() {
    final state = ref.read(walletControllerProvider);
    return state.isLoading || state.hasError
        ? null
        : state.asData?.value?.activeAccount.address;
  }

  FaucetClaimReview _review(
    String address,
    List<FaucetToken>? tokens, {
    String? defaultTokenId,
  }) => FaucetClaimReview.validate(
    selection: _selectedTokenId,
    catalog: tokens,
    address: address,
    chainId: AppConfig.current.chainId,
    campaignId: _campaignController.text,
    nativeSymbol: AppConfig.current.nativeSymbol,
    nativeDecimals: AppConfig.current.nativeDecimals,
    defaultTokenId: defaultTokenId,
  );

  Future<FaucetClaimReview> _freshReview(String address) async {
    final client = ref.read(faucetClientProvider);
    final chain = await client.claimChainId();
    if (chain != AppConfig.current.chainId) {
      throw const FaucetException(
        'Faucet network differs from Wallet network.',
      );
    }
    final tokens = await client.listTokens();
    if (!mounted) {
      throw const FaucetException('Claim screen closed.');
    }
    final defaultId =
        _selectedTokenId == legacyNativeClaimSelection
            ? await client.defaultClaimTokenId(address)
            : null;
    if (!mounted) {
      throw const FaucetException('Claim screen closed.');
    }
    return _review(address, tokens, defaultTokenId: defaultId);
  }

  @override
  void dispose() {
    cancelWebCaptcha();
    _captchaExpiry?.cancel();
    _campaignController.dispose();
    _invitationController.dispose();
    _captchaController.dispose();
    _fingerprintController.dispose();
    super.dispose();
  }

  Future<void> _claim(String address) async {
    if (_reviewing) return;
    if (_challengeRetryAfter?.isAfter(DateTime.now().toUtc()) == true) {
      AppSnackbar.showError(
        context,
        'Faucet challenge rate limited. Retry manually after ${_challengeRetryAfter!.toIso8601String()}.',
      );
      return;
    }
    final revision = _contextRevision;
    final selection = _selectedTokenId;
    final campaign = _campaignController.text;
    final invitation = _invitationController.text;
    final captcha = _captchaController.text;
    final fingerprint = _fingerprintController.text;
    setState(() {
      _reviewing = true;
      _claimDiagnostic = null;
    });
    void assertContext() {
      if (!mounted ||
          revision != _contextRevision ||
          _activeAddress()?.toLowerCase() != address.toLowerCase() ||
          selection != _selectedTokenId ||
          _currentCatalog() == null ||
          campaign != _campaignController.text ||
          invitation != _invitationController.text ||
          captcha != _captchaController.text ||
          (captcha.isNotEmpty && !_hasFreshCaptcha) ||
          fingerprint != _fingerprintController.text) {
        throw const FaucetException(
          'Account, selection or catalog changed. Review again.',
        );
      }
    }

    try {
      assertContext();
      if (selection == null) {
        throw const FaucetException('Select a token explicitly.');
      }
      // Validate known ERC20/native selections before any HTTP request.
      final initial =
          selection == legacyNativeClaimSelection
              ? null
              : _review(address, _currentCatalog());
      final review = await _freshReview(address);
      assertContext();
      if (review.campaignId.isNotEmpty) {
        if (_checkedReview?.sameIntent(review) != true ||
            _compatibility?.publicEligibleNow != true) {
          throw const FaucetException(
            'Check public campaign compatibility first.',
          );
        }
        final pair = await _checkPair(review);
        assertContext();
        pair!.requireEligible();
      }
      if (!review.token.isNative &&
          !AppConfig.current.faucetEnableWalletProof) {
        throw const FaucetException("ERC-20 claims require wallet proof.");
      }
      final displayed =
          initial ??
          _review(address, _currentCatalog(), defaultTokenId: review.token.id);
      if (!displayed.sameIntent(review)) {
        throw const FaucetException(
          'Catalog changed. Refresh and review the token again.',
        );
      }
      final admission = await _freshAdmission(captcha);
      assertContext();
      final journal = ref.read(faucetClaimJournalProvider);
      final pending = await journal.pending();
      assertContext();
      final memoryKey = ref.read(faucetClaimUncertainKeyProvider);
      if (memoryKey != null || pending != null) {
        throw const FaucetException(
          'Claim journal unavailable or inconsistent. Reconcile manually.',
        );
      }
      final request = review.request(
        idempotencyKey: FaucetClaimReview.newRequestKey(),
        admissionMode:
            admission == FaucetClaimAdmissionMode.walletProof
                ? 'wallet_proof'
                : null,
        invitationCode: _invitationController.text,
        captchaToken:
            admission == FaucetClaimAdmissionMode.walletProof ? null : captcha,
        fingerprint: _fingerprintController.text,
      );
      final intent = FaucetClaimIntent.reviewed(
        review,
        request,
        ref.read(faucetClientProvider).baseUrl,
      );
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('Review Faucet claim'),
              content: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SelectableText('Asset: ${review.token.displayName}'),
                    ExactAssetAmount(
                      prefix: 'Amount: ',
                      units: BigInt.parse(review.token.amountWei),
                      decimals: review.token.decimals,
                      symbol: review.token.symbol,
                      selectable: true,
                    ),
                    SelectableText(
                      'Chain ID: ${review.chainId}\n'
                      'Recipient: ${review.address}\n'
                      'Contract: ${review.token.address ?? "Native"}\n'
                      'Campaign: ${review.campaignId.isEmpty ? "None" : review.campaignId}\n'
                      'Mode: ${selection == legacyNativeClaimSelection ? "Verified native default (legacy)" : "Explicit token ID"}\n'
                      'Admission: ${admission == FaucetClaimAdmissionMode.walletProof ? "Signed wallet proof (no CAPTCHA)" : "Traditional admission"}\n'
                      'Faucet independently checks campaign compatibility, eligibility and funding. '
                      'Do not repeat a claim if its outcome is uncertain.',
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Confirm claim'),
                ),
              ],
            ),
      );
      if (confirmed != true || !mounted) return;
      assertContext();
      if (await _freshAdmission(captcha) != admission) {
        throw const FaucetException('Admission policy changed. Review again.');
      }
      assertContext();
      final latest = await _freshReview(address);
      assertContext();
      final pair = await _checkPair(latest);
      assertContext();
      pair?.requireEligible();
      void assertCurrent() {
        assertContext();
        final current = _review(
          address,
          _currentCatalog(),
          defaultTokenId: review.token.id,
        );
        if (!review.sameIntent(current) || !review.sameIntent(latest)) {
          throw const FaucetException('Claim details changed. Review again.');
        }
      }

      assertCurrent();
      final result = await ref
          .read(faucetClaimControllerProvider.notifier)
          .claim(
            request,
            intent: intent,
            assertCurrent: assertCurrent,
            beforePost: () async {
              assertCurrent();
              final current = await _freshReview(address);
              assertCurrent();
              if (!review.sameIntent(current)) {
                throw const FaucetException(
                  'Claim details changed. Review again.',
                );
              }
              final compatibility = await _checkPair(current);
              assertCurrent();
              compatibility?.requireEligible();
              if (await _freshAdmission(captcha) != admission) {
                throw const FaucetException(
                  'Admission policy changed before submission. Review again.',
                );
              }
              assertCurrent();
            },
            assertResponse: (result) {
              if (result.walletAddress.toLowerCase() !=
                      review.address.toLowerCase() ||
                  (selection != legacyNativeClaimSelection &&
                      result.tokenId != review.token.id) ||
                  (result.tokenId != null &&
                      result.tokenId != review.token.id) ||
                  (review.campaignId.isNotEmpty &&
                      result.campaignId != review.campaignId) ||
                  result.amountWei != review.token.amountWei) {
                throw const FaucetInvalidResponseError(
                  'Claim response identity or amount mismatch.',
                );
              }
            },
          );
      if (!mounted) return;
      AppSnackbar.showSuccess(
        context,
        'Faucet claim submitted: ${result.status}',
      );
    } catch (error) {
      if (!mounted) return;
      if (error is FaucetRateLimitedError &&
          error.code == 'wallet_challenge_rate_limited') {
        final seconds = error.details['retry_after_seconds'];
        if (seconds is int && seconds > 0 && seconds <= 86400) {
          _challengeRetryAfter = DateTime.now().toUtc().add(
            Duration(seconds: seconds),
          );
        }
      }
      setState(() => _claimDiagnostic = _safeDiagnostic(error));
      if (_requiresPair()) {
        setState(() {
          _clearCompatibility();
          _compatibilityError =
              'Recheck campaign compatibility before another review.';
        });
      }
      if (ref.read(faucetClaimUncertainKeyProvider) != null) {
        AppSnackbar.showError(
          context,
          'Claim outcome requires recovery. Use the saved claim read-only lookup.',
        );
      } else {
        AppSnackbar.showError(context, faucetUserMessage(error));
      }
    } finally {
      if (mounted) {
        setState(() {
          _reviewing = false;
          _invalidateCaptcha();
        });
      }
    }
  }

  Future<void> _recover(String address, FaucetClaimIntent saved) async {
    if (_reviewing || ref.read(appLockStateControllerProvider)) return;
    final revision = _recoveryContextRevision;
    setState(() {
      _reviewing = true;
      _claimDiagnostic = null;
    });
    void assertCurrent() {
      if (!mounted ||
          ref.read(appLockStateControllerProvider) ||
          revision != _recoveryContextRevision ||
          _activeAddress()?.toLowerCase() != address.toLowerCase()) {
        throw const FaucetException(
          'Claim recovery context changed. No claim may be sent.',
        );
      }
    }

    try {
      assertCurrent();
      final client = ref.read(faucetClientProvider);
      final intent =
          saved.scope != null
              ? saved
              : await showDialog<FaucetClaimIntent>(
                context: context,
                builder:
                    (context) => FaucetLegacyClaimRecoveryDialog(
                      saved: saved,
                      address: address,
                      chainId: AppConfig.current.chainId,
                      baseUrl: client.baseUrl,
                      suggestedToken: _selectedToken(
                        _currentCatalog() ?? [],
                        _selectedTokenId,
                      ),
                      suggestedCampaign: _campaignController.text.trim(),
                    ),
              );
      if (intent == null || !mounted) return;
      assertCurrent();
      final result = await ref
          .read(faucetClaimControllerProvider.notifier)
          .recoverExisting(
            intent,
            activeAddress: address,
            chainId: AppConfig.current.chainId,
            assertCurrent: assertCurrent,
          );
      if (!mounted) return;
      AppSnackbar.showSuccess(
        context,
        'Existing claim recovered: ${result.status}. No new claim submitted.',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _claimDiagnostic = _safeDiagnostic(error));
      AppSnackbar.showError(
        context,
        'Claim recovery incomplete. Saved intention retained; do not submit another claim.',
      );
    } finally {
      if (mounted) setState(() => _reviewing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(walletControllerProvider, (previous, next) {
      final before = previous?.asData?.value?.activeAccount.address;
      final after =
          next.isLoading || next.hasError
              ? null
              : next.asData?.value?.activeAccount.address;
      if (before != after) {
        setState(() {
          _contextRevision++;
          _recoveryContextRevision++;
          _clearCompatibility();
          _selectedTokenId = null;
          _campaignController.clear();
          _invitationController.clear();
          _invalidateCaptcha();
          _claimDiagnostic = null;
          _fingerprintController.clear();
        });
      }
    });
    ref.listen(appLockStateControllerProvider, (previous, next) {
      if (previous != next) {
        _recoveryContextRevision++;
        _contextRevision++;
        _invalidateCaptcha();
      }
    });
    ref.listen(faucetClaimAdmissionProvider, (previous, next) {
      final before = previous?.asData?.value;
      final after = next.asData?.value;
      if (after == null ||
          before?.captchaSiteKey != after.captchaSiteKey ||
          before?.chainId != after.chainId ||
          before?.known != after.known ||
          before?.captchaRequired != after.captchaRequired) {
        _contextRevision++;
        _invalidateCaptcha();
      }
    });
    ref.listen(faucetTokenCatalogProvider, (previous, next) {
      if (next.isLoading ||
          next.hasError ||
          previous?.asData?.value != next.asData?.value) {
        _contextRevision++;
        _clearCompatibility();
      }
    });
    final profileState = ref.watch(walletControllerProvider);
    final claimState = ref.watch(faucetClaimControllerProvider);
    final uncertainKey = ref.watch(faucetClaimUncertainKeyProvider);
    final tokensState = ref.watch(faucetTokenCatalogProvider);
    final admissionState = ref.watch(faucetClaimAdmissionProvider);
    final pendingState = ref.watch(faucetPendingClaimProvider);
    final pending = pendingState.asData?.value;
    final locked = ref.watch(appLockStateControllerProvider);
    final savedAck =
        ref.watch(faucetLastAcknowledgedClaimProvider).asData?.value;
    final advertised = admissionState.asData?.value;
    final signed =
        !kIsWeb &&
        advertised?.signedAvailable == true &&
        advertised?.chainId == AppConfig.current.chainId &&
        AppConfig.current.faucetEnableWalletProof;
    final admissionReady =
        !admissionState.isLoading &&
        !admissionState.hasError &&
        advertised?.known == true &&
        advertised?.chainId == AppConfig.current.chainId &&
        AppConfig.current.faucetEnableWalletProof &&
        (signed ||
            advertised?.captchaRequired == false ||
            (kIsWeb &&
                _hasFreshCaptcha &&
                _captchaSiteKey == advertised?.captchaSiteKey));
    final profile =
        profileState.isLoading || profileState.hasError
            ? null
            : profileState.asData?.value;
    final account = profile?.activeAccount;
    final savedAssetClaim = confirmedAssetClaim(savedAck, account?.address);
    final last = claimState.valueOrNull;
    final result =
        last?.walletAddress.toLowerCase() == account?.address.toLowerCase()
            ? last
            : null;
    final theme = Theme.of(context);

    return ScaviumScaffold(
      maxContentWidth: 1120,
      appBar: AppBar(title: const Text('Faucet')),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ScaviumCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      LucideIcons.droplets,
                      size: ScavoIconSize.section,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: ScavoSpacing.xs),
                    Text(
                      'SCAVIUM Faucet',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ScavoSpacing.xs),
                Text(
                  'Request public testnet funds for development, wallet testing and transaction validation. The Wallet loads the Faucet token catalog dynamically, lets you choose the asset, signs the exact challenge message returned by the Faucet and submits a single-use wallet proof with the claim.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: ScavoSpacing.md),
                _InfoRow(
                  label: 'Faucet',
                  value: AppConfig.current.faucetBaseUrl,
                ),
                _InfoRow(
                  label: 'Wallet proof',
                  value:
                      AppConfig.current.faucetEnableWalletProof
                          ? 'enabled'
                          : 'disabled',
                ),
                _InfoRow(
                  label: 'Active account',
                  value: account?.address ?? 'No wallet loaded',
                ),
              ],
            ),
          ),
          if (pending != null ||
              uncertainKey != null ||
              pendingState.hasError ||
              _claimDiagnostic != null) ...[
            const SizedBox(height: 16),
            ScaviumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Claim recovery and diagnostics',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: ScavoSpacing.sm),
                  if ((uncertainKey != null || pending != null) &&
                      !claimState.isLoading)
                    SelectableText(
                      'A saved claim requires recovery. No new claim can be submitted.',
                    ),
                  if (pending != null) ...[
                    if (!locked &&
                        pending.scope != null &&
                        pending.scope!.address.toLowerCase() ==
                            account?.address.toLowerCase()) ...[
                      _InfoRow(
                        label: 'Saved claim state',
                        value: pending.status ?? 'Outcome unknown',
                      ),
                      if (pending.claimId != null)
                        _InfoRow(
                          label: 'Saved claim ID',
                          value: pending.claimId!,
                        ),
                      if (pending.txHash != null)
                        _InfoRow(
                          label: 'Saved transaction',
                          value: pending.txHash!,
                        ),
                    ],
                    OutlinedButton(
                      onPressed:
                          account == null ||
                                  locked ||
                                  _reviewing ||
                                  claimState.isLoading ||
                                  (pending.scope != null &&
                                      pending.scope!.address.toLowerCase() !=
                                          account.address.toLowerCase())
                              ? null
                              : () => _recover(account.address, pending),
                      child: const Text('Recover saved claim (read-only)'),
                    ),
                    const Text(
                      'Recovery never sends a new claim, challenge or transaction. Financial reconciliation is separate.',
                    ),
                  ],
                  if (pendingState.hasError)
                    const Text(
                      'Claim journal unavailable. No claim may be sent.',
                    ),
                  if (_claimDiagnostic != null) ...[
                    SelectableText(_claimDiagnostic!),
                    OutlinedButton(
                      onPressed:
                          () => Clipboard.setData(
                            ClipboardData(text: _claimDiagnostic!),
                          ),
                      child: const Text('Copy safe claim diagnostic'),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (!locked &&
              result == null &&
              savedAck != null &&
              account != null &&
              (savedAck['address'] as String?)?.toLowerCase() ==
                  account.address.toLowerCase()) ...[
            const SizedBox(height: 16),
            ScaviumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Last saved Faucet result'),
                  _InfoRow(label: 'Claim ID', value: '${savedAck['claim_id']}'),
                  _InfoRow(label: 'Status', value: '${savedAck['status']}'),
                  for (final entry
                      in {
                        'Token ID': 'token_id',
                        'Campaign': 'campaign_id',
                        'HTTP': 'http_status',
                        'Request ID': 'request_id',
                        'UTC': 'observed_at_utc',
                      }.entries)
                    if (savedAck[entry.value] != null)
                      _InfoRow(
                        label: entry.key,
                        value: '${savedAck[entry.value]}',
                      ),
                  if (savedAck['amount_wei'] is String)
                    _InfoRow(
                      label: 'Amount',
                      amount: FaucetAmountText(
                        raw: savedAck['amount_wei'] as String,
                        decimals: savedAssetClaim?.scope?.decimals,
                        symbol: savedAssetClaim?.scope?.symbol,
                      ),
                    ),
                  if (savedAck['tx_hash'] != null)
                    _InfoRow(label: 'Tx hash', value: '${savedAck['tx_hash']}'),
                  if (savedAssetClaim != null)
                    FaucetAssetImport(
                      key: ValueKey('saved-import-${savedAssetClaim.claimId}'),
                      account: account.address,
                      contract: savedAssetClaim.scope!.contract,
                      type: savedAssetClaim.scope!.tokenType,
                      symbol: savedAssetClaim.scope!.symbol,
                      decimals: savedAssetClaim.scope!.decimals,
                      enabled: !_reviewing && !_captchaSolving,
                    ),
                  const Text(
                    'Saved Faucet result. Financial reconciliation is not certified by this response.',
                  ),
                ],
              ),
            ),
          ],
          if (!locked && result != null) ...[
            const SizedBox(height: 16),
            ScaviumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Latest Faucet response',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: ScavoSpacing.sm),
                  _InfoRow(label: 'Claim ID', value: result.claimId),
                  _InfoRow(label: 'Status', value: result.status),
                  _InfoRow(
                    label: 'Transfer',
                    value:
                        result.status == 'confirmed'
                            ? 'Reported confirmed by Faucet; verify canonical receipt separately'
                            : result.status == 'sent'
                            ? 'Reported broadcast; confirmation pending'
                            : 'Not established as confirmed',
                  ),
                  const _InfoRow(
                    label: 'Financial reconciliation',
                    value:
                        'Not certified by claim result; consult owner funding separately',
                  ),
                  if (result.httpStatus != null)
                    _InfoRow(label: 'HTTP', value: '${result.httpStatus}'),
                  if (result.requestId != null)
                    _InfoRow(label: 'Request ID', value: result.requestId!),
                  if (result.observedAtUtc != null)
                    _InfoRow(
                      label: 'UTC',
                      value: result.observedAtUtc!.toIso8601String(),
                    ),
                  if (result.amountWei.isNotEmpty)
                    _InfoRow(
                      label: 'Amount',
                      amount: FaucetAmountText(
                        raw: result.amountWei,
                        decimals: result.tokenDecimals,
                        symbol: result.tokenSymbol,
                      ),
                    ),
                  if (result.txHash != null)
                    _InfoRow(label: 'Tx hash', value: result.txHash!),
                  if (result.tokenId != null)
                    _InfoRow(label: 'Token ID', value: result.tokenId!),
                  if (result.tokenSymbol != null)
                    _InfoRow(label: 'Token', value: result.tokenSymbol!),
                  if (result.tokenType != null)
                    _InfoRow(label: 'Type', value: result.tokenType!),
                  if (result.tokenDecimals != null)
                    _InfoRow(
                      label: 'Decimals',
                      value: '${result.tokenDecimals}',
                    ),
                  if (result.reason != null)
                    _InfoRow(
                      label: 'Reason',
                      value: faucetEligibilityLabel(result.reason!),
                    ),
                  if (result.status == 'confirmed' &&
                      result.tokenType == 'erc20' &&
                      result.tokenAddress != null &&
                      result.tokenDecimals != null &&
                      result.tokenSymbol != null)
                    FaucetAssetImport(
                      key: ValueKey('result-import-${result.claimId}'),
                      account: account?.address,
                      contract: result.tokenAddress,
                      type: result.tokenType!,
                      symbol: result.tokenSymbol!,
                      decimals: result.tokenDecimals!,
                      enabled: !_reviewing && !_captchaSolving,
                    )
                  else if (result.status == 'confirmed' &&
                      savedAssetClaim?.claimId == result.claimId)
                    FaucetAssetImport(
                      key: ValueKey('result-saved-import-${result.claimId}'),
                      account: account?.address,
                      contract: savedAssetClaim!.scope!.contract,
                      type: savedAssetClaim.scope!.tokenType,
                      symbol: savedAssetClaim.scope!.symbol,
                      decimals: savedAssetClaim.scope!.decimals,
                      enabled: !_reviewing && !_captchaSolving,
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          ScaviumCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Token to request',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: ScavoSpacing.xs),
                Text(
                  'Select the asset explicitly. ERC-20 claims require a campaign ID. Legacy mode is allowed only after the backend default is verified as native.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: ScavoSpacing.md),
                tokensState.when(
                  skipLoadingOnRefresh: false,
                  skipLoadingOnReload: false,
                  data:
                      (tokens) => _TokenPicker(
                        tokens: tokens,
                        selectedTokenId: _selectedTokenId,
                        account: account?.address,
                        importEnabled:
                            !locked && !_reviewing && !_captchaSolving,
                        onChanged:
                            (value) => setState(() {
                              _selectedTokenId = value;
                              _contextRevision++;
                              _clearCompatibility();
                              _campaignController.clear();
                            }),
                        onRefresh:
                            () => ref.invalidate(faucetTokenCatalogProvider),
                      ),
                  loading:
                      () => const Row(
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: ScavoSpacing.sm),
                          Text('Loading Faucet token catalog...'),
                        ],
                      ),
                  error:
                      (error, _) => _TokenCatalogError(
                        error: error,
                        onRefresh:
                            () => ref.invalidate(faucetTokenCatalogProvider),
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FaucetPublicCatalogPanel(
            key: ValueKey('public-catalog-${account?.address ?? "none"}'),
            selectedTokenId: _selectedTokenId,
            distributableTokens:
                tokensState.asData?.value ?? const <FaucetToken>[],
            recipient: account?.address,
            importEnabled: !locked && !_reviewing && !_captchaSolving,
            onSelected: (tokenId, campaignId) {
              setState(() {
                _selectedTokenId = tokenId;
                _campaignController.text = campaignId;
                _contextRevision++;
                _clearCompatibility();
              });
            },
          ),
          const SizedBox(height: 16),
          ScaviumCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Campaign and claim metadata',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: ScavoSpacing.xs),
                Text(
                  'Use these fields only when the Faucet deployment requires campaigns, invitations or abuse-control fingerprinting.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: ScavoSpacing.sm),
                _FaucetTextField(
                  controller: _campaignController,
                  label: 'Campaign ID',
                  hint: 'required for ERC-20; explicit campaign ID',
                  maxLength: 96,
                  onChanged:
                      (_) => setState(() {
                        _contextRevision++;
                        _clearCompatibility();
                      }),
                ),
                if (_requiresPair()) ...[
                  OutlinedButton(
                    onPressed:
                        account == null ||
                                _reviewing ||
                                _currentCatalog() == null ||
                                _campaignController.text.trim().isEmpty ||
                                _selectedTokenId == null ||
                                _selectedTokenId == legacyNativeClaimSelection
                            ? null
                            : () => _checkCompatibility(account.address),
                    child: const Text('Check public campaign compatibility'),
                  ),
                  if (_compatibility != null)
                    SelectableText(
                      'Campaign: ${_compatibility!.campaignId} • '
                      '${_compatibility!.publicEligibleNow ? "Eligible at last check" : faucetEligibilityLabel(_compatibility!.reason)}',
                    ),
                  if (_compatibilityError != null) Text(_compatibilityError!),
                ],
                const SizedBox(height: ScavoSpacing.sm),
                _FaucetTextField(
                  controller: _invitationController,
                  label: 'Invitation code',
                  hint: 'optional',
                  maxLength: 128,
                ),
                const SizedBox(height: ScavoSpacing.sm),
                if (signed)
                  const Text(
                    'Signed Faucet admission available. No CAPTCHA required for this request.',
                  )
                else if (admissionState.isLoading)
                  const Text('Checking Faucet admission policy...')
                else if (advertised?.known != true || admissionState.hasError)
                  const Text(
                    'Faucet admission policy unavailable or unsupported. Claim blocked.',
                  )
                else if (advertised?.captchaRequired == true) ...[
                  if (kIsWeb && advertised?.captchaSiteKey != null) ...[
                    Text(
                      _hasFreshCaptcha
                          ? 'CAPTCHA verified. Review the claim before submission.'
                          : 'CAPTCHA required. Verification runs in an isolated origin.',
                    ),
                    OutlinedButton(
                      onPressed:
                          _reviewing || _captchaSolving
                              ? null
                              : () => _solveCaptcha(advertised!),
                      child: Text(
                        _captchaSolving ? 'Verifying…' : 'Verify CAPTCHA',
                      ),
                    ),
                  ] else
                    const Text(
                      'CAPTCHA required. Use the public Faucet when integrated verification is unavailable.',
                    ),
                ] else
                  const Text(
                    'Traditional Faucet admission (CAPTCHA disabled by server).',
                  ),
                OutlinedButton(
                  onPressed:
                      _reviewing || claimState.isLoading
                          ? null
                          : () => ref.invalidate(faucetClaimAdmissionProvider),
                  child: const Text('Refresh admission policy'),
                ),
                const SizedBox(height: ScavoSpacing.sm),
                _FaucetTextField(
                  controller: _fingerprintController,
                  label: 'Fingerprint',
                  hint: 'optional abuse-control fingerprint',
                  maxLength: 256,
                ),
                const SizedBox(height: ScavoSpacing.md),
                ScaviumPrimaryButton(
                  onPressed:
                      account == null ||
                              claimState.isLoading ||
                              _reviewing ||
                              pendingState.isLoading ||
                              pendingState.hasError ||
                              pending != null ||
                              uncertainKey != null ||
                              !admissionReady ||
                              _selectedTokenId == null ||
                              (_requiresPair() &&
                                  _compatibility?.publicEligibleNow != true) ||
                              tokensState.isLoading ||
                              tokensState.hasError ||
                              (_selectedTokenId != legacyNativeClaimSelection &&
                                  _selectedToken(
                                        tokensState.asData?.value ?? [],
                                        _selectedTokenId,
                                      ) ==
                                      null)
                          ? null
                          : () => _claim(account.address),
                  text: 'Review Faucet claim',
                  isLoading: claimState.isLoading || _reviewing,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TokenPicker extends StatelessWidget {
  final List<FaucetToken> tokens;
  final String? selectedTokenId;
  final ValueChanged<String?> onChanged;
  final VoidCallback onRefresh;
  final String? account;
  final bool importEnabled;

  const _TokenPicker({
    required this.tokens,
    required this.selectedTokenId,
    required this.onChanged,
    required this.onRefresh,
    required this.account,
    required this.importEnabled,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = _selectedToken(tokens, selectedTokenId);
    final effectiveSelectedTokenId =
        selectedTokenId == legacyNativeClaimSelection
            ? legacyNativeClaimSelection
            : selected?.id;

    if (tokens.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Token catalog is empty. Claims are blocked until the catalog is available.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: ScavoSpacing.sm),
          ScaviumSecondaryButton(onPressed: onRefresh, text: 'Refresh catalog'),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey(effectiveSelectedTokenId),
          isExpanded: true,
          initialValue: effectiveSelectedTokenId,
          decoration: const InputDecoration(labelText: 'Faucet token'),
          items: [
            const DropdownMenuItem<String>(
              value: legacyNativeClaimSelection,
              child: Text('Verified native default (legacy)'),
            ),
            ...tokens.map(
              (token) => DropdownMenuItem<String>(
                value: token.id,
                child: Text(token.displayName, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
          onChanged: onChanged,
        ),
        const SizedBox(height: ScavoSpacing.sm),
        if (selected != null)
          _SelectedTokenDetails(
            token: selected,
            account: account,
            importEnabled: importEnabled,
          )
        else if (selectedTokenId == legacyNativeClaimSelection)
          const Text(
            'Legacy mode explicitly selected; the native default will be verified before signing.',
          )
        else if (selectedTokenId != null)
          Text(
            'The previously selected token is no longer present. Claims are blocked until you select a valid token.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          )
        else
          Text(
            'No asset selected. Choose a token or explicitly choose verified native legacy mode.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        const SizedBox(height: ScavoSpacing.sm),
        ScaviumSecondaryButton(
          onPressed: onRefresh,
          text: 'Refresh token catalog',
        ),
      ],
    );
  }
}

FaucetToken? _selectedToken(List<FaucetToken> tokens, String? selectedTokenId) {
  if (selectedTokenId == null) return null;
  for (final token in tokens) {
    if (token.id == selectedTokenId) return token;
  }
  return null;
}

class _SelectedTokenDetails extends StatelessWidget {
  final FaucetToken token;

  final String? account;
  final bool importEnabled;

  const _SelectedTokenDetails({
    required this.token,
    required this.account,
    required this.importEnabled,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _InfoRow(label: 'Token ID', value: token.id),
        _InfoRow(label: 'Symbol', value: token.symbol),
        _InfoRow(label: 'Name', value: token.name),
        _InfoRow(label: 'Type', value: token.type),
        _InfoRow(label: 'Decimals', value: '${token.decimals}'),
        if (token.amountWei.isNotEmpty)
          _InfoRow(
            label: 'Amount',
            amount: FaucetAmountText(
              raw: token.amountWei,
              decimals: token.decimals,
              symbol: token.symbol,
            ),
          ),
        if (token.dailyBudgetWei != null)
          _InfoRow(
            label: 'Daily budget',
            amount: FaucetAmountText(
              raw: token.dailyBudgetWei!,
              decimals: token.decimals,
              symbol: token.symbol,
            ),
          ),
        FaucetAssetImport(
          key: ValueKey('selected-import-${token.id}-${token.address}'),
          account: account,
          contract: token.address,
          type: token.type,
          symbol: token.symbol,
          decimals: token.decimals,
          enabled: importEnabled,
        ),
      ],
    );
  }
}

class _TokenCatalogError extends StatelessWidget {
  final Object error;
  final VoidCallback onRefresh;

  const _TokenCatalogError({required this.error, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Token catalog unavailable. Claims are blocked; no automatic native fallback.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.error,
          ),
        ),
        const SizedBox(height: ScavoSpacing.xs),
        Text(
          faucetUserMessage(error),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: ScavoSpacing.sm),
        ScaviumSecondaryButton(
          onPressed: onRefresh,
          text: 'Retry token catalog',
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String? value;
  final Widget? amount;

  const _InfoRow({required this.label, this.value, this.amount})
    : assert((value == null) != (amount == null));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ScavoSpacing.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child:
                amount ??
                SelectableText(value!, style: theme.textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

class _FaucetTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final int maxLength;
  final ValueChanged<String>? onChanged;

  const _FaucetTextField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.maxLength,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLength: maxLength,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        counterText: '',
      ),
    );
  }
}
