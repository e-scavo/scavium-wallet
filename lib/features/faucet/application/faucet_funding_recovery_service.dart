import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_repository.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_recovery.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';

final faucetFundingRecoveryServiceProvider =
    Provider<FaucetFundingRecoveryService>(
      (ref) => ReadOnlyFaucetFundingRecoveryService(
        ref.read(faucetClientProvider),
        ref.read(scaviumRpcServiceProvider),
        ref.read(faucetOwnerRepositoryProvider),
      ),
    );

abstract class FaucetFundingRecoveryService {
  Future<FaucetFundingOwnerBalances> readBalances({
    required String owner,
    required String tokenId,
  });

  Future<FaucetFundingObservation> inspect({
    required FaucetFundingDepositRequest request,
    required String tokenId,
  });
}

/// Chain observation is read-only. A fresh authenticated 6564 policy is
/// required before evidence can be registered; older backends remain read-only.
class ReadOnlyFaucetFundingRecoveryService
    implements FaucetFundingRecoveryService {
  final FaucetClient client;
  final ScaviumRpcService rpc;
  final FaucetOwnerRepository ownerRepository;

  const ReadOnlyFaucetFundingRecoveryService(
    this.client,
    this.rpc,
    this.ownerRepository,
  );

  Future<FaucetToken> _token(String tokenId) async {
    if (!validOwnerResourceId(tokenId) ||
        await client.claimChainId() != AppConfig.current.chainId) {
      throw const FaucetException('Faucet network or token identity mismatch');
    }
    final tokens = await client.listTokens();
    final matches = tokens.where((t) => t.id == tokenId).toList();
    if (matches.length != 1 ||
        matches.single.type.toLowerCase() != 'erc20' ||
        !validOwnerAddress(matches.single.address ?? '')) {
      throw const FaucetException(
        'Token contract is not verified by the current catalog',
      );
    }
    return matches.single;
  }

  @override
  Future<FaucetFundingOwnerBalances> readBalances({
    required String owner,
    required String tokenId,
  }) async {
    if (!validOwnerAddress(owner)) {
      throw const FaucetException('Invalid owner balance scope');
    }
    final token = await _token(tokenId);
    final balances = await rpc.readFaucetFundingOwnerBalances(
      owner: owner,
      contractAddress: token.address!,
    );
    return FaucetFundingOwnerBalances(
      nativeWei: balances.nativeWei,
      tokenWei: balances.tokenWei,
      contractAddress: balances.contractAddress,
      symbol: token.symbol,
      decimals: token.decimals,
    );
  }

  @override
  Future<FaucetFundingObservation> inspect({
    required FaucetFundingDepositRequest request,
    required String tokenId,
  }) async {
    request.validate();
    final token = await _token(tokenId);
    final snapshot = await ownerRepository.campaignFunding(
      request.ownerAddress,
      request.campaignId,
    );
    if (snapshot.tokenId != tokenId ||
        snapshot.campaignId != request.campaignId) {
      throw const FaucetException('Funding snapshot identity mismatch');
    }
    final observation = await rpc.observeFaucetFundingTransfer(
      request: request,
      tokenId: tokenId,
      contractAddress: token.address!,
    );
    final policy = snapshot.depositPolicy;
    if (policy == null || !observation.confirmed) return observation;
    policy.requireScope(
      chain: observation.chainId,
      campaign: request.campaignId,
      token: tokenId,
      contract: token.address!,
      now: DateTime.now().toUtc(),
      asset: request.asset,
    );
    if (observation.confirmations < policy.minConfirmations ||
        observation.observedRecipient?.toLowerCase() !=
            policy.recipientFor(request.asset).toLowerCase()) {
      return observation;
    }
    return FaucetFundingObservation(
      chainId: observation.chainId,
      tokenId: tokenId,
      contractAddress: observation.contractAddress,
      request: FaucetFundingDepositRequest(
        ownerAddress: request.ownerAddress,
        campaignId: request.campaignId,
        asset: request.asset,
        txHash: request.txHash,
        policy: policy,
      ),
      observedRecipient: observation.observedRecipient,
      amountWei: observation.amountWei,
      confirmations: observation.confirmations,
      observedNonce: observation.observedNonce,
      verifiedDestination: true,
    )..validate();
  }
}
