import 'package:scavium_wallet/features/faucet/domain/faucet_intent_6572.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_policy_6564.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';

/// Faucet 6562: exact, owner-scoped campaign funding snapshot.
///
/// The server ledger is authoritative. Global distributor balances are never
/// credited to a campaign and cannot substitute for owner deposits.
class FaucetCampaignFunding {
  static const supportedStatuses = <String>{
    'unfunded',
    'credited_unverified_balance',
    'insufficient_for_next_claim',
    'shared_balance_insolvent',
    'funded',
    'credited_chain_snapshot_pending',
  };

  final String campaignId;
  final String tokenId;
  final bool enabled;
  final String status;
  final bool solvent;
  final BigInt budgetWei;
  final BigInt perClaimWei;
  final BigInt tokenCreditedWei;
  final BigInt tokenSpentWei;
  final BigInt tokenPendingWei;
  final BigInt tokenAvailableWei;
  final BigInt gasCreditedWei;
  final BigInt gasSpentWei;
  final BigInt gasPendingWei;
  final BigInt gasAvailableWei;
  final BigInt? currentGasPriceWei;
  final BigInt? nextClaimGasCeilingWei;
  final BigInt affordableClaims;
  final BigInt claimsConfirmed;
  final BigInt claimsPending;
  final BigInt? distributorTokenBalanceWei;
  final BigInt? distributorNativeBalanceWei;
  final DateTime? latestDepositAt;
  final FaucetDepositPolicy? depositPolicy;
  final OwnerLifecycle6572? ownerLifecycle;

  const FaucetCampaignFunding({
    required this.campaignId,
    required this.tokenId,
    required this.enabled,
    required this.status,
    required this.solvent,
    required this.budgetWei,
    required this.perClaimWei,
    required this.tokenCreditedWei,
    required this.tokenSpentWei,
    required this.tokenPendingWei,
    required this.tokenAvailableWei,
    required this.gasCreditedWei,
    required this.gasSpentWei,
    required this.gasPendingWei,
    required this.gasAvailableWei,
    required this.currentGasPriceWei,
    required this.nextClaimGasCeilingWei,
    required this.affordableClaims,
    required this.claimsConfirmed,
    required this.claimsPending,
    required this.distributorTokenBalanceWei,
    required this.distributorNativeBalanceWei,
    required this.latestDepositAt,
    this.depositPolicy,
    this.ownerLifecycle,
  });

  factory FaucetCampaignFunding.fromJson(Map<String, dynamic> json) {
    String string(String key) {
      final value = json[key];
      if (value is! String || value.isEmpty) {
        throw const FaucetInvalidResponseError(
          'Incomplete campaign funding response',
        );
      }
      return value;
    }

    BigInt amount(String key) {
      final raw = json[key];
      // Never pass JavaScript Number or a double through monetary parsing.
      if (raw is! String ||
          raw.length > 78 ||
          !RegExp(r'^(0|[1-9][0-9]*)$').hasMatch(raw)) {
        throw const FaucetInvalidResponseError(
          'Unsafe campaign funding amount',
        );
      }
      final parsed = BigInt.parse(raw);
      if (parsed.bitLength > 256) {
        throw const FaucetInvalidResponseError(
          'Oversized campaign funding amount',
        );
      }
      return parsed;
    }

    BigInt? optionalAmount(String key) {
      if (!json.containsKey(key) || json[key] == null) return null;
      return amount(key);
    }

    BigInt count(String key) {
      final raw = json[key];
      if (raw is int && raw >= 0 && raw <= 9007199254740991) {
        return BigInt.from(raw);
      }
      if (raw is String &&
          raw.length <= 78 &&
          RegExp(r'^(0|[1-9][0-9]*)$').hasMatch(raw)) {
        return BigInt.parse(raw);
      }
      throw const FaucetInvalidResponseError('Invalid campaign claim counter');
    }

    final id = string('campaign_id');
    final token = string('token_id');
    if (!validOwnerResourceId(id) || !validOwnerResourceId(token)) {
      throw const FaucetInvalidResponseError(
        'Invalid campaign funding identity',
      );
    }
    final enabled = json['enabled'];
    final solvent = json['solvent'];
    final status = string('status');
    if (enabled is! bool ||
        solvent is! bool ||
        !supportedStatuses.contains(status)) {
      throw const FaucetInvalidResponseError('Invalid campaign funding status');
    }
    final timestamp = json['latest_deposit_at'];
    DateTime? latest;
    if (timestamp != null) {
      if (timestamp is! String) {
        throw const FaucetInvalidResponseError(
          'Invalid funding deposit timestamp',
        );
      }
      latest = DateTime.tryParse(timestamp)?.toUtc();
      if (latest == null) {
        throw const FaucetInvalidResponseError(
          'Invalid funding deposit timestamp',
        );
      }
    }

    final rawPolicy = json['deposit_policy'];
    if (rawPolicy != null && rawPolicy is! Map<String, dynamic>) {
      throw const FaucetInvalidResponseError('Invalid deposit policy object');
    }
    final policy =
        rawPolicy == null
            ? null
            : FaucetDepositPolicy.fromJson(rawPolicy as Map<String, dynamic>);
    if (policy != null &&
        (policy.campaignId != id || policy.tokenId != token)) {
      throw const FaucetInvalidResponseError(
        'Deposit policy identity mismatch',
      );
    }
    final lifecycle = OwnerLifecycle6572.parse(json['owner_lifecycle']);
    if (lifecycle?.managed == true) {
      if (!lifecycle!.campaign ||
          lifecycle.raw['campaign_id'] != id ||
          lifecycle.tokenId != token ||
          lifecycle.raw['campaign_authorized'] != enabled ||
          lifecycle.raw['budget_wei'] != json['budget_wei'] ||
          lifecycle.amount != json['per_claim_wei']) {
        invalid6572();
      }
      if (policy != null &&
          (policy.tokenContract.toLowerCase() != lifecycle.contract ||
              policy.chainId.toString() != lifecycle.chain ||
              ((policy.canCreditErc20 || policy.canCreditScv) &&
                  (!policy.durable || !lifecycle.can('can_fund'))))) {
        invalid6572();
      }
    }
    final result = FaucetCampaignFunding(
      ownerLifecycle: lifecycle,
      campaignId: id,
      tokenId: token,
      enabled: enabled,
      solvent: solvent,
      status: status,
      budgetWei: amount('budget_wei'),
      perClaimWei: amount('per_claim_wei'),
      tokenCreditedWei: amount('token_credited_wei'),
      tokenSpentWei: amount('token_spent_wei'),
      tokenPendingWei: amount('token_pending_wei'),
      tokenAvailableWei: amount('token_available_wei'),
      gasCreditedWei: amount('gas_credited_wei'),
      gasSpentWei: amount('gas_spent_wei'),
      gasPendingWei: amount('gas_pending_wei'),
      gasAvailableWei: amount('gas_available_wei'),
      currentGasPriceWei: optionalAmount('current_gas_price_wei'),
      nextClaimGasCeilingWei: optionalAmount('next_claim_gas_ceiling_wei'),
      affordableClaims: amount('affordable_claims'),
      claimsConfirmed: count('claims_confirmed'),
      claimsPending: count('claims_pending'),
      distributorTokenBalanceWei: optionalAmount(
        'distributor_token_balance_wei',
      ),
      distributorNativeBalanceWei: optionalAmount(
        'distributor_native_balance_wei',
      ),
      latestDepositAt: latest,
      depositPolicy: policy,
    );
    // A ledger response with impossible values is not proof of funding.
    if (result.perClaimWei <= BigInt.zero ||
        result.tokenSpentWei +
                result.tokenPendingWei +
                result.tokenAvailableWei >
            result.tokenCreditedWei ||
        result.gasSpentWei + result.gasPendingWei + result.gasAvailableWei >
            result.gasCreditedWei) {
      throw const FaucetInvalidResponseError(
        'Inconsistent campaign funding ledger',
      );
    }
    return result;
  }

  /// Decimal rendering with exact base units, no floating-point arithmetic.
  static String formatUnits(BigInt wei, int decimals) {
    if (wei < BigInt.zero || decimals < 0 || decimals > 36) {
      throw ArgumentError('Invalid token unit format');
    }
    if (decimals == 0) return wei.toString();
    final divisor = BigInt.from(10).pow(decimals);
    final whole = wei ~/ divisor;
    final remainder = wei.remainder(divisor);
    if (remainder == BigInt.zero) return whole.toString();
    final fractional = remainder
        .toString()
        .padLeft(decimals, '0')
        .replaceFirst(RegExp(r'0+$'), '');
    return '$whole.$fractional';
  }

  /// Read-only percentage; bounded integer used only to size a UI bar.
  int get creditProgressPermille {
    return progressPermille(tokenCreditedWei, budgetWei);
  }

  /// Null targets are handled by callers as unavailable, never as 0%.
  static int progressPermille(BigInt credited, BigInt target) {
    if (target <= BigInt.zero || credited <= BigInt.zero) return 0;
    final ratio = credited * BigInt.from(1000) ~/ target;
    if (ratio > BigInt.from(1000)) return 1000;
    return ratio.toInt();
  }

  bool get canDisplayFunded =>
      status == 'funded' && solvent && affordableClaims > BigInt.zero;
}

/// Exact, informational funding targets for the full campaign budget.
/// Full-budget planning (not a managed 6572 activation threshold): total
/// credited token >= budget, gas >= ceil(budget / per claim) * current quote.
/// Managed campaigns may activate with enough available funds for one claim.
/// This is NOT a transfer instruction, live balance check or activation permit.
class FaucetCampaignFundingPlan {
  final BigInt budgetWei;
  final BigInt fullBudgetClaimSlots;
  final BigInt tokenCreditShortfallWei;
  final BigInt? fullBudgetGasTargetWei;
  final BigInt? gasCreditShortfallWei;

  const FaucetCampaignFundingPlan._({
    required this.budgetWei,
    required this.fullBudgetClaimSlots,
    required this.tokenCreditShortfallWei,
    required this.fullBudgetGasTargetWei,
    required this.gasCreditShortfallWei,
  });

  /// An optional separate planning target for a single claim. Never infer
  /// permission from a credit estimate; no suggestion if the budget is spent.
  static BigInt? nextClaimCreditShortfall(
    FaucetCampaignFunding f,
    String asset,
  ) {
    if (f.status == 'credited_chain_snapshot_pending' ||
        f.perClaimWei <= BigInt.zero ||
        f.budgetWei - f.tokenSpentWei - f.tokenPendingWei < f.perClaimWei) {
      return null;
    }
    final required = switch (asset) {
      'erc20' => f.perClaimWei,
      'scv' => f.nextClaimGasCeilingWei,
      _ => null,
    };
    if (required == null || required <= BigInt.zero) return null;
    final available =
        asset == 'erc20' ? f.tokenAvailableWei : f.gasAvailableWei;
    return required > available ? required - available : BigInt.zero;
  }

  static FaucetCampaignFundingPlan? fromSnapshot(FaucetCampaignFunding f) {
    if (f.budgetWei <= BigInt.zero ||
        f.perClaimWei <= BigInt.zero ||
        f.status == 'credited_chain_snapshot_pending') {
      return null;
    }
    final slots = (f.budgetWei + f.perClaimWei - BigInt.one) ~/ f.perClaimWei;
    final quote = f.nextClaimGasCeilingWei;
    final target = quote == null || quote <= BigInt.zero ? null : slots * quote;
    // An unrepresentable target is not a valid single uint256 deposit amount.
    final gasTarget = target != null && target.bitLength <= 256 ? target : null;
    BigInt shortfall(BigInt required, BigInt credited) =>
        required > credited ? required - credited : BigInt.zero;
    return FaucetCampaignFundingPlan._(
      budgetWei: f.budgetWei,
      fullBudgetClaimSlots: slots,
      tokenCreditShortfallWei: shortfall(f.budgetWei, f.tokenCreditedWei),
      fullBudgetGasTargetWei: gasTarget,
      gasCreditShortfallWei:
          gasTarget == null ? null : shortfall(gasTarget, f.gasCreditedWei),
    );
  }
}

/// HTTP 201 acknowledgement from the deposit endpoint, not a transfer receipt.
/// 6563 can commit credit and then fail both live and ledger snapshot reads.
/// In that specific case the identity/status is sufficient to stop resubmission,
/// but no fabricated financial balance may be displayed.
class FaucetFundingDepositResult {
  final String campaignId;
  final String tokenId;
  final String status;
  final FaucetCampaignFunding? snapshot;

  const FaucetFundingDepositResult._(
    this.campaignId,
    this.tokenId,
    this.status,
    this.snapshot,
  );

  factory FaucetFundingDepositResult.fromCreatedResponse(
    Map<String, dynamic> json,
    String expectedCampaignId,
  ) {
    final campaignId = json['campaign_id'];
    final tokenId = json['token_id'];
    final status = json['status'];
    if (campaignId is! String ||
        campaignId != expectedCampaignId ||
        !validOwnerResourceId(campaignId) ||
        tokenId is! String ||
        !validOwnerResourceId(tokenId) ||
        status is! String ||
        !FaucetCampaignFunding.supportedStatuses.contains(status)) {
      throw const FaucetInvalidResponseError(
        'Funding credit campaign identity mismatch',
      );
    }
    FaucetCampaignFunding? snapshot;
    try {
      snapshot = FaucetCampaignFunding.fromJson(json);
    } on FaucetInvalidResponseError {
      if (status != 'credited_chain_snapshot_pending') rethrow;
      // Preserve the explicit committed acknowledgement, not any partial figures.
    }
    return FaucetFundingDepositResult._(campaignId, tokenId, status, snapshot);
  }
}

/// Evidence for a *previously confirmed* deposit. This call does not transfer
/// tokens or native SCV. The backend derives the credit from canonical chain.
class FaucetFundingDepositRequest {
  final String ownerAddress;
  final String campaignId;
  final String asset;
  final String txHash;
  final FaucetDepositPolicy? policy;

  const FaucetFundingDepositRequest({
    required this.ownerAddress,
    required this.campaignId,
    required this.asset,
    required this.txHash,
    this.policy,
  });

  void validate() {
    final p = policy;
    if (p != null && (p.campaignId != campaignId || !p.allows(asset))) {
      throw const FaucetException(
        'Deposit policy incompatible. Refresh funding.',
      );
    }
    if (!validOwnerAddress(ownerAddress) ||
        !validOwnerResourceId(campaignId) ||
        asset != 'erc20' && asset != 'scv' ||
        !RegExp(r'^0x[0-9a-fA-F]{64}$').hasMatch(txHash)) {
      throw const FaucetException(
        'Invalid deposit evidence; no request was sent',
      );
    }
  }

  void validatePolicyFreshness() {
    if (policy != null && !policy!.freshAt(DateTime.now().toUtc())) {
      throw const FaucetException('Deposit policy expired. Refresh funding.');
    }
  }

  Map<String, dynamic> toJson({
    required String proofAddress,
    required String challengeId,
    required String signature,
  }) {
    validate();
    validatePolicyFreshness();
    if (proofAddress.toLowerCase() != ownerAddress.toLowerCase() ||
        challengeId.isEmpty ||
        signature.isEmpty) {
      throw const FaucetInvalidSignatureError(
        'Owner proof does not match the deposit',
      );
    }
    return <String, dynamic>{
      'owner_address': ownerAddress,
      'wallet_challenge_id': challengeId,
      'wallet_signature': signature,
      'asset': asset,
      'tx_hash': txHash,
      if (policy != null) 'policy_revision': policy!.revision,
      if (policy != null) 'policy_expires_at': policy!.expiresAtRaw,
    }; // Intentionally no amount, distributor address, or secret.
  }
}
