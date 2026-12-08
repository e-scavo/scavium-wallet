import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/core/constants/storage_keys.dart';
import 'package:scavium_wallet/core/providers/service_providers.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:scavium_wallet/features/faucet/domain/owner_registration_record.dart';

final ownerRegistrationJournalProvider = Provider<OwnerRegistrationJournal>(
  (ref) => OwnerRegistrationJournal(ref.read(localStorageProvider)),
);

/// A durable local journal of owner registration attempts. Backend status is
/// NOT polled or inferred from this file. Corrupt records cannot be replaced.
class OwnerRegistrationJournal {
  final LocalStorageService storage;
  OwnerRegistrationJournal(this.storage);

  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() work) {
    final result = _tail.then((_) => work());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<List<OwnerRegistrationRecord>> _all() async {
    final raw = await storage.getString(
      StorageKeys.ownerRegistrationJournalJson,
    );
    if (raw == null) return [];
    final json = jsonDecode(raw);
    if (json is! Map || json['version'] != 1 || json['items'] is! List) {
      throw const FormatException('Unsupported owner registration journal');
    }
    final records = <OwnerRegistrationRecord>[];
    final ids = <String>{};
    for (final item in json['items'] as List) {
      if (item is! Map) {
        throw const FormatException('Invalid registration item');
      }
      final record = OwnerRegistrationRecord.fromJson(
        Map<String, dynamic>.from(item),
      );
      if (!ids.add(record.attemptId)) {
        throw const FormatException('Duplicate owner registration attempt');
      }
      records.add(record);
    }
    return records;
  }

  Future<void> _save(List<OwnerRegistrationRecord> records) async {
    final encoded = jsonEncode({
      'version': 1,
      'items': records.map((entry) => entry.toJson()).toList(),
    });
    await storage.setString(StorageKeys.ownerRegistrationJournalJson, encoded);
    if (await storage.getString(StorageKeys.ownerRegistrationJournalJson) !=
        encoded) {
      throw StateError('Owner registration journal write was not verified');
    }
  }

  Future<List<OwnerRegistrationRecord>> listFor({
    required String account,
    int? chainId,
  }) async {
    if (!validOwnerAddress(account)) throw ArgumentError('Invalid account');
    await _tail;
    final chain = chainId ?? AppConfig.current.chainId;
    final records = await _all();
    return records
        .where(
          (r) => r.chainId == chain && r.ownerAddress == account.toLowerCase(),
        )
        .toList()
      ..sort((a, b) => b.createdAtUtc.compareTo(a.createdAtUtc));
  }

  /// Persist uncertainty BEFORE requesting proof and making the HTTP call.
  /// An exception later must NEVER trigger an automatic replay.
  Future<void> start(OwnerRegistrationRecord attempt) => _serial(() async {
    final records = await _all();
    if (records.any((r) => r.attemptId == attempt.attemptId)) {
      throw StateError('Duplicate registration attempt');
    }
    // Validate before writing, including account, network and no secret fields.
    OwnerRegistrationRecord.fromJson(attempt.toJson());
    records.add(attempt);
    await _save(records);
  });

  Future<void> acknowledge({
    required String attemptId,
    required FaucetOwnerTokenRegistration response,
  }) => _serial(() async {
    final records = await _all();
    final index = records.indexWhere((r) => r.attemptId == attemptId);
    if (index < 0) throw StateError('Owner registration attempt not found');
    final updated = records[index].withResponse(response);
    // Reject malformed backend values before persisting a journal that would
    // become unreadable at the next launch.
    OwnerRegistrationRecord.fromJson(updated.toJson());
    records[index] = updated;
    await _save(records);
  });
}
