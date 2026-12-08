import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/core/constants/storage_keys.dart';
import 'package:scavium_wallet/core/providers/service_providers.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/features/blockchain/domain/erc20_contract_inspection.dart';
import 'package:scavium_wallet/features/faucet/domain/tracked_erc20_contract.dart';

final trackedContractRepositoryProvider = Provider<TrackedContractRepository>(
  (ref) => TrackedContractRepository(ref.read(localStorageProvider)),
);

/// A watchlist, never an authoritative ownership registry. No wallet secrets,
/// signatures or challenges are stored; records remain scoped by chain/account.
class TrackedContractRepository {
  final LocalStorageService storage;

  TrackedContractRepository(this.storage);

  // Serialize writes from different tabs/widgets to avoid lost updates when
  // two read-modify-write operations overlap in SharedPreferences.
  Future<void> _writeTail = Future<void>.value();

  Future<T> _serialized<T>(Future<T> Function() operation) {
    final task = _writeTail.then((_) => operation());
    _writeTail = task.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return task;
  }

  Future<List<TrackedErc20Contract>> _loadAll() async {
    final raw = await storage.getString(StorageKeys.trackedErc20ContractsJson);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! Map ||
        decoded['version'] != 1 ||
        decoded['items'] is! List) {
      throw const FormatException(
        'Unsupported tracked-contract storage version',
      );
    }
    return (decoded['items'] as List).map((item) {
      if (item is! Map) {
        throw const FormatException('Invalid tracked-contract record');
      }
      return TrackedErc20Contract.fromJson(Map<String, dynamic>.from(item));
    }).toList();
  }

  Future<void> _saveAll(List<TrackedErc20Contract> records) async {
    await storage.setString(
      StorageKeys.trackedErc20ContractsJson,
      jsonEncode({
        'version': 1,
        'items': records.map((entry) => entry.toJson()).toList(),
      }),
    );
  }

  Future<List<TrackedErc20Contract>> listFor({
    required String account,
    int? chainId,
  }) async {
    // Optional parameter defaults must be compile-time constants in Dart.
    // Resolve the configured network when the operation is executed instead.
    final effectiveChainId = chainId ?? AppConfig.current.chainId;
    final normalized = TrackedErc20Contract.normalizeAddress(account);
    await _writeTail;
    final records = await _loadAll();
    return records
        .where(
          (entry) =>
              entry.trackedBy == normalized &&
              entry.chainId == effectiveChainId,
        )
        .toList()
      ..sort((a, b) => b.savedAtUtc.compareTo(a.savedAtUtc));
  }

  Future<TrackedErc20Contract> saveInspection({
    required Erc20ContractInspection inspection,
    required String account,
    int? chainId,
    DateTime? nowUtc,
  }) async {
    final effectiveChainId = chainId ?? AppConfig.current.chainId;
    final record = TrackedErc20Contract.fromInspection(
      inspection: inspection,
      account: account,
      expectedChainId: effectiveChainId,
      nowUtc: nowUtc ?? DateTime.now().toUtc(),
    );
    return _serialized(() async {
      final records = await _loadAll();
      records.removeWhere(
        (other) =>
            other.chainId == record.chainId &&
            other.trackedBy == record.trackedBy &&
            other.contractAddress == record.contractAddress,
      );
      records.add(record);
      await _saveAll(records);
      return record;
    });
  }

  /// Non-destructive registration for an independently rechecked deployment.
  /// A racing/manual entry is never replaced, even if its metadata differs.
  /// Corrupt storage continues to fail closed without rewriting anything.
  Future<bool> saveIfAbsent({
    required Erc20ContractInspection inspection,
    required String account,
    int? chainId,
  }) async {
    final effectiveChainId = chainId ?? AppConfig.current.chainId;
    final record = TrackedErc20Contract.fromInspection(
      inspection: inspection,
      account: account,
      expectedChainId: effectiveChainId,
      nowUtc: DateTime.now().toUtc(),
    );
    return _serialized(() async {
      final records = await _loadAll();
      if (records.any(
        (existing) =>
            existing.chainId == record.chainId &&
            existing.trackedBy == record.trackedBy &&
            existing.contractAddress == record.contractAddress,
      )) {
        return false;
      }
      records.add(record);
      await _saveAll(records);
      return true;
    });
  }

  Future<void> remove({
    required String account,
    required String contractAddress,
    int? chainId,
  }) async {
    final effectiveChainId = chainId ?? AppConfig.current.chainId;
    final normalizedAccount = TrackedErc20Contract.normalizeAddress(account);
    final normalizedContract = TrackedErc20Contract.normalizeAddress(
      contractAddress,
    );
    await _serialized(() async {
      final records = await _loadAll();
      records.removeWhere(
        (record) =>
            record.trackedBy == normalizedAccount &&
            record.contractAddress == normalizedContract &&
            record.chainId == effectiveChainId,
      );
      await _saveAll(records);
    });
  }
}
