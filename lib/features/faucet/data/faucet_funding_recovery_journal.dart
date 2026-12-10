import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/providers/service_providers.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_recovery.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_reconciliation.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';

final faucetFundingRecoveryJournalProvider =
    Provider<FaucetFundingRecoveryJournal>(
      (ref) => FaucetFundingRecoveryJournal(ref.read(localStorageProvider)),
    );

class FaucetFundingRecoveryJournal {
  static const storageKey = 'faucet_funding_recovery_v1';
  final LocalStorageService storage;
  FaucetFundingRecoveryJournal(this.storage);

  static Future<void>? _tail;
  static final Set<String> _active = <String>{};

  /// Keep manual reconciliation and registration mutually exclusive in this
  /// process, even across panels/instances. Backend uniqueness is authoritative
  /// across devices. The caller must release in finally.
  bool acquireOperation(String hash) => _active.add(hash.toLowerCase());

  void releaseOperation(String hash) => _active.remove(hash.toLowerCase());

  Future<T> _serial<T>(Future<T> Function() work) {
    // Retain only an active queue, not a completed Future from an old zone.
    // Pending calls remain globally serialized across journal instances.
    final result = (_tail ?? Future<void>.value()).then((_) => work());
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
      records[i] = record.withHistory([
        ...old.history,
        if (old.state != record.state)
          FaucetFundingRecoveryEvent(
            DateTime.now().toUtc().toIso8601String(),
            old.state,
            record.state,
            'state_transition',
          ),
      ]);
    } else {
      records.add(record);
    }
    await _save(records);
    return i >= 0 ? records[i] : record;
  });

  /// Persist uncertainty before requesting a fresh proof or POSTing.
  /// Only a new verified in-memory observation may authorize this transition.
  Future<void> beginSubmission(FaucetFundingObservation observation) =>
      _serial(() async {
        if (!observation.readyForRegistration) {
          throw StateError('Deposit destination is not verified');
        }
        final record = FaucetFundingRecoveryRecord.fromObservation(observation);
        final records = await _all();
        final i = records.indexWhere(
          (r) =>
              r.request.txHash.toLowerCase() ==
              record.request.txHash.toLowerCase(),
        );
        if (i < 0 ||
            !records[i].sameScope(record) ||
            records[i].submissionBlocked ||
            records[i].state != FaucetFundingRecoveryState.verified ||
            records[i].amountWei != record.amountWei ||
            records[i].observedRecipient != record.observedRecipient) {
          throw StateError('Funding evidence not current or already submitted');
        }
        records[i] = record
            .withHistory(records[i].history)
            .withState(
              FaucetFundingRecoveryState.submittedUnknown,
              reason: 'submission_started',
            );
        await _save(records);
      });

  /// Exact compare-and-set: no stale lookup can change a different record.
  int _reconciliationIndex(
    List<FaucetFundingRecoveryRecord> records,
    FaucetFundingRecoveryRecord expected,
    FaucetFundingReconciliation status,
  ) {
    final i = records.indexWhere(
      (r) =>
          r.request.txHash.toLowerCase() ==
          expected.request.txHash.toLowerCase(),
    );
    if (i < 0 ||
        jsonEncode(records[i].toJson()) != jsonEncode(expected.toJson()) ||
        !status.matches(expected) ||
        !status.freshAt(DateTime.now().toUtc()) ||
        !_active.contains(expected.request.txHash.toLowerCase())) {
      throw StateError('Funding reconciliation changed or expired');
    }
    return i;
  }

  /// Record a successful authoritative absence lookup WITHOUT unlocking the
  /// durable record. A crash or restart cannot turn the lookup into consent.
  Future<FaucetFundingRecoveryRecord> recordNotCredited(
    FaucetFundingRecoveryRecord expected,
    FaucetFundingReconciliation status,
  ) => _serial(() async {
    final records = await _all();
    final i = _reconciliationIndex(records, expected, status);
    if (status.credited ||
        expected.state != FaucetFundingRecoveryState.submittedUnknown) {
      throw StateError('Cannot reconcile a known credit as absent');
    }
    final row = expected.withState(
      expected.state,
      reason: 'server_not_credited',
    );
    records[i] = row;
    await _save(records);
    return row;
  });

  /// Called only after fresh chain/policy inspection, explicit consent and a
  /// SECOND authoritative absence lookup. Preserve the uncertainty barrier
  /// and history before the single new POST.
  Future<void> beginReconciledSubmission(
    FaucetFundingObservation observation,
    FaucetFundingRecoveryRecord expected,
    FaucetFundingReconciliation status,
  ) => _serial(() async {
    final records = await _all();
    final i = _reconciliationIndex(records, expected, status);
    if (status.credited ||
        expected.state != FaucetFundingRecoveryState.submittedUnknown ||
        expected.history.isEmpty ||
        expected.history.last.reason != 'server_not_credited' ||
        !expected.matchesObservation(observation) ||
        observation.request.policy?.freshAt(DateTime.now().toUtc()) != true) {
      throw StateError('Reconciled funding evidence is not current');
    }
    records[i] = expected.withState(
      FaucetFundingRecoveryState.submittedUnknown,
      reason: 'reconciled_submission_started',
    );
    await _save(records);
  });

  /// A positive matching 200 lookup proves attribution, including after a
  /// lost 201 or an interrupted local journal update. Never POST here.
  Future<FaucetFundingRecoveryRecord> reconcileCredited(
    FaucetFundingRecoveryRecord expected,
    FaucetFundingReconciliation status,
  ) => _serial(() async {
    final records = await _all();
    final i = _reconciliationIndex(records, expected, status);
    if (!expected.submissionBlocked ||
        !status.credited ||
        status.amountWei.toString() != expected.amountWei) {
      throw StateError('Funding credit attribution not verified');
    }
    final row = expected.withState(
      FaucetFundingRecoveryState.credited,
      reason: 'server_credited',
    );
    records[i] = row;
    await _save(records);
    return row;
  });

  /// 422 is a documented rejection but does not itself authorize replay.
  /// Preserve the blocked state; the exact-hash GET is still mandatory.
  Future<void> recordInvalidRejection(FaucetFundingObservation observation) =>
      _serial(() async {
        final records = await _all();
        final i = records.indexWhere(
          (r) =>
              r.request.txHash.toLowerCase() ==
              observation.request.txHash.toLowerCase(),
        );
        if (i < 0 ||
            records[i].state != FaucetFundingRecoveryState.submittedUnknown ||
            !records[i].matchesObservation(observation)) {
          throw StateError('Missing uncertain funding submission');
        }
        records[i] = records[i].withState(
          records[i].state,
          reason: 'post_422_invalid',
        );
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
