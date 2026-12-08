import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/core/constants/storage_keys.dart';
import 'package:scavium_wallet/core/providers/service_providers.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/features/assets/domain/token_info.dart';
import 'package:scavium_wallet/features/contracts/domain/contract_deployment_record.dart';

final contractDeploymentRepositoryProvider =
    Provider<ContractDeploymentRepository>(
      (ref) => ContractDeploymentRepository(ref.read(localStorageProvider)),
    );

/// Serialized, fail-closed local journal. A corrupt/unknown version NEVER
/// means "no deployments" and is never silently overwritten.
class ContractDeploymentRepository {
  final LocalStorageService storage;
  ContractDeploymentRepository(this.storage);

  Future<void> _tail = Future<void>.value();
  Future<T> _serial<T>(Future<T> Function() task) {
    final running = _tail.then((_) => task());
    _tail = running.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return running;
  }

  Future<List<ContractDeploymentRecord>> _all() async {
    final raw = await storage.getString(
      StorageKeys.contractDeploymentJournalJson,
    );
    if (raw == null) return [];
    final json = jsonDecode(raw);
    if (json is! Map ||
        (json['version'] != 1 && json['version'] != 2) ||
        json['items'] is! List) {
      throw const FormatException('Unsupported contract deployment journal');
    }
    return (json['items'] as List).map((value) {
      if (value is! Map) throw const FormatException('Invalid journal item');
      return ContractDeploymentRecord.fromJson(
        Map<String, dynamic>.from(value),
      );
    }).toList();
  }

  Future<void> _save(List<ContractDeploymentRecord> items) async {
    final encoded = jsonEncode({
      'version': 2,
      'items': items.map((e) => e.toJson()).toList(),
    });
    await storage.setString(StorageKeys.contractDeploymentJournalJson, encoded);
    // SharedPreferences adapters may return without raising a persistence
    // exception. Read back before ever authorizing a broadcast; still not a
    // filesystem fsync guarantee and never a substitute for saving the hash.
    if (await storage.getString(StorageKeys.contractDeploymentJournalJson) !=
        encoded) {
      throw StateError('Deployment journal write not verified');
    }
  }

  Future<List<ContractDeploymentRecord>> listFor(String account) async {
    await _tail;
    final normalized = TokenInfo.normalizeContractAddress(account);
    final items = await _all();
    return items
        .where(
          (r) =>
              r.chainId == AppConfig.current.chainId && r.account == normalized,
        )
        .toList()
      ..sort((a, b) => b.createdAtUtc.compareTo(a.createdAtUtc));
  }

  Future<void> prepare(ContractDeploymentRecord record) => _serial(() async {
    if (record.state != 'prepared' || !record.isForAccount(record.account)) {
      throw StateError('Expected prepared deployment on configured chain');
    }
    final items = await _all();
    if (items.any((entry) => entry.id == record.id)) {
      throw StateError('Deployment journal ID already exists');
    }
    if (items.any(
      (entry) =>
          entry.chainId == record.chainId &&
          entry.account == record.account &&
          entry.unresolved,
    )) {
      throw StateError(
        'Unresolved deployment exists: review it before creating another',
      );
    }
    items.add(record);
    await _save(items);
  });

  Future<void> transition({
    required String id,
    required String state,
    String? txHash,
    String? contractAddress,
  }) => _serial(() async {
    final items = await _all();
    final index = items.indexWhere((item) => item.id == id);
    if (index < 0) throw StateError('Deployment journal entry not found');
    final previous = items[index];
    final allowed = <String, Set<String>>{
      // Historical prepared/unknown records without hashes remain readable.
      // New transactions MUST record their signed hash before the send.
      'prepared': {'not_sent', 'signed', 'unknown', 'submitted'},
      'signed': {'not_sent', 'unknown', 'submitted', 'review'},
      'unknown': {'submitted', 'review'},
      'submitted': {'submitted', 'confirmed', 'reverted', 'review'},
      'review': {'review', 'confirmed', 'reverted'},
      'not_sent': {'not_sent'},
      'confirmed': {'confirmed'},
      'reverted': {'reverted'},
    };
    if (!(allowed[previous.state]?.contains(state) ?? false)) {
      throw StateError('Invalid deployment journal state transition');
    }
    // A recorded hash cannot be silently replaced by a different hash.
    if (previous.txHash != null &&
        txHash != null &&
        previous.txHash!.toLowerCase() != txHash.toLowerCase()) {
      throw StateError('Cannot replace the signed transaction hash');
    }
    if (state == 'signed' && txHash == null) {
      throw StateError('Signed transaction requires pre-broadcast hash');
    }
    final updated = previous.copyWith(
      state: state,
      txHash: txHash,
      contractAddress: contractAddress,
    );
    // Validate the new state before persisting.
    ContractDeploymentRecord.fromJson(updated.toJson());
    items[index] = updated;
    await _save(items);
  });
}
