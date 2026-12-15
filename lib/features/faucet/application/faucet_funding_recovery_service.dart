import 'package:scavium_wallet/features/faucet/data/faucet_funding_transfer_journal.dart';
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
        transferJournal: ref.read(faucetFundingTransferJournalProvider),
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
  final FaucetFundingTransferJournal? transferJournal;

  const ReadOnlyFaucetFundingRecoveryService(
    this.client,
    this.rpc,
    this.ownerRepository, {
    this.transferJournal,
  });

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
    final owned =
        await client.ownerContract6572()
            ? await ownerRepository.findOwnedToken(owner, tokenId)
            : null;
    if (owned?.ownerLifecycle != null &&
        !owned!.ownerLifecycle!.managed &&
        !owned.ownerLifecycle!.legacy) {
      throw const FaucetException('Owner lifecycle is blocked');
    }
    final token =
        owned?.ownerLifecycle?.managed == true
            ? await ownerRepository.resolveFundingToken(
              owner,
              tokenId,
              lifecycle: owned!.ownerLifecycle,
            )
            : await _token(tokenId);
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
    final snapshot = await ownerRepository.campaignFunding(
      request.ownerAddress,
      request.campaignId,
    );
    if (snapshot.tokenId != tokenId ||
        snapshot.campaignId != request.campaignId) {
      throw const FaucetException('Funding snapshot identity mismatch');
    }
    final lifecycle = snapshot.ownerLifecycle;
    if (lifecycle != null && !lifecycle.managed && !lifecycle.legacy) {
      throw const FaucetException('Owner lifecycle is blocked');
    }
    final token =
        lifecycle?.managed == true
            ? await ownerRepository.resolveFundingToken(
              request.ownerAddress,
              tokenId,
              lifecycle: lifecycle,
            )
            : await _token(tokenId);
    final observation = await rpc.observeFaucetFundingTransfer(
      request: request,
      tokenId: tokenId,
      contractAddress: token.address!,
    );
    final policy = snapshot.depositPolicy;
    if (policy == null || !observation.confirmed) return observation;
    var depth = policy.minConfirmations;
    if (lifecycle?.managed == true) {
      final saved = await transferJournal?.listFor(
        AppConfig.current.chainId,
        request.ownerAddress,
      );
      final matches =
          saved
              ?.where(
                (r) => r.matchesRequest(
                  request,
                  AppConfig.current.chainId,
                  tokenId,
                ),
              )
              .toList();
      if (matches == null ||
          matches.length != 1 ||
          matches.single.originPolicy == null ||
          matches.single.ownerLifecycle == null ||
          !matches.single.ownerLifecycle!.sameIdentity(lifecycle!) ||
          !matches.single.originPolicy!.compatibleOrigin(
            policy,
            request.asset,
          ) ||
          !matches.single.matchesObservation(observation)) {
        return observation;
      }
      final origin = matches.single.originPolicy!;
      if (origin.minConfirmations > depth) depth = origin.minConfirmations;
    } else if (policy.durable || lifecycle != null && !lifecycle.legacy) {
      return observation;
    }

    policy.requireScope(
      chain: observation.chainId,
      campaign: request.campaignId,
      token: tokenId,
      contract: token.address!,
      now: DateTime.now().toUtc(),
      asset: request.asset,
    );
    if (observation.confirmations < depth ||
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
      observedBlockHash: observation.observedBlockHash,
      observedBlockNumber: observation.observedBlockNumber,
      verifiedDestination: true,
    )..validate();
  }
}
