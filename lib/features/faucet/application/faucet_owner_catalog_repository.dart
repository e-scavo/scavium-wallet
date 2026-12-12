import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_owner_mutation_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_catalog.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_mutation.dart';

final faucetOwnerCatalogRepositoryProvider =
    Provider<FaucetOwnerCatalogRepository>(
      (ref) => FaucetOwnerCatalogRepository(
        client: ref.read(faucetClientProvider),
        proofService: ref.read(faucetWalletProofServiceProvider),
        journal: ref.read(faucetOwnerMutationJournalProvider),
      ),
    );

/// Owner catalogue and audience management. The backend remains authoritative
/// for on-chain ownership, scope, publication, curation and distribution.
class FaucetOwnerCatalogRepository {
  final FaucetClient client;
  final FaucetWalletProofService proofService;
  final FaucetOwnerMutationJournal journal;

  const FaucetOwnerCatalogRepository({
    required this.client,
    required this.proofService,
    required this.journal,
  });

  void _requireOwner(String owner) {
    if (!validOwnerAddress(owner)) {
      throw const FaucetException('Invalid active owner');
    }
  }

  Future<List<FaucetCatalogToken>> publicTokens({int offset = 0}) =>
      client.catalogTokens(offset: offset);

  Future<List<FaucetCatalogCampaign>> publicCampaigns(
    String tokenId, {
    String? address,
    int offset = 0,
  }) => client.catalogCampaigns(tokenId, address: address, offset: offset);

  Future<List<FaucetCatalogToken>> myTokens(
    String owner, {
    int offset = 0,
  }) async {
    _requireOwner(owner);
    return client.ownerCatalogTokens(
      await proofService.createProof(owner),
      offset: offset,
    );
  }

  Future<List<FaucetOwnerRegistrationEntry>> myRegistrations(
    String owner, {
    int offset = 0,
  }) async {
    _requireOwner(owner);
    return client.ownerCatalogRegistrations(
      await proofService.createProof(owner),
      offset: offset,
    );
  }

  Future<List<FaucetOwnerInvitation>> invitations(
    String owner,
    String campaign, {
    int offset = 0,
  }) async {
    _requireOwner(owner);
    return client.ownerCampaignInvitations(
      campaign,
      await proofService.createProof(owner),
      offset: offset,
    );
  }

  Future<List<FaucetOwnerAllowlistEntry>> allowlist(
    String owner,
    String campaign, {
    int offset = 0,
  }) async {
    _requireOwner(owner);
    return client.ownerCampaignAllowlist(
      campaign,
      await proofService.createProof(owner),
      offset: offset,
    );
  }

  Future<List<FaucetOwnerClaimEntry>> claims(
    String owner,
    String campaign, {
    int offset = 0,
  }) async {
    _requireOwner(owner);
    return client.ownerCampaignClaims(
      campaign,
      await proofService.createProof(owner),
      offset: offset,
    );
  }

  Future<FaucetOwnerMutationIntent?> unresolved(String owner) {
    _requireOwner(owner);
    return journal.load(
      owner: owner,
      chain: AppConfig.current.chainId,
      base: client.baseUrl,
    );
  }

  /// Persist before signing, prevent parallel distinct writes, refresh proof
  /// per call. Uncertain outcomes remain blocked until an explicitly selected
  /// retry of the SAME payload and key returns 200 status=ok.
  Future<FaucetOwnerMutationResult> submit(
    FaucetOwnerMutationIntent intent, {
    void Function()? assertCurrent,
  }) async {
    _requireScope(intent);
    assertCurrent?.call();
    await journal.prepare(intent);
    assertCurrent?.call();
    final proof = await proofService.createProof(intent.ownerAddress);
    assertCurrent?.call();
    final persisted = await journal.load(
      owner: intent.ownerAddress,
      chain: intent.chainId,
      base: intent.baseUrl,
    );
    if (persisted == null || persisted.digest != intent.digest) {
      throw const FaucetException(
        'Owner mutation differs from persisted original before network write.',
      );
    }
    assertCurrent?.call();
    final response = await client.mutateOwnerCatalog(intent, proof);
    assertCurrent?.call();
    await journal.acknowledge(intent);
    return response;
  }

  Future<FaucetOwnerMutationResult> retrySaved(
    String owner, {
    void Function()? assertCurrent,
  }) async {
    assertCurrent?.call();
    final saved = await unresolved(owner);
    if (saved == null) {
      throw const FaucetException('No unresolved owner mutation to retry.');
    }
    return submit(saved, assertCurrent: assertCurrent);
  }

  void _requireScope(FaucetOwnerMutationIntent intent) {
    intent.validate();
    if (intent.baseUrl != client.baseUrl ||
        intent.chainId != AppConfig.current.chainId) {
      throw const FaucetException('Owner mutation network mismatch');
    }
  }
}
