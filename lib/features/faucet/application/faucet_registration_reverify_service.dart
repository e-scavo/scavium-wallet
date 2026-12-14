import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_registration_reverify_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_catalog.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';

final faucetRegistrationReverifyServiceProvider =
    Provider<FaucetRegistrationReverifyService>(
      (ref) => FaucetRegistrationReverifyService(
        client: ref.read(faucetClientProvider),
        proof: ref.read(faucetWalletProofServiceProvider),
        journal: ref.read(faucetRegistrationReverifyJournalProvider),
      ),
    );

/// A distinct, user-authorized operation on the EXISTING registration ID.
/// It never invokes POST /tokens/register and never sends after a restart
/// without an explicit user gesture. Uncertainty is resolved with signed GET.
class FaucetRegistrationReverifyService {
  final FaucetClient client;
  final FaucetWalletProofService proof;
  final FaucetRegistrationReverifyJournal journal;

  const FaucetRegistrationReverifyService({
    required this.client,
    required this.proof,
    required this.journal,
  });

  Future<FaucetRegistrationReverifyRecord?> saved(String owner) => journal.load(
    owner: owner,
    chain: AppConfig.current.chainId,
    base: client.baseUrl,
  );

  Future<FaucetOwnerRegistrationEntry?> _findExact(
    String owner,
    String registrationId, {
    void Function()? assertCurrent,
  }) async {
    // Every owner page requires a NEW challenge. Never reuse signatures.
    for (var offset = 0; offset <= 1000; offset += 100) {
      assertCurrent?.call();
      final rows = await client.ownerCatalogRegistrations(
        await proof.createProof(owner),
        limit: 100,
        offset: offset,
      );
      assertCurrent?.call();
      for (final entry in rows) {
        if (entry.id == registrationId) return entry;
      }
      if (rows.length < 100) return null;
    }
    throw const FaucetException(
      'Registration not found within the bounded owner listing; '
      'do not reverify without confirmation.',
    );
  }

  /// Performs a fresh authenticated preflight, writes the immutable snapshot
  /// to encrypted storage, then gets a fresh mutation challenge and sends ONCE.
  Future<FaucetOwnerRegistrationEntry> reverify(
    String owner,
    FaucetOwnerRegistrationEntry selected, {
    void Function()? assertCurrent,
  }) async {
    if (!validOwnerAddress(owner) || !selected.canReverify) {
      throw const FaucetException(
        'Only a complete pending ERC-20 registration may be reverified.',
      );
    }
    assertCurrent?.call();
    if (await saved(owner) != null) {
      throw const FaucetException(
        'Re-verification already recorded. Reconcile read-only; never resend.',
      );
    }
    final fresh = await _findExact(
      owner,
      selected.id,
      assertCurrent: assertCurrent,
    );
    if (fresh == null || !fresh.canReverify || !selected.sameOriginal(fresh)) {
      throw const FaucetException(
        'Existing registration changed or is not pending; no mutation sent.',
      );
    }
    assertCurrent?.call();
    final intent = FaucetRegistrationReverifyRecord(
      owner: owner.toLowerCase(),
      baseUrl: client.baseUrl,
      chainId: AppConfig.current.chainId,
      original: fresh,
      preparedUtc: DateTime.now().toUtc(),
    );
    await journal.prepare(intent);
    late final FaucetWalletProof newProof;
    try {
      assertCurrent?.call();
      newProof = await proof.createProof(owner);
      assertCurrent?.call();
    } catch (_) {
      // No reverify POST has been invoked. Preserve the cancelled intent in
      // the encrypted history, without locking the next *explicit* attempt.
      await journal.markNotSent(intent);
      rethrow;
    }
    // Do not catch to replay: even an EOF/503 may follow a durable commit.
    final approved = await client.reverifyOwnerRegistration(fresh.id, newProof);
    assertCurrent?.call();
    await journal.resolve(intent, approved);
    return approved;
  }

  /// Safe after timeout, EOF, HTTP 503 or restart. NEVER invokes a mutation.
  /// Does not clear uncertainty if still pending or if identity/economics
  /// differ; human inspection is required before any other authorization.
  Future<FaucetOwnerRegistrationEntry?> reconcile(
    String owner, {
    void Function()? assertCurrent,
  }) async {
    assertCurrent?.call();
    final record = await saved(owner);
    if (record == null) return null;
    final fresh = await _findExact(
      owner,
      record.original.id,
      assertCurrent: assertCurrent,
    );
    if (fresh == null || !record.original.sameOriginal(fresh)) {
      throw const FaucetException(
        'Registration missing or changed; original journal retained.',
      );
    }
    if (record.unresolved && fresh.status == 'approved') {
      assertCurrent?.call();
      await journal.resolve(record, fresh);
    }
    return fresh;
  }
}
