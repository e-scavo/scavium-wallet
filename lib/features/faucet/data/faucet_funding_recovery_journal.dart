import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/providers/service_providers.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_recovery.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';

final faucetFundingRecoveryJournalProvider =
    Provider<FaucetFundingRecoveryJournal>(
      (ref) => FaucetFundingRecoveryJournal(ref.read(localStorageProvider)),
    );

class FaucetFundingRecoveryJournal {
  static const storageKey = 'faucet_funding_recovery_v1';
  final LocalStorageService storage;
  FaucetFundingRecoveryJournal(this.storage);

  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() work) {
    final result = _tail.then((_) => work());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<List<FaucetFundingRecoveryRecord>> _all() async {
    final raw = await storage.getString(storageKey);
    if (raw == null) return [];
    final json = jsonDecode(raw);
    if (json is! Map || json['version'] != 1 || json['items'] is! List) {
      throw const FormatException('Invalid funding recovery journal');
    }
    final records = <FaucetFundingRecoveryRecord>[];
    final hashes = <String>{};
    for (final item in json['items'] as List) {
      if (item is! Map) {
        throw const FormatException('Invalid funding recovery item');
      }
      final record = FaucetFundingRecoveryRecord.fromJson(
        Map<String, dynamic>.from(item),
      );
      if (!hashes.add(record.request.txHash.toLowerCase())) {
        throw const FormatException('Duplicate funding recovery hash');
      }
      records.add(record);
    }
    return records;
  }

  Future<void> _save(List<FaucetFundingRecoveryRecord> items) async {
    final encoded = jsonEncode({
      'version': 1,
      'items': items.map((r) => r.toJson()).toList(),
    });
    await storage.setString(storageKey, encoded);
    if (await storage.getString(storageKey) != encoded) {
      throw StateError('Funding recovery journal write not verified');
    }
  }

  Future<List<FaucetFundingRecoveryRecord>> listFor({
    required String owner,
    required int chainId,
    required String campaignId,
    required String tokenId,
  }) => _serial(() async {
    if (!validOwnerAddress(owner) ||
        chainId <= 0 ||
        !validOwnerResourceId(campaignId) ||
        !validOwnerResourceId(tokenId)) {
      throw ArgumentError('Invalid funding recovery scope');
    }
    final records = await _all();
    return records
        .where(
          (r) =>
              r.chainId == chainId &&
              r.request.ownerAddress.toLowerCase() == owner.toLowerCase() &&
              r.request.campaignId == campaignId &&
              r.tokenId == tokenId,
        )
        .toList()
        .reversed
        .toList();
  });

  /// A confirmed or pending observation is never a Faucet credit.
  /// Never replace an already submitted hash, including after app restart.
  Future<FaucetFundingRecoveryRecord> recordInspection(
    FaucetFundingObservation observation,
  ) => _serial(() async {
    final record = FaucetFundingRecoveryRecord.fromObservation(observation);
    final records = await _all();
    final i = records.indexWhere(
      (r) =>
          r.request.txHash.toLowerCase() == record.request.txHash.toLowerCase(),
    );
    if (i >= 0) {
      final old = records[i];
      if (!old.sameScope(record)) {
        throw StateError('Hash already linked to a different funding scope');
      }
      if (old.submissionBlocked) return old;
      records[i] = record;
    } else {
      records.add(record);
    }
    await _save(records);
    return record;
  });

  /// Persist uncertainty before requesting a fresh proof or POSTing.
  /// Only a new verified in-memory observation may authorize this transition.
  Future<void> beginSubmission(
    FaucetFundingObservation observation,
  ) => _serial(() async {
    if (!observation.readyForRegistration) {
      throw StateError('Deposit destination is not verified');
    }
    final record = FaucetFundingRecoveryRecord.fromObservation(observation);
    final records = await _all();
    final i = records.indexWhere(
      (r) =>
          r.request.txHash.toLowerCase() == record.request.txHash.toLowerCase(),
    );
    if (i < 0 ||
        !records[i].sameScope(record) ||
        records[i].submissionBlocked ||
        records[i].state != FaucetFundingRecoveryState.verified ||
        records[i].amountWei != record.amountWei ||
        records[i].observedRecipient != record.observedRecipient) {
      throw StateError('Funding evidence not current or already submitted');
    }
    records[i] = record.withState(FaucetFundingRecoveryState.submittedUnknown);
    await _save(records);
  });

  /// Only use on explicit backend 409 that contract 6564 defines as no credit.
  /// A fresh inspection and new human consent remain required; never auto-replay.
  Future<void> rejectWithoutCredit(FaucetFundingObservation observation) =>
      _serial(() async {
        final record = FaucetFundingRecoveryRecord.fromObservation(observation);
        final records = await _all();
        final i = records.indexWhere(
          (r) =>
              r.request.txHash.toLowerCase() ==
              record.request.txHash.toLowerCase(),
        );
        if (i < 0 ||
            !records[i].sameScope(record) ||
            records[i].state != FaucetFundingRecoveryState.submittedUnknown) {
          throw StateError('Missing uncertain funding submission');
        }
        records[i] = records[i].withState(
          FaucetFundingRecoveryState.rejectedNoCredit,
        );
        await _save(records);
      });

  Future<void> acknowledge(
    FaucetFundingObservation observation,
    FaucetFundingRecoveryState state,
  ) => _serial(() async {
    if (state != FaucetFundingRecoveryState.credited &&
        state != FaucetFundingRecoveryState.creditedSnapshotPending &&
        state != FaucetFundingRecoveryState.alreadyCredited) {
      throw ArgumentError('Invalid funding acknowledgement');
    }
    final record = FaucetFundingRecoveryRecord.fromObservation(observation);
    final records = await _all();
    final i = records.indexWhere(
      (r) =>
          r.request.txHash.toLowerCase() == record.request.txHash.toLowerCase(),
    );
    if (i < 0 ||
        !records[i].sameScope(record) ||
        records[i].state != FaucetFundingRecoveryState.submittedUnknown) {
      throw StateError('Missing uncertain funding submission');
    }
    records[i] = records[i].withState(state);
    await _save(records);
  });
}
