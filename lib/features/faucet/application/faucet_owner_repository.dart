import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';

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
