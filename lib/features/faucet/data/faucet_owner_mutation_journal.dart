import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/providers/service_providers.dart';
import 'package:scavium_wallet/core/services/secure_storage_service.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_mutation.dart';
import 'package:web3dart/crypto.dart';

final faucetOwnerMutationJournalProvider = Provider<FaucetOwnerMutationJournal>(
  (ref) => FaucetOwnerMutationJournal(ref.read(secureStorageProvider)),
);

/// A single outstanding owner mutation per account/chain/backend.
/// No one-use signatures are written. A cached intent may contain an invitation
/// secret, so only secure storage and owner-scoped UI may access it.
class FaucetOwnerMutationJournal {
  final SecureStorageService storage;
  const FaucetOwnerMutationJournal(this.storage);

  static Future<void> _tail = Future<void>.value();

  static Future<T> _serial<T>(Future<T> Function() work) {
    final task = _tail.then((_) => work());
    final release = task.then<void>((_) {}, onError: (Object _) {});
    _tail = release;
    release.whenComplete(() {
      if (identical(_tail, release)) _tail = Future<void>.value();
    });
    return task;
  }

  String _key(String owner, int chain, String base) {
    if (owner.isEmpty || chain <= 0 || base.isEmpty) {
      throw const FaucetException('Invalid owner journal context');
    }
    return 'wallet_owner_mutation_v1_${bytesToHex(keccakUtf8(
      jsonEncode([base, chain, owner.toLowerCase()]),
    ))}';
  }

  Future<FaucetOwnerMutationIntent?> load({
    required String owner, required int chain, required String base,
  }) => _serial(() async {
    final data = await storage.read(_key(owner, chain, base));
    if (data == null) return null;
    final value = FaucetOwnerMutationIntent.fromJson(jsonDecode(data));
    if (value.baseUrl != base ||
        value.chainId != chain ||
        value.ownerAddress.toLowerCase() != owner.toLowerCase()) {
      throw const FormatException('Owner mutation account mismatch');
    }
    return value;
  });

  Future<void> prepare(FaucetOwnerMutationIntent intent) => _serial(() async {
    intent.validate();
    final key = _key(intent.ownerAddress, intent.chainId, intent.baseUrl);
    final old = await storage.read(key);
    if (old != null) {
      final existing = FaucetOwnerMutationIntent.fromJson(jsonDecode(old));
      if (existing.digest != intent.digest) {
        throw const FaucetException(
          'An owner mutation is unresolved. Recover it with its original key before starting another.',
        );
      }
      return; // Same persisted intent. It is not resent automatically.
    }
    await storage.writeAndVerify(key, jsonEncode(intent.toJson()));
  });

  Future<void> acknowledge(FaucetOwnerMutationIntent intent) =>
      _serial(() async {
        final key = _key(intent.ownerAddress, intent.chainId, intent.baseUrl);
        final data = await storage.read(key);
        if (data == null ||
            FaucetOwnerMutationIntent.fromJson(jsonDecode(data)).digest !=
                intent.digest) {
          throw const FaucetException(
            'Owner mutation journal changed before acknowledgement.',
          );
        }
        // Only an authenticated HTTP 200 status=ok is a positive acknowledgement.
        await storage.delete(key);
        if (await storage.read(key) != null) {
          throw const FaucetException('Could not clear the mutation journal.');
        }
      });
}
