import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:web3dart/crypto.dart';
import 'package:web3dart/web3dart.dart';

class FaucetFundingOwnerBalances {
  final BigInt nativeWei;
  final BigInt tokenWei;
  final String contractAddress;
  final String? symbol;
  final int? decimals;

  const FaucetFundingOwnerBalances({
    required this.nativeWei,
    required this.tokenWei,
    required this.contractAddress,
    this.symbol,
    this.decimals,
  });
}

/// Local observation, not a ledger acknowledgement. A recipient decoded
/// from a transaction is not an authorized Faucet destination.
class FaucetFundingObservation {
  final int chainId;
  final String tokenId;
  final String contractAddress;
  final FaucetFundingDepositRequest request;
  final String? observedRecipient;
  final BigInt? amountWei;
  final int confirmations;
  final int? observedNonce;
  final String? observedBlockHash;
  final int? observedBlockNumber;
  final bool verifiedDestination;

  const FaucetFundingObservation({
    required this.chainId,
    required this.tokenId,
    required this.contractAddress,
    required this.request,
    this.observedRecipient,
    this.amountWei,
    this.confirmations = 0,
    this.observedNonce,
    this.observedBlockHash,
    this.observedBlockNumber,
    this.verifiedDestination = false,
  });

  bool get confirmed => confirmations > 0;
  bool get readyForRegistration => confirmed && verifiedDestination;

  void validate() {
    request.validate();
    final amount = amountWei;
    if (chainId <= 0 ||
        !validOwnerResourceId(tokenId) ||
        !validOwnerAddress(contractAddress) ||
        confirmations < 0 ||
        (observedNonce != null && observedNonce! < 0) ||
        (confirmed &&
            (!validOwnerAddress(observedRecipient ?? '') ||
                amount == null ||
                amount <= BigInt.zero ||
                amount.bitLength > 256)) ||
        (!confirmed &&
            (observedRecipient != null ||
                amount != null ||
                observedNonce != null ||
                verifiedDestination))) {
      throw const FaucetException('Invalid local deposit observation');
    }
  }

  /// Strict read-only observation of direct owner transfers. The block hash
  /// and transaction index are supplied from the same chain-checked RPC
  /// endpoint as the transaction and receipt. No recipient is trusted here.
  static FaucetFundingObservation inspect({
    required int chainId,
    required String tokenId,
    required FaucetFundingDepositRequest request,
    required String contractAddress,
    required TransactionInformation? transaction,
    required TransactionReceipt? receipt,
    required Map<String, dynamic>? canonicalBlock,
    required int head,
  }) {
    request.validate();
    if (chainId <= 0 ||
        !validOwnerResourceId(tokenId) ||
        !validOwnerAddress(contractAddress)) {
      throw const FaucetException('Invalid deposit chain or token identity');
    }
    final owner = request.ownerAddress.toLowerCase();
    final hash = request.txHash.toLowerCase();
    if (transaction == null) {
      if (receipt != null) {
        throw const FaucetException('Deposit transaction/receipt mismatch');
      }
      return FaucetFundingObservation(
        chainId: chainId,
        tokenId: tokenId,
        contractAddress: contractAddress,
        request: request,
      );
    }
    if (transaction.hash.toLowerCase() != hash ||
        transaction.from.hex.toLowerCase() != owner) {
      throw const FaucetException('Transaction does not belong to this owner');
    }
    final to = transaction.to?.hex.toLowerCase();
    if (to == null || !validOwnerAddress(to)) {
      throw const FaucetException('Deposit is not a direct transfer');
    }
    final input = bytesToHex(transaction.input).toLowerCase();
    late final String recipient;
    late final BigInt amount;
    if (request.asset == 'scv') {
      if (input.isNotEmpty) {
        throw const FaucetException(
          'SCV deposit must be a plain native transfer',
        );
      }
      recipient = to;
      amount = transaction.value.getInWei;
    } else {
      if (to != contractAddress.toLowerCase() ||
          transaction.value.getInWei != BigInt.zero ||
          input.length != 136 ||
          !input.startsWith('a9059cbb') ||
          input.substring(8, 32) != '000000000000000000000000') {
        throw const FaucetException(
          'Transaction is not a direct transfer of this token',
        );
      }
      recipient = '0x${input.substring(32, 72)}';
      amount = BigInt.parse(input.substring(72), radix: 16);
    }
    if (!validOwnerAddress(recipient) ||
        amount <= BigInt.zero ||
        amount.bitLength > 256) {
      throw const FaucetException('Invalid transfer recipient or amount');
    }
    if (receipt == null) {
      return FaucetFundingObservation(
        chainId: chainId,
        tokenId: tokenId,
        contractAddress: contractAddress,
        request: request,
      );
    }
    final blockHash =
        bytesToHex(receipt.blockHash, include0x: true).toLowerCase();
    final height = receipt.blockNumber.blockNum;
    final transactions = canonicalBlock?['transactions'];
    if (receipt.status != true ||
        bytesToHex(receipt.transactionHash, include0x: true).toLowerCase() !=
            hash ||
        receipt.from?.hex.toLowerCase() != owner ||
        receipt.to?.hex.toLowerCase() != to ||
        !receipt.blockNumber.useAbsolute ||
        !transaction.blockNumber.useAbsolute ||
        transaction.blockNumber.blockNum != height ||
        transaction.blockHash?.toLowerCase() != blockHash ||
        transaction.transactionIndex != receipt.transactionIndex ||
        canonicalBlock?['hash'] is! String ||
        (canonicalBlock!['hash'] as String).toLowerCase() != blockHash ||
        transactions is! List ||
        receipt.transactionIndex < 0 ||
        receipt.transactionIndex >= transactions.length ||
        transactions[receipt.transactionIndex] is! String ||
        (transactions[receipt.transactionIndex] as String).toLowerCase() !=
            hash ||
        height < 0 ||
        head < height) {
      throw const FaucetException(
        'Deposit receipt is failed, inconsistent or non-canonical',
      );
    }
    if (request.asset == 'erc20') {
      const transferTopic =
          '0xddf252ad1be2c89b69c2b068fc378daa952ba7f163c4a11628f55a4df523b3ef';
      final fromTopic = '0x${owner.substring(2).padLeft(64, '0')}';
      final toTopic = '0x${recipient.substring(2).padLeft(64, '0')}';
      final amountData = '0x${amount.toRadixString(16).padLeft(64, '0')}';
      // Faucet's exact Transfer rule: one event from this token with
      // matching direct sender, recipient and amount. Other token Transfer
      // events make the transaction ambiguous for deposit purposes.
      final events =
          receipt.logs
              .where(
                (log) =>
                    log.address?.hex.toLowerCase() == to &&
                    log.topics?.isNotEmpty == true &&
                    log.topics!.first?.toLowerCase() == transferTopic,
              )
              .toList();
      if (events.length != 1) {
        throw const FaucetException(
          'Expected exactly one token Transfer event',
        );
      }
      final log = events.single;
      final topics = log.topics!;
      if (log.removed == true ||
          topics.length != 3 ||
          topics[1]?.toLowerCase() != fromTopic ||
          topics[2]?.toLowerCase() != toTopic ||
          log.data?.toLowerCase() != amountData ||
          log.transactionHash?.toLowerCase() != hash ||
          log.blockHash?.toLowerCase() != blockHash ||
          log.blockNum != height) {
        throw const FaucetException(
          'Token Transfer event does not match the direct deposit',
        );
      }
    }
    return FaucetFundingObservation(
      chainId: chainId,
      tokenId: tokenId,
      contractAddress: contractAddress,
      request: request,
      observedRecipient: recipient,
      amountWei: amount,
      confirmations: head - height + 1,
      observedNonce: transaction.nonce,
      observedBlockHash: blockHash,
      observedBlockNumber: height,
      // Observation alone does not authorize the destination.
      verifiedDestination: false,
    )..validate();
  }
}

enum FaucetFundingRecoveryState {
  pending,
  confirmedUnverifiedDestination,
  verified,
  rejectedNoCredit,
  submittedUnknown,
  credited,
  creditedSnapshotPending,
  alreadyCredited,
}

/// Public, non-secret state transition history. Legacy v1 records have no
/// history field; their current state is retained as the first transition's
/// starting point rather than inventing historical timestamps.
class FaucetFundingRecoveryEvent {
  final String atUtc;
  final FaucetFundingRecoveryState from;
  final FaucetFundingRecoveryState to;
  final String reason;

  const FaucetFundingRecoveryEvent(this.atUtc, this.from, this.to, this.reason);

  static const reasons = {
    'state_transition',
    'submission_started',
    'server_not_credited',
    'reconciled_submission_started',
    'server_credited',
    'post_422_invalid',
  };

  Map<String, dynamic> toJson() => {
    'at_utc': atUtc,
    'from': from.name,
    'to': to.name,
    'reason': reason,
  };

  factory FaucetFundingRecoveryEvent.fromJson(Map<String, dynamic> json) {
    final at = json['at_utc'];
    final from = json['from'];
    final to = json['to'];
    final reason = json['reason'];
    if (at is! String ||
        !at.endsWith('Z') ||
        DateTime.tryParse(at) == null ||
        from is! String ||
        to is! String ||
        reason is! String ||
        !reasons.contains(reason)) {
      throw const FormatException('Invalid funding recovery event');
    }
    return FaucetFundingRecoveryEvent(
      at,
      FaucetFundingRecoveryState.values.byName(from),
      FaucetFundingRecoveryState.values.byName(to),
      reason,
    );
  }
}

/// A durable public-metadata record, never a proof or a private key.
/// Even a locally verified record must be inspected anew before submission.
class FaucetFundingRecoveryRecord {
  final int chainId;
  final String tokenId;
  final String contractAddress;
  final FaucetFundingDepositRequest request;
  final FaucetFundingRecoveryState state;
  final String? observedRecipient;
  final String? amountWei;
  final int confirmations;
  final List<FaucetFundingRecoveryEvent> history;

  const FaucetFundingRecoveryRecord({
    required this.chainId,
    required this.tokenId,
    required this.contractAddress,
    required this.request,
    required this.state,
    required this.observedRecipient,
    required this.amountWei,
    required this.confirmations,
    this.history = const [],
  });

  factory FaucetFundingRecoveryRecord.fromObservation(
    FaucetFundingObservation o,
  ) {
    o.validate();
    return FaucetFundingRecoveryRecord(
      chainId: o.chainId,
      tokenId: o.tokenId,
      contractAddress: o.contractAddress,
      request: o.request,
      state:
          o.readyForRegistration
              ? FaucetFundingRecoveryState.verified
              : o.confirmed
              ? FaucetFundingRecoveryState.confirmedUnverifiedDestination
              : FaucetFundingRecoveryState.pending,
      observedRecipient: o.observedRecipient,
      amountWei: o.amountWei?.toString(),
      confirmations: o.confirmations,
    );
  }

  bool get submissionBlocked =>
      state.index >= FaucetFundingRecoveryState.submittedUnknown.index;

  bool sameScope(FaucetFundingRecoveryRecord other) =>
      chainId == other.chainId &&
      tokenId == other.tokenId &&
      contractAddress.toLowerCase() == other.contractAddress.toLowerCase() &&
      request.ownerAddress.toLowerCase() ==
          other.request.ownerAddress.toLowerCase() &&
      request.campaignId == other.request.campaignId &&
      request.asset == other.request.asset &&
      request.txHash.toLowerCase() == other.request.txHash.toLowerCase();

  bool matchesObservation(FaucetFundingObservation observation) {
    final other = FaucetFundingRecoveryRecord.fromObservation(observation);
    return sameScope(other) &&
        observation.readyForRegistration &&
        amountWei == other.amountWei &&
        observedRecipient?.toLowerCase() ==
            other.observedRecipient?.toLowerCase();
  }

  FaucetFundingRecoveryRecord withHistory(
    List<FaucetFundingRecoveryEvent> events,
  ) => FaucetFundingRecoveryRecord(
    chainId: chainId,
    tokenId: tokenId,
    contractAddress: contractAddress,
    request: request,
    state: state,
    observedRecipient: observedRecipient,
    amountWei: amountWei,
    confirmations: confirmations,
    history: List.unmodifiable(events),
  );

  FaucetFundingRecoveryRecord withState(
    FaucetFundingRecoveryState next, {
    String reason = 'state_transition',
  }) => FaucetFundingRecoveryRecord(
    chainId: chainId,
    tokenId: tokenId,
    contractAddress: contractAddress,
    request: request,
    state: next,
    observedRecipient: observedRecipient,
    amountWei: amountWei,
    confirmations: confirmations,
    history: List.unmodifiable([
      ...history,
      FaucetFundingRecoveryEvent(
        DateTime.now().toUtc().toIso8601String(),
        state,
        next,
        reason,
      ),
    ]),
  );

  Map<String, dynamic> toJson() => {
    'chain_id': chainId,
    'token_id': tokenId,
    'contract_address': contractAddress.toLowerCase(),
    'owner_address': request.ownerAddress.toLowerCase(),
    'campaign_id': request.campaignId,
    'asset': request.asset,
    'tx_hash': request.txHash.toLowerCase(),
    'state': state.name,
    'observed_recipient': observedRecipient,
    'amount_wei': amountWei,
    'confirmations': confirmations,
    if (history.isNotEmpty) 'history': history.map((e) => e.toJson()).toList(),
  };

  factory FaucetFundingRecoveryRecord.fromJson(Map<String, dynamic> json) {
    final chain = json['chain_id'];
    final token = json['token_id'];
    final contract = json['contract_address'];
    final owner = json['owner_address'];
    final campaign = json['campaign_id'];
    final asset = json['asset'];
    final hash = json['tx_hash'];
    final state = json['state'];
    final recipient = json['observed_recipient'];
    final amount = json['amount_wei'];
    final confirmations = json['confirmations'];
    final rawHistory = json['history'];
    if (rawHistory != null && rawHistory is! List) {
      throw const FormatException('Invalid funding recovery history');
    }
    final history = <FaucetFundingRecoveryEvent>[];
    for (final event in rawHistory is List ? rawHistory : const <dynamic>[]) {
      if (event is! Map) {
        throw const FormatException('Invalid funding recovery event');
      }
      history.add(
        FaucetFundingRecoveryEvent.fromJson(Map<String, dynamic>.from(event)),
      );
    }
    if (chain is! int ||
        token is! String ||
        contract is! String ||
        owner is! String ||
        campaign is! String ||
        asset is! String ||
        hash is! String ||
        state is! String ||
        confirmations is! int ||
        (recipient != null && recipient is! String) ||
        (amount != null &&
            (amount is! String || !validOwnerWei(amount, allowZero: false)))) {
      throw const FormatException('Invalid funding recovery record');
    }
    final parsed = FaucetFundingRecoveryState.values.byName(state);
    if (history.isNotEmpty && history.last.to != parsed) {
      throw const FormatException('Funding recovery history/state mismatch');
    }
    for (var i = 1; i < history.length; i++) {
      if (history[i - 1].to != history[i].from) {
        throw const FormatException('Discontinuous funding recovery history');
      }
    }
    final request = FaucetFundingDepositRequest(
      ownerAddress: owner,
      campaignId: campaign,
      asset: asset,
      txHash: hash,
    );
    final observation = FaucetFundingObservation(
      chainId: chain,
      tokenId: token,
      contractAddress: contract,
      request: request,
      observedRecipient: recipient as String?,
      amountWei: amount == null ? null : BigInt.parse(amount as String),
      confirmations: confirmations,
      verifiedDestination:
          parsed.index >= FaucetFundingRecoveryState.verified.index,
    );
    observation.validate();
    if ((parsed == FaucetFundingRecoveryState.pending) ==
        observation.confirmed) {
      throw const FormatException('Inconsistent funding recovery state');
    }
    return FaucetFundingRecoveryRecord(
      chainId: chain,
      tokenId: token,
      contractAddress: contract,
      request: request,
      state: parsed,
      observedRecipient: recipient,
      amountWei: amount as String?,
      confirmations: confirmations,
      history: List.unmodifiable(history),
    );
  }
}
