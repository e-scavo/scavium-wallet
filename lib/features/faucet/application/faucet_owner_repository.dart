import 'package:scavium_wallet/features/faucet/domain/faucet_intent_6572.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_catalog.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_reconciliation.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_recovery.dart';

final faucetOwnerRepositoryProvider = Provider<FaucetOwnerRepository>((ref) {
  return FaucetOwnerRepository(
    client: ref.read(faucetClientProvider),
    proofService: ref.read(faucetWalletProofServiceProvider),
  );
});

/// Privileged owner operations always require wallet proof, regardless of the
/// legacy public-claim proof feature flag. Never auto-replay a mutation after
/// network failure: the backend may have already committed the operation.
class FaucetOwnerRepository {
  final FaucetClient client;
  final FaucetWalletProofService proofService;

  const FaucetOwnerRepository({
    required this.client,
    required this.proofService,
  });

  Future<FaucetCatalogToken?> findOwnedToken(
    String owner,
    String tokenId,
  ) async {
    if (!validOwnerAddress(owner) || !validOwnerResourceId(tokenId)) {
      invalid6572();
    }
    FaucetCatalogToken? found;
    for (var offset = 0; offset <= 10000; offset += 100) {
      final rows = await client.ownerCatalogTokens(
        await proofService.createProof(owner),
        limit: 100,
        offset: offset,
      );
      for (final token in rows.where((t) => t.id == tokenId)) {
        if (found != null) invalid6572();
        found = token;
      }
      if (rows.length < 100) return found;
    }
    throw StateError('Owner catalog pagination did not terminate');
  }

  Future<FaucetToken> resolveFundingToken(
    String owner,
    String tokenId, {
    OwnerLifecycle6572? lifecycle,
  }) async {
    if (await client.claimChainId() != AppConfig.current.chainId) invalid6572();
    if (lifecycle != null && !lifecycle.legacy && !lifecycle.managed) {
      invalid6572();
    }
    if (lifecycle?.managed == true) {
      lifecycle!.requireScope(owner, AppConfig.current.chainId, tokenId);
      final owned = await findOwnedToken(owner, tokenId);
      final identity = owned?.ownerLifecycle;
      if (identity == null || !identity.sameIdentity(lifecycle)) invalid6572();
      if (lifecycle.campaign &&
          lifecycle.raw['token_resource_version'] != identity.version) {
        invalid6572();
      }
      return FaucetToken(
        id: tokenId,
        symbol: owned!.symbol,
        name: owned.name,
        type: 'erc20',
        address: identity.contract,
        decimals: identity.decimals,
        amountWei: identity.amount,
        dailyBudgetWei: identity.raw['daily_budget_wei'] as String,
      );
    }
    final tokens = await client.listTokens();
    final matches =
        tokens
            .where(
              (t) =>
                  t.id == tokenId &&
                  t.type == 'erc20' &&
                  validOwnerAddress(t.address ?? ''),
            )
            .toList();
    if (matches.length != 1) invalid6572();
    return matches.single;
  }

  /// UI entry point: fail closed before obtaining one-use wallet proof if
  /// on-chain metadata, configured chain, address, or freshness differs.
  /// Faucet remains authoritative for on-chain ownership and publication.
  Future<FaucetOwnerTokenRegistration> registerInspectedToken(
    FaucetOwnerTokenRegistrationRequest request,
    Erc20ContractInspection inspection, {
    DateTime? nowUtc,
  }) async {
    request.validate();
    if (inspection.chainId != AppConfig.current.chainId ||
        !inspection.isFreshAt(nowUtc ?? DateTime.now().toUtc()) ||
        !inspection.matchesMetadata(
          contract: request.contractAddress,
          tokenName: request.name,
          tokenSymbol: request.symbol,
          tokenDecimals: request.decimals,
        )) {
      throw const FaucetException(
        'Contract inspection is missing, expired or no longer matches',
      );
    }
    return registerToken(request);
  }

  Future<FaucetOwnerTokenRegistration> registerToken(
    FaucetOwnerTokenRegistrationRequest request,
  ) async {
    request.validate(); // Reject invalid fields before burning a challenge.
    final proof = await proofService.createProof(request.ownerAddress);
    return client.registerOwnerToken(request, proof);
  }

  Future<List<FaucetOwnerCampaign>> listCampaigns(
    String ownerAddress, {
    int limit = 50,
    int offset = 0,
  }) async {
    if (!validOwnerAddress(ownerAddress) ||
        limit < 1 ||
        limit > 100 ||
        offset < 0) {
      throw ArgumentError('Invalid owner campaign query');
    }
    final proof = await proofService.createProof(ownerAddress);
    return client.listOwnerCampaigns(proof, limit: limit, offset: offset);
  }

  Future<FaucetOwnerCampaign> createCampaign(
    FaucetOwnerCampaignRequest request,
  ) async {
    request.validate();
    final proof = await proofService.createProof(request.ownerAddress);
    return client.createOwnerCampaign(request, proof);
  }

  Future<FaucetOwnerCampaign> updateCampaign(
    FaucetOwnerCampaignRequest request,
  ) async {
    request.validate();
    if (request.expectedUpdatedAt == null || request.requestKey == null) {
      throw ArgumentError(
        'Owner campaign update requires CAS and a request key',
      );
    }
    final proof = await proofService.createProof(request.ownerAddress);
    return client.updateOwnerCampaign(request, proof);
  }

  /// Separate fresh challenge for each funding consultation. A GET is
  /// read-only but still cryptographically owner-scoped by Faucet.
  Future<FaucetCampaignFunding> campaignFunding(
    String ownerAddress,
    String campaignId,
  ) async {
    if (!validOwnerAddress(ownerAddress) || !validOwnerResourceId(campaignId)) {
      throw ArgumentError('Invalid owner campaign funding identity');
    }
    final proof = await proofService.createProof(ownerAddress);
    return client.getOwnerCampaignFunding(campaignId, proof);
  }

  /// Read-only, manually requested reconciliation; fresh owner proof each time.
  Future<FaucetFundingReconciliation> fundingDepositStatus(
    FaucetFundingRecoveryRecord expected, {
    void Function()? assertCurrent,
  }) async {
    expected.request.validate();
    if (!expected.submissionBlocked ||
        expected.chainId != AppConfig.current.chainId) {
      throw const FaucetException('Invalid funding reconciliation scope');
    }
    assertCurrent?.call();
    final proof = await proofService.createProof(expected.request.ownerAddress);
    assertCurrent?.call();
    final result = await client.getOwnerFundingDepositStatus(expected, proof);
    assertCurrent?.call();
    return result;
  }

  /// Private API for a future, explicitly authorized funding acceptance.
  /// Does not broadcast a transfer and must not be used by the UI before
  /// TESTNET backend deployment and separate operator authorization.
  Future<FaucetFundingDepositResult> registerConfirmedFundingDeposit(
    FaucetFundingDepositRequest request, {
    void Function()? assertCurrent,
  }) async {
    if (request.policy?.durable == true) {
      throw const FaucetException(
        'Managed credit requires specific intent proof',
      );
    }
    request.validate(); // Reject invalid evidence before burning challenge.
    request.validatePolicyFreshness();
    assertCurrent?.call();
    final proof = await proofService.createProof(request.ownerAddress);
    assertCurrent?.call();
    request.validatePolicyFreshness();
    return client.registerOwnerCampaignFundingDeposit(request, proof);
  }

  Future<void> disableCampaign(String ownerAddress, String id) async {
    if (!validOwnerAddress(ownerAddress) || !validOwnerResourceId(id)) {
      throw ArgumentError('Invalid owner campaign disable request');
    }
    final proof = await proofService.createProof(ownerAddress);
    await client.disableOwnerCampaign(
      ownerAddress: ownerAddress,
      id: id,
      proof: proof,
      requestKey: newOwnerCampaignRequestKey(),
    );
  }
}

String newOwnerCampaignRequestKey() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  final hex = bytes.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
  return 'wallet-$hex';
}
