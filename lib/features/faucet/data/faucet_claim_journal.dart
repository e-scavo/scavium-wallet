import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/providers/service_providers.dart';
import 'package:scavium_wallet/core/services/secure_storage_service.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_claim_review.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_claim_recovery.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:web3dart/crypto.dart';

final faucetClaimJournalProvider = Provider<FaucetClaimJournal>(
  (ref) => FaucetClaimJournal(ref.read(secureStorageProvider)),
);
final faucetPendingClaimProvider = FutureProvider<FaucetClaimIntent?>(
  (ref) => ref.read(faucetClaimJournalProvider).pending(),
);

final faucetLastAcknowledgedClaimProvider =
    FutureProvider<Map<String, dynamic>?>(
      (ref) => ref.read(faucetClaimJournalProvider).lastAcknowledged(),
    );

/// The digest binds exact reviewed identity, amount and optional metadata.
/// Version 2 preserves the recovery scope in secure storage, never proof or CAPTCHA.
class FaucetClaimIntent {
  final String key;
  final String digest;
  final FaucetClaimRecoveryScope? scope;
  final String? claimId;
  final String? txHash;
  final String? status;
  final List<String> requestIds;
  final bool _digestVerified;
  const FaucetClaimIntent._(
    this.key,
    this.digest, {
    this.scope,
    this.claimId,
    this.txHash,
    this.status,
    this.requestIds = const [],
    bool digestVerified = false,
  }) : _digestVerified = digestVerified;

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
    final invitation = request.invitationCode?.trim();
    final scope = FaucetClaimRecoveryScope(
      baseUrl: baseUrl,
      chainId: review.chainId,
      address: review.address,
      selection: review.selection,
      admissionMode: request.admissionMode,
      tokenId: review.token.id,
      tokenType: review.token.type.toLowerCase(),
      contract: review.token.address,
      amountWei: review.token.amountWei,
      decimals: review.token.decimals,
      symbol: review.token.symbol,
      campaignId: review.campaignId,
      invitation: invitation == null || invitation.isEmpty ? null : invitation,
    );
    scope.validate();
    return FaucetClaimIntent._(
      key,
      bytesToHex(keccakUtf8(identity)),
      scope: scope,
      digestVerified: true,
    );
  }

  void requireRequest(FaucetClaimRequest request) {
    final original = scope;
    if (!_digestVerified ||
        original == null ||
        request.idempotencyKey != key ||
        request.walletAddress.toLowerCase() != original.address.toLowerCase() ||
        request.tokenId !=
            (original.selection.isEmpty ? null : original.tokenId) ||
        (request.campaignId ?? '').trim() != original.campaignId ||
        bytesToHex(
              keccakUtf8(
                jsonEncode([
                  original.baseUrl,
                  original.chainId,
                  original.address.toLowerCase(),
                  original.selection,
                  original.tokenId,
                  original.tokenType,
                  original.contract?.toLowerCase(),
                  original.amountWei,
                  original.decimals,
                  original.symbol,
                  original.campaignId,
                  request.admissionMode,
                  request.invitationCode?.trim(),
                  request.fingerprint?.trim(),
                ]),
              ),
            ) !=
            digest) {
      throw const FaucetException(
        'Claim request differs from the original reviewed intent.',
      );
    }
  }

  bool matches(FaucetClaimIntent other) =>
      key == other.key && digest == other.digest;
  // Scope is checksummed together with the original v1 digest and key.
  String get _scopeDigest =>
      bytesToHex(keccakUtf8(jsonEncode([key, digest, scope?.toJson()])));

  FaucetClaimIntent withScope(FaucetClaimIntent reconstructed) {
    if (!matches(reconstructed) ||
        reconstructed.scope == null ||
        !reconstructed._digestVerified) {
      throw const FaucetException(
        'Original claim context does not match the saved digest.',
      );
    }
    return FaucetClaimIntent._(
      key,
      digest,
      scope: scope ?? reconstructed.scope,
      claimId: claimId,
      txHash: txHash,
      status: status,
      requestIds: requestIds,
      digestVerified: true,
    );
  }

  FaucetClaimIntent observed({
    String? id,
    String? hash,
    String? state,
    String? requestId,
  }) {
    if ((id != null &&
            (!validRecoveryClaimId(id) ||
                (claimId != null && id != claimId))) ||
        (hash != null &&
            (!validRecoveryHash(hash) ||
                (txHash != null &&
                    hash.toLowerCase() != txHash!.toLowerCase()))) ||
        (state != null &&
            !recoveryClaimStatuses.contains(state) &&
            state != 'claim_committed')) {
      throw const FaucetInvalidResponseError('Claim identifiers changed.');
    }
    final safeId = safeClaimRequestId(requestId);
    return FaucetClaimIntent._(
      key,
      digest,
      scope: scope,
      claimId: id ?? claimId,
      txHash: hash ?? txHash,
      status: state ?? status,
      digestVerified: _digestVerified,
      requestIds: List.unmodifiable({
        ...requestIds,
        if (safeId != null) safeId,
      }),
    );
  }

  Map<String, dynamic> toJson() => {
    'key': key,
    'digest': digest,
    if (scope != null) 'scope': scope!.toJson(),
    if (scope != null) 'scope_digest': _scopeDigest,
    if (claimId != null) 'claim_id': claimId,
    if (txHash != null) 'tx_hash': txHash,
    if (status != null) 'status': status,
    'request_ids': requestIds,
  };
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
    final ids = raw['request_ids'];
    if (ids != null &&
        (ids is! List || ids.any((x) => safeClaimRequestId(x) == null))) {
      throw const FormatException('Invalid claim correlation journal');
    }
    final intent = FaucetClaimIntent._(
      raw['key'] as String,
      raw['digest'] as String,
      scope:
          raw['scope'] == null
              ? null
              : FaucetClaimRecoveryScope.fromJson(raw['scope']),
      requestIds:
          ids == null ? const [] : List<String>.unmodifiable(ids as List),
    );
    if (intent.scope != null && raw['scope_digest'] != intent._scopeDigest) {
      throw const FormatException('Invalid claim scope digest');
    }
    return intent.observed(
      id: raw['claim_id'] as String?,
      hash: raw['tx_hash'] as String?,
      state: raw['status'] as String?,
    );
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

  Future<Map<String, dynamic>> _document() async {
    final raw = await storage.read(storageKey);
    if (raw == null) return {'version': 1, 'pending': null};
    final data = jsonDecode(raw);
    if (data is! Map<String, dynamic> ||
        !const {1, 2}.contains(data['version']) ||
        !data.containsKey('pending')) {
      throw const FormatException('Unsupported claim journal');
    }
    return data;
  }

  Future<FaucetClaimIntent?> _read() async {
    final data = await _document();
    if (data['pending'] != null) {
      return FaucetClaimIntent.fromJson(data['pending']);
    }
    // impl22 cleared its pending slot even for received/sent. Recover that
    // last acknowledgement rather than silently permitting a second claim.
    final ack = data['last_acknowledged'];
    if (ack != null) {
      if (ack is! Map ||
          ack['status'] is! String ||
          !recoveryClaimStatuses.contains(ack['status'])) {
        throw const FormatException('Invalid saved claim acknowledgement');
      }
      if (!terminalRecoveryClaim(ack['status'] as String)) {
        if (data['version'] != 1) {
          throw const FormatException('Missing pending claim record');
        }
        return FaucetClaimIntent.fromJson(
          ack,
        ).observed(requestId: ack['request_id'] as String?);
      }
    }
    return null;
  }

  Future<FaucetClaimIntent?> pending() => _serial(_read);

  Future<Map<String, dynamic>?> lastAcknowledged() => _serial(() async {
    final raw = (await _document())['last_acknowledged'];
    if (raw == null) return null;
    if (raw is! Map) {
      throw const FormatException('Invalid saved claim acknowledgement');
    }
    // Expose only display fields, not the original key, digest or invitation.
    return {
      for (final key in [
        'address',
        'claim_id',
        'status',
        'tx_hash',
        'token_id',
        'amount_wei',
        'campaign_id',
        'request_id',
        'http_status',
        'observed_at_utc',
      ])
        if (raw[key] != null) key: raw[key],
    };
  });

  Future<void> _save(
    FaucetClaimIntent? intent, {
    Map<String, dynamic>? acknowledgement,
  }) async {
    final old = await _document();
    final previous = old['last_acknowledged'];
    final history = List<dynamic>.from(old['history'] as List? ?? const []);
    if (acknowledgement != null &&
        previous is Map &&
        previous['key'] != acknowledgement['key']) {
      history.add(previous);
    }
    final encoded = jsonEncode({
      ...old,
      'version': 2,
      'pending': intent?.toJson(),
      'last_acknowledged': acknowledgement ?? previous,
      'history': history,
    });
    await storage.writeAndVerify(storageKey, encoded);
    if (await storage.read(storageKey) != encoded) {
      throw const FaucetException('Claim journal write not verified.');
    }
  }

  Future<void> _requireNewIntent(FaucetClaimIntent intent) async {
    if (await _read() != null ||
        intent.scope == null ||
        !intent._digestVerified) {
      throw const FaucetException(
        'Unresolved claim: use the read-only recovery action.',
      );
    }
    final document = await _document();
    final history = document['history'] as List? ?? const [];
    final previous = document['last_acknowledged'];
    if ((previous is Map && previous['key'] == intent.key) ||
        history.any((row) => row is! Map || row['key'] == intent.key)) {
      throw const FaucetException(
        'A saved claim key cannot be submitted again.',
      );
    }
  }

  Future<void> requireNewIntent(FaucetClaimIntent intent) =>
      _serial(() => _requireNewIntent(intent));

  Future<bool> reserve(FaucetClaimIntent intent, {required bool recover}) =>
      _serial(() async {
        if (recover) throw const FaucetException('Recovery must be read-only.');
        await _requireNewIntent(intent);
        await _save(intent);
        return false;
      });

  Future<void> recordFailure(FaucetClaimIntent intent, Object error) => _serial(
    () async {
      final old = await _requirePending(intent);
      if (error is! FaucetException) return;
      final committed =
          error.statusCode == 503 &&
          error.code == 'claim_unavailable' &&
          error.httpMethod == 'POST' &&
          error.endpointPath?.endsWith('/api/v1/claim') == true &&
          error.details['outcome'] == 'claim_committed' &&
          error.details['recovery_required'] == true;
      final id = error.details['claim_id'];
      await _save(
        old.observed(
          id: committed && id is String && validRecoveryClaimId(id) ? id : null,
          state: committed ? 'claim_committed' : null,
          requestId: error.requestId,
        ),
      );
    },
  );

  Future<FaucetClaimIntent> _requirePending(FaucetClaimIntent intent) async {
    final old = await _read();
    if (old == null || !old.matches(intent)) {
      throw const FaucetException('Claim journal changed. Reconcile manually.');
    }
    return old;
  }

  Future<void> _apply(
    FaucetClaimIntent old,
    FaucetClaimResponse response, {
    required bool strict,
  }) async {
    try {
      old.scope!.requireResponse(
        response,
        knownId: old.claimId,
        knownHash: old.txHash,
        strict: strict,
      );
    } on FaucetInvalidResponseError {
      throw FaucetInvalidResponseError(
        'Claim response identity or transaction mismatch.',
        statusCode: response.httpStatus,
        requestId: response.requestId,
        httpMethod: strict ? 'GET' : 'POST',
      );
    }
    final next = old.observed(
      id: response.claimId,
      hash: response.txHash,
      state: response.status,
      requestId: response.requestId,
    );
    await _save(
      terminalRecoveryClaim(response.status) ? null : next,
      acknowledgement: {
        ...next.toJson(),
        'address': response.walletAddress,
        'token_id': response.tokenId ?? old.scope!.tokenId,
        'token_type': response.tokenType ?? old.scope!.tokenType,
        'campaign_id': response.campaignId,
        'amount_wei': response.amountWei,
        'http_status': response.httpStatus,
        'request_id': response.requestId,
        'observed_at_utc': response.observedAtUtc?.toIso8601String(),
        'financial_reconciliation_verified': false,
      },
    );
  }

  Future<void> resolve(
    FaucetClaimIntent intent, {
    FaucetClaimResponse? response,
  }) => _serial(() async {
    final old = await _requirePending(intent);
    if (response == null) {
      if (old.claimId != null || old.status != null) {
        throw const FaucetException('A durable claim cannot be discarded.');
      }
      await _save(null);
      return;
    }
    await _apply(old, response, strict: false);
  });

  /// Serialize lookup, migration and acknowledgement across instances. No
  /// POST, signing or replay is reachable through this path.
  Future<FaucetClaimResponse> reconcile(
    FaucetClaimIntent intent,
    Future<FaucetClaimResponse> Function(FaucetClaimIntent) lookup,
  ) => _serial(() async {
    final old = await _requirePending(intent);
    final current = old.scope == null ? old.withScope(intent) : old;
    // Preserve the migration before a read; 404 or timeout must not erase it.
    if (old.scope == null) await _save(current);
    try {
      final response = await lookup(current);
      await _apply(current, response, strict: true);
      return response;
    } on FaucetException catch (error) {
      // Do not write after a failed acknowledgement write: it may already be
      // committed. Only attach safe HTTP correlation to the same pending row.
      final stillPending = await _read();
      if (error.requestId != null &&
          stillPending != null &&
          stillPending.matches(current)) {
        await _save(stillPending.observed(requestId: error.requestId));
      }
      rethrow;
    }
  });
}
