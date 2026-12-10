import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/providers/service_providers.dart';
import 'package:scavium_wallet/core/services/secure_storage_service.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_recovery.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_transfer.dart';

final faucetFundingTransferJournalProvider =
    Provider<FaucetFundingTransferJournal>(
      (ref) => FaucetFundingTransferJournal(ref.read(secureStorageProvider)),
    );

/// Local persistent hash journal. Serialized within this process. No raw
/// signed transaction, private key or challenge proof is persisted here.
class FaucetFundingTransferJournal {
  static const storageKey = 'faucet_funding_transfer_v1';
  final SecureStorageService storage;
  FaucetFundingTransferJournal(this.storage);

  // Across instances using the same storage in this process.
  static Future<void>? _tail;

  Future<T> _serial<T>(Future<T> Function() task) {
    // Retain only an active queue, not a completed Future from an old zone.
    // Pending calls remain globally serialized across journal instances.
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

  Future<List<FaucetFundingTransferRecord>> _all() async {
    final raw = await storage.read(storageKey);
    if (raw == null) return [];
    final json = jsonDecode(raw);
    if (json is! Map || json['version'] != 1 || json['items'] is! List) {
      throw const FormatException('Unsupported funding transfer journal');
    }
    final rows = <FaucetFundingTransferRecord>[];
    final hashes = <String>{};
    for (final value in json['items'] as List) {
      if (value is! Map) {
        throw const FormatException('Invalid funding transfer item');
      }
      final row = FaucetFundingTransferRecord.fromJson(
        Map<String, dynamic>.from(value),
      );
      if (!hashes.add(row.txHash.toLowerCase())) {
        throw const FormatException('Duplicate funding transfer hash');
      }
      rows.add(row);
    }
    return rows;
  }

  Future<void> _save(List<FaucetFundingTransferRecord> rows) async {
    final encoded = jsonEncode({
      'version': 1,
      'items': rows.map((row) => row.toJson()).toList(),
    });
    await storage.writeAndVerify(storageKey, encoded);
    if (await storage.read(storageKey) != encoded) {
      throw StateError('Signed transfer journal write not verified');
    }
  }

  Future<List<FaucetFundingTransferRecord>> listFor(int chain, String owner) =>
      _serial(
        () async =>
            (await _all())
                .where((row) => row.sameAccount(chain, owner))
                .toList()
                .reversed
                .toList(),
      );

  Future<void> assertNoUnresolved(int chain, String owner) => _serial(() async {
    if ((await _all()).any(
      (row) => row.sameAccount(chain, owner) && row.unresolved,
    )) {
      throw StateError(
        'Unresolved funding transfer: reconcile its original hash first',
      );
    }
  });

  Future<void> recordSigned(FaucetFundingTransferRecord row) =>
      _serial(() async {
        // Decode/validate the exact bytes intended for storage before writing.
        FaucetFundingTransferRecord.fromJson(row.toJson());
        final rows = await _all();
        if (row.state != FaucetFundingTransferState.signedUncertain ||
            rows.any(
              (r) =>
                  r.txHash.toLowerCase() == row.txHash.toLowerCase() ||
                  (r.sameAccount(row.chainId, row.owner) && r.unresolved),
            )) {
          throw StateError('Duplicate or unresolved funding transfer');
        }
        rows.add(row);
        await _save(rows);
      });

  Future<void> markSubmitted(FaucetFundingTransferRecord row) =>
      _serial(() async {
        final rows = await _all();
        final index = rows.indexWhere((r) => r.txHash == row.txHash);
        if (index < 0 ||
            jsonEncode(rows[index].toJson()) != jsonEncode(row.toJson()) ||
            row.state != FaucetFundingTransferState.signedUncertain) {
          throw StateError('Missing or changed signed funding transfer');
        }
        rows[index] = row.withState(FaucetFundingTransferState.submitted);
        await _save(rows);
      });

  Future<void> requireRequest(
    FaucetFundingDepositRequest request,
    int chain,
    String token,
  ) => _serial(() async {
    request.validate();
    final rows = await _all();
    for (final row in rows) {
      if (row.txHash.toLowerCase() == request.txHash.toLowerCase() &&
          (!row.matchesRequest(request, chain, token) ||
              row.state == FaucetFundingTransferState.credited)) {
        throw StateError(
          'Hash is bound to another transfer or already credited',
        );
      }
    }
  });

  /// Both an observed receipt and any later 201 acknowledgement must refer to
  /// the original immutable transfer, not just a matching transaction hash.
  Future<void> recordObservation(
    FaucetFundingObservation observation,
  ) => _serial(() async {
    observation.validate();
    final rows = await _all();
    final index = rows.indexWhere(
      (r) => r.txHash.toLowerCase() == observation.request.txHash.toLowerCase(),
    );
    if (index < 0) return; // Existing externally sent deposit flow.
    final row = rows[index];
    if (!row.matchesRequest(
          observation.request,
          observation.chainId,
          observation.tokenId,
        ) ||
        row.contractAddress.toLowerCase() !=
            observation.contractAddress.toLowerCase() ||
        row.state == FaucetFundingTransferState.credited ||
        (observation.confirmed && !row.matchesObservation(observation))) {
      throw StateError(
        'Observed transaction differs from signed funding intent',
      );
    }
    if (!observation.readyForRegistration ||
        row.state == FaucetFundingTransferState.confirmed) {
      return;
    }
    rows[index] = row.withState(FaucetFundingTransferState.confirmed);
    await _save(rows);
  });

  /// Only a durable acknowledged 201 or an authenticated exact-scope 200
  /// reconciliation for this transfer resolves it. The recovery journal must
  /// have committed the matching credit first. A global 409 alone is not proof.
  Future<void> reconcileAcknowledgement(
    FaucetFundingRecoveryRecord evidence,
  ) => _serial(() async {
    if (evidence.state != FaucetFundingRecoveryState.credited &&
        evidence.state != FaucetFundingRecoveryState.creditedSnapshotPending) {
      return;
    }
    final rows = await _all();
    final index = rows.indexWhere(
      (r) => r.txHash.toLowerCase() == evidence.request.txHash.toLowerCase(),
    );
    if (index < 0) return;
    final row = rows[index];
    if (!row.matchesRequest(
          evidence.request,
          evidence.chainId,
          evidence.tokenId,
        ) ||
        row.contractAddress.toLowerCase() !=
            evidence.contractAddress.toLowerCase() ||
        row.amountWei.toString() != evidence.amountWei ||
        row.recipient.toLowerCase() !=
            evidence.observedRecipient?.toLowerCase() ||
        evidence.confirmations <= 0) {
      throw StateError('Credit acknowledgement differs from funding intent');
    }
    if (row.state == FaucetFundingTransferState.credited) return;
    if (row.state != FaucetFundingTransferState.confirmed) {
      throw StateError(
        'Transfer was not verified before credit acknowledgement',
      );
    }
    rows[index] = row.withState(FaucetFundingTransferState.credited);
    await _save(rows);
  });
}
