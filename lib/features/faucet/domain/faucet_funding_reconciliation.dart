import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_recovery.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';

/// Authenticated, exact-hash ledger observation (proposed Faucet 6566).
/// A negative result is temporary, never a reservation or spending authority.
class FaucetFundingReconciliation {
  final FaucetFundingRecoveryRecord scope;
  final bool credited;
  final BigInt amountWei;
  final DateTime checkedAt;

  const FaucetFundingReconciliation._(
    this.scope,
    this.credited,
    this.amountWei,
    this.checkedAt,
  );

  factory FaucetFundingReconciliation.fromJson(
    Map<String, dynamic> json,
    FaucetFundingRecoveryRecord expected,
  ) {
    final request = expected.request;
    request.validate();
    final amount = json['credited_amount_wei'];
    final owner = json['owner_address'];
    final hash = json['tx_hash'];
    final status = json['status'];
    if (!expected.submissionBlocked ||
        expected.confirmations <= 0 ||
        !validOwnerAddress(expected.observedRecipient ?? '') ||
        !validOwnerWei(expected.amountWei ?? '', allowZero: false) ||
        json['chain_id'] != expected.chainId.toString() ||
        json['campaign_id'] != request.campaignId ||
        json['token_id'] != expected.tokenId ||
        owner is! String ||
        !validOwnerAddress(owner) ||
        owner.toLowerCase() != request.ownerAddress.toLowerCase() ||
        json['asset'] != request.asset ||
        hash is! String ||
        !RegExp(r'^0x[0-9a-fA-F]{64}$').hasMatch(hash) ||
        hash.toLowerCase() != request.txHash.toLowerCase() ||
        (status != 'credited' && status != 'not_credited') ||
        amount is! String ||
        !validOwnerWei(amount, allowZero: true) ||
        (status == 'credited' && amount != expected.amountWei) ||
        (status == 'not_credited' && amount != '0')) {
      throw const FaucetInvalidResponseError(
        'Funding reconciliation response does not match the saved deposit',
      );
    }
    return FaucetFundingReconciliation._(
      expected,
      status == 'credited',
      BigInt.parse(amount),
      DateTime.now().toUtc(),
    );
  }

  /// Short lifetime only for the in-process transition immediately after GET.
  bool freshAt(DateTime now) {
    final age = now.toUtc().difference(checkedAt);
    return !age.isNegative && age <= const Duration(seconds: 30);
  }

  bool matches(FaucetFundingRecoveryRecord record) =>
      scope.sameScope(record) &&
      scope.state == record.state &&
      scope.amountWei == record.amountWei &&
      scope.observedRecipient?.toLowerCase() ==
          record.observedRecipient?.toLowerCase() &&
      scope.confirmations == record.confirmations;
}
