import 'package:scavium_wallet/features/faucet/domain/faucet_intent_6572.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_recovery.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_policy_6564.dart';

/// Optional safety switch for the TESTNET broadcast path. Preparation and
/// recovery remain available when disabled. Availability is not authorization.
const faucetFundingTransferEnabled = bool.fromEnvironment(
  'FAUCET_FUNDING_TRANSFER_ENABLED',
  defaultValue: true,
);

/// A reviewed, exact transfer. Never serialize signed bytes or wallet proofs.
class FaucetFundingTransferIntent {
  final FaucetFundingQuote quote;
  final FaucetDepositPolicy policy;
  final int chainId;
  final String campaignId;
  final String tokenId;
  final String contractAddress;
  final BigInt budgetWei;
  final BigInt perClaimWei;
  final bool enabled;
  final OwnerLifecycle6572? ownerLifecycle;

  const FaucetFundingTransferIntent({
    required this.quote,
    required this.policy,
    required this.chainId,
    required this.campaignId,
    required this.tokenId,
    required this.contractAddress,
    required this.budgetWei,
    required this.perClaimWei,
    required this.enabled,
    this.ownerLifecycle,
  });

  void validate(DateTime now) {
    policy.requireScope(
      chain: chainId,
      campaign: campaignId,
      token: tokenId,
      contract: contractAddress,
      now: now,
      asset: quote.asset,
    );
    if (ownerLifecycle != null) {
      final lc = ownerLifecycle!;
      lc.requireScope(quote.owner, chainId, tokenId, campaignId: campaignId);
      if (!lc.can('can_fund') ||
          !policy.durable ||
          lc.contract != contractAddress.toLowerCase() ||
          lc.amount != perClaimWei.toString() ||
          lc.raw['budget_wei'] != budgetWei.toString()) {
        invalid6572();
      }
    }
    if (policy.durable && ownerLifecycle == null) invalid6572();
    if (budgetWei <= BigInt.zero ||
        perClaimWei <= BigInt.zero ||
        !validOwnerAddress(quote.owner) ||
        !validOwnerAddress(quote.recipient) ||
        quote.owner.toLowerCase() == quote.recipient.toLowerCase() ||
        quote.recipient.toLowerCase() !=
            policy.recipientFor(quote.asset).toLowerCase() ||
        quote.revision != policy.revision ||
        quote.expiresAtRaw != policy.expiresAtRaw ||
        quote.amountWei <= BigInt.zero ||
        quote.amountWei.bitLength > 256 ||
        quote.gasLimit < BigInt.from(21000) ||
        quote.gasLimit > BigInt.from(8000000) ||
        quote.gasPriceWei <= BigInt.zero ||
        quote.feeWei.bitLength > 256) {
      throw StateError('Invalid reviewed funding transfer');
    }
  }

  void requireRenewedPolicy(FaucetDepositPolicy latest, DateTime now) {
    validate(now);
    latest.requireScope(
      chain: chainId,
      campaign: campaignId,
      token: tokenId,
      contract: contractAddress,
      now: now,
      asset: quote.asset,
    );
    if (!policy.sameInstruction(latest)) {
      throw StateError('Funding destination or policy changed; review again');
    }
  }
}

enum FaucetFundingTransferState {
  signedUncertain,
  submitted,
  confirmed,
  credited,
}

/// Signed hash known BEFORE broadcast. A crash after this record is written is
/// always treated as uncertain; an absent receipt is not permission to resend.
class FaucetFundingTransferRecord {
  final int chainId;
  final String owner;
  final String campaignId;
  final String tokenId;
  final String contractAddress;
  final String asset;
  final String recipient;
  final BigInt amountWei;
  final BigInt gasLimit;
  final BigInt gasPriceWei;
  final int nonce;
  final String policyRevision;
  final String policyExpiresAt;
  final String txHash;
  final FaucetDepositPolicy? originPolicy;
  final String? journaledAt;
  final OwnerLifecycle6572? ownerLifecycle;
  final FaucetFundingTransferState state;

  const FaucetFundingTransferRecord({
    required this.chainId,
    required this.owner,
    required this.campaignId,
    required this.tokenId,
    required this.contractAddress,
    required this.asset,
    required this.recipient,
    required this.amountWei,
    required this.gasLimit,
    required this.gasPriceWei,
    required this.nonce,
    required this.policyRevision,
    required this.policyExpiresAt,
    required this.txHash,
    required this.state,
    this.originPolicy,
    this.journaledAt,
    this.ownerLifecycle,
  });

  factory FaucetFundingTransferRecord.signed(
    FaucetFundingTransferIntent intent,
    String hash,
    int nonce,
    FaucetDepositPolicy policy,
  ) {
    final q = intent.quote;
    return FaucetFundingTransferRecord.fromJson({
      'chain_id': intent.chainId,
      'owner': q.owner.toLowerCase(),
      'campaign_id': intent.campaignId,
      'token_id': intent.tokenId,
      'contract': intent.contractAddress.toLowerCase(),
      'asset': q.asset,
      'recipient': q.recipient.toLowerCase(),
      'amount_wei': q.amountWei.toString(),
      'gas_limit': q.gasLimit.toString(),
      'gas_price_wei': q.gasPriceWei.toString(),
      'nonce': nonce,
      'policy_revision': policy.revision,
      'policy_expires_at': policy.expiresAtRaw,
      'tx_hash': hash.toLowerCase(),
      if (policy.durable) 'origin_policy': policy.toJson(),
      if (policy.durable)
        'journaled_at': DateTime.now().toUtc().toIso8601String(),
      if (intent.ownerLifecycle != null)
        'owner_lifecycle': intent.ownerLifecycle!.raw,
      'state': FaucetFundingTransferState.signedUncertain.name,
    });
  }

  bool get unresolved => state != FaucetFundingTransferState.credited;

  bool sameAccount(int chain, String address) =>
      chainId == chain && owner.toLowerCase() == address.toLowerCase();

  bool matchesRequest(
    FaucetFundingDepositRequest request,
    int chain,
    String token,
  ) =>
      sameAccount(chain, request.ownerAddress) &&
      campaignId == request.campaignId &&
      tokenId == token &&
      asset == request.asset &&
      txHash.toLowerCase() == request.txHash.toLowerCase();

  bool matchesObservation(FaucetFundingObservation o) =>
      matchesRequest(o.request, o.chainId, o.tokenId) &&
      contractAddress.toLowerCase() == o.contractAddress.toLowerCase() &&
      o.amountWei == amountWei &&
      o.observedNonce == nonce &&
      o.observedRecipient?.toLowerCase() == recipient.toLowerCase();

  Map<String, dynamic> toJson() => {
    'chain_id': chainId,
    'owner': owner,
    'campaign_id': campaignId,
    'token_id': tokenId,
    'contract': contractAddress,
    'asset': asset,
    'recipient': recipient,
    'amount_wei': amountWei.toString(),
    'gas_limit': gasLimit.toString(),
    'gas_price_wei': gasPriceWei.toString(),
    'nonce': nonce,
    'policy_revision': policyRevision,
    'policy_expires_at': policyExpiresAt,
    'tx_hash': txHash,
    'state': state.name,
    if (originPolicy != null) 'origin_policy': originPolicy!.toJson(),
    if (journaledAt != null) 'journaled_at': journaledAt,
    if (ownerLifecycle != null) 'owner_lifecycle': ownerLifecycle!.raw,
  };

  FaucetFundingTransferRecord withState(FaucetFundingTransferState next) =>
      FaucetFundingTransferRecord.fromJson({...toJson(), 'state': next.name});

  factory FaucetFundingTransferRecord.fromJson(Map<String, dynamic> json) {
    Never invalid() =>
        throw const FormatException('Invalid transfer journal record');
    String text(String key) {
      final value = json[key];
      if (value is! String || value.isEmpty || value.trim() != value) invalid();
      return value;
    }

    String address(String key) {
      final value = text(key);
      if (!validOwnerAddress(value)) invalid();
      return value;
    }

    String id(String key) {
      final value = text(key);
      if (!validOwnerResourceId(value)) invalid();
      return value;
    }

    BigInt amount(String key) {
      final value = text(key);
      if (!validOwnerWei(value, allowZero: false)) invalid();
      final result = BigInt.parse(value);
      if (result.bitLength > 256) invalid();
      return result;
    }

    final chain = json['chain_id'];
    final nonce = json['nonce'];
    final asset = text('asset');
    final owner = address('owner');
    final recipient = address('recipient');
    final hash = text('tx_hash');
    final revision = text('policy_revision');
    final expiry = text('policy_expires_at');
    final gas = amount('gas_limit');
    final price = amount('gas_price_wei');
    final date = DateTime.tryParse(expiry);
    if (chain is! int ||
        chain <= 0 ||
        nonce is! int ||
        nonce < 0 ||
        !const {'erc20', 'scv'}.contains(asset) ||
        owner.toLowerCase() == recipient.toLowerCase() ||
        !RegExp(r'^0x[0-9a-fA-F]{64}$').hasMatch(hash) ||
        !RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(revision) ||
        date == null ||
        !date.isUtc ||
        !expiry.endsWith('Z') ||
        gas < BigInt.from(21000) ||
        gas > BigInt.from(8000000) ||
        (gas * price).bitLength > 256) {
      invalid();
    }
    final origin =
        json['origin_policy'] == null
            ? null
            : FaucetDepositPolicy.fromJson(object6572(json['origin_policy']));
    final lifecycle = OwnerLifecycle6572.parse(json['owner_lifecycle']);
    if ((origin == null) != (lifecycle == null)) invalid6572();
    if (origin != null) {
      lifecycle!.requireScope(
        owner,
        chain,
        id('token_id'),
        campaignId: id('campaign_id'),
      );
      if (!origin.durable ||
          origin.revision != revision ||
          origin.expiresAtRaw != expiry ||
          origin.tokenContract.toLowerCase() !=
              address('contract').toLowerCase() ||
          origin.tokenContract.toLowerCase() != lifecycle.contract ||
          origin.recipientFor(asset).toLowerCase() != recipient.toLowerCase() ||
          origin.chainId != BigInt.from(chain) ||
          origin.campaignId != id('campaign_id') ||
          origin.tokenId != id('token_id') ||
          !origin.allows(asset)) {
        invalid6572();
      }
    }
    return FaucetFundingTransferRecord(
      originPolicy: origin,
      journaledAt: json['journaled_at'] as String?,
      ownerLifecycle: lifecycle,
      chainId: chain,
      owner: owner,
      campaignId: id('campaign_id'),
      tokenId: id('token_id'),
      contractAddress: address('contract'),
      asset: asset,
      recipient: recipient,
      amountWei: amount('amount_wei'),
      gasLimit: gas,
      gasPriceWei: price,
      nonce: nonce,
      policyRevision: revision,
      policyExpiresAt: expiry,
      txHash: hash,
      state: FaucetFundingTransferState.values.byName(text('state')),
    );
  }
}
