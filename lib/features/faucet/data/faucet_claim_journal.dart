import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/providers/service_providers.dart';
import 'package:scavium_wallet/core/services/secure_storage_service.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_claim_review.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:web3dart/crypto.dart';

final faucetClaimJournalProvider = Provider<FaucetClaimJournal>(
  (ref) => FaucetClaimJournal(ref.read(secureStorageProvider)),
);
final faucetPendingClaimProvider = FutureProvider<FaucetClaimIntent?>(
  (ref) => ref.read(faucetClaimJournalProvider).pending(),
);

/// The digest binds exact reviewed identity, amount and optional metadata.
/// No proof, invitation, CAPTCHA, raw URL or fingerprint is stored.
class FaucetClaimIntent {
  final String key;
  final String digest;
  const FaucetClaimIntent(this.key, this.digest);

  factory FaucetClaimIntent.reviewed(
    FaucetClaimReview review,
    FaucetClaimRequest request,
    String baseUrl,
  ) {
    final key = request.idempotencyKey;
    if (key == null || !RegExp(r'^wallet-claim-[a-f0-9]{32}$').hasMatch(key)) {
      throw const FaucetException('A durable claim key is required.');
    }
    if (request.walletAddress.toLowerCase() != review.address.toLowerCase() ||
        request.tokenId !=
            (review.selection == legacyNativeClaimSelection
                ? null
                : review.token.id) ||
        (request.campaignId ?? '').trim() != review.campaignId) {
      throw const FaucetException(
        'Claim request differs from reviewed intent.',
      );
    }
    final identity = jsonEncode([
      baseUrl,
      review.chainId,
      review.address.toLowerCase(),
      review.selection,
      review.token.id,
      review.token.type.toLowerCase(),
      review.token.address?.toLowerCase(),
      review.token.amountWei,
      review.token.decimals,
      review.token.symbol,
      review.campaignId,
      request.admissionMode,
      request.invitationCode?.trim(),
      request.fingerprint?.trim(),
    ]);
    return FaucetClaimIntent(key, bytesToHex(keccakUtf8(identity)));
  }

  bool matches(FaucetClaimIntent other) =>
      key == other.key && digest == other.digest;
  Map<String, String> toJson() => {'key': key, 'digest': digest};
  factory FaucetClaimIntent.fromJson(Object? raw) {
    if (raw is! Map ||
        raw['key'] is! String ||
        raw['digest'] is! String ||
        !RegExp(
          r'^wallet-claim-[a-f0-9]{32}$',
        ).hasMatch(raw['key'] as String) ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(raw['digest'] as String)) {
      throw const FormatException('Invalid pending claim journal');
    }
    return FaucetClaimIntent(raw['key'] as String, raw['digest'] as String);
  }
}

/// Single conservative pending slot for this Wallet, independent of funding
/// journals. Never clear a previous uncertainty on a subsequent rejection.
class FaucetClaimJournal {
  static const storageKey = 'faucet_claim_intent_v1';
  final SecureStorageService storage;
  FaucetClaimJournal(this.storage);
  static Future<void>? _tail;

  Future<T> _serial<T>(Future<T> Function() task) {
    final result = (_tail ?? Future<void>.value()).then((_) => task());
    late final Future<void> tail;
    void release() {
      if (identical(_tail, tail)) _tail = null;
    }

    tail = result.then<void>(
      (_) => release(),
      onError: (Object _, StackTrace _) => release(),
    );
    _tail = tail;
    return result;
  }

  Future<FaucetClaimIntent?> _read() async {
    final raw = await storage.read(storageKey);
    if (raw == null) return null;
    final data = jsonDecode(raw);
    if (data is! Map || data['version'] != 1 || !data.containsKey('pending')) {
      throw const FormatException('Unsupported claim journal');
    }
    return data['pending'] == null
        ? null
        : FaucetClaimIntent.fromJson(data['pending']);
  }

  Future<FaucetClaimIntent?> pending() => _serial(_read);

  Future<void> _save(
    FaucetClaimIntent? intent, {
    Map<String, dynamic>? acknowledgement,
  }) async {
    final raw = await storage.read(storageKey);
    final old = raw == null ? null : jsonDecode(raw) as Map;
    final encoded = jsonEncode({
      'version': 1,
      'pending': intent?.toJson(),
      'last_acknowledged': acknowledgement ?? old?['last_acknowledged'],
    });
    await storage.writeAndVerify(storageKey, encoded);
    if (await storage.read(storageKey) != encoded) {
      throw const FaucetException('Claim journal write not verified.');
    }
  }

  /// Returns true if this was a recovery of an existing pending intention.
  Future<bool> reserve(
    FaucetClaimIntent intent, {
    required bool recover,
  }) => _serial(() async {
    final old = await _read();
    if (old != null) {
      if (!recover || !old.matches(intent)) {
        throw const FaucetException(
          'Unresolved claim: only the original reviewed intent and key may be recovered.',
        );
      }
      return true;
    }
    if (recover) {
      throw const FaucetException(
        'Original pending claim changed. Review again.',
      );
    }
    await _save(intent);
    return false;
  });

  Future<void> resolve(
    FaucetClaimIntent intent, {
    FaucetClaimResponse? response,
  }) => _serial(() async {
    final old = await _read();
    if (old == null || !old.matches(intent)) {
      throw const FaucetException('Claim journal changed. Reconcile manually.');
    }
    await _save(
      null,
      acknowledgement:
          response == null
              ? null
              : {
                'key': intent.key,
                'digest': intent.digest,
                'claim_id': response.claimId,
                'address': response.walletAddress,
                'status': response.status,
                'token_id': response.tokenId,
                'campaign_id': response.campaignId,
                'amount_wei': response.amountWei,
                'tx_hash': response.txHash,
                'http_status': response.httpStatus,
                'request_id': response.requestId,
                'observed_at_utc': response.observedAtUtc?.toIso8601String(),
              },
    );
  });
}
