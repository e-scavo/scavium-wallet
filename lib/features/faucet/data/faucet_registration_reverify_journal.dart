import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/providers/service_providers.dart';
import 'package:scavium_wallet/core/services/secure_storage_service.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_catalog.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:web3dart/crypto.dart';

final faucetRegistrationReverifyJournalProvider = Provider<
  FaucetRegistrationReverifyJournal
>((ref) => FaucetRegistrationReverifyJournal(ref.read(secureStorageProvider)));

/// Independent, encrypted evidence for the 6571 *existing registration*
/// re-verification. It never rewrites or removes the original registration
/// journal, never stores proof/signature/challenge, and never auto-retries.
class FaucetRegistrationReverifyRecord {
  final String owner, baseUrl;
  final int chainId;
  final FaucetOwnerRegistrationEntry original;
  final DateTime preparedUtc;
  final DateTime? resolvedUtc;

  /// Only approved or verified to have stopped before the reverify HTTP call.
  final String? resolution;

  const FaucetRegistrationReverifyRecord({
    required this.owner,
    required this.baseUrl,
    required this.chainId,
    required this.original,
    required this.preparedUtc,
    this.resolvedUtc,
    this.resolution,
  });

  bool get unresolved => resolvedUtc == null;

  void validate() {
    if (!validOwnerAddress(owner) ||
        baseUrl.isEmpty ||
        chainId <= 0 ||
        !original.canReverify ||
        !preparedUtc.isUtc ||
        (resolvedUtc != null && !resolvedUtc!.isUtc) ||
        (resolvedUtc == null) != (resolution == null) ||
        (resolution != null &&
            !const {'approved', 'not_sent'}.contains(resolution))) {
      throw const FormatException('Invalid re-verification journal intent');
    }
  }

  Map<String, dynamic> toJson() {
    validate();
    return {
      'version': 1,
      'owner': owner,
      'base_url': baseUrl,
      'chain_id': chainId,
      'original': original.toSnapshotJson(),
      'prepared_utc': preparedUtc.toIso8601String(),
      'resolved_utc': resolvedUtc?.toIso8601String(),
      'resolution': resolution,
    };
  }

  factory FaucetRegistrationReverifyRecord.fromJson(Map<String, dynamic> raw) {
    if (raw['version'] != 1 ||
        raw['owner'] is! String ||
        raw['base_url'] is! String ||
        raw['chain_id'] is! int ||
        raw['original'] is! Map ||
        raw['prepared_utc'] is! String ||
        (raw['resolved_utc'] != null && raw['resolved_utc'] is! String) ||
        (raw['resolution'] != null && raw['resolution'] is! String)) {
      throw const FormatException('Unsupported re-verification journal');
    }
    final prepared = DateTime.tryParse(raw['prepared_utc'] as String);
    final resolved =
        raw['resolved_utc'] == null
            ? null
            : DateTime.tryParse(raw['resolved_utc'] as String);
    if (prepared == null || (raw['resolved_utc'] != null && resolved == null)) {
      throw const FormatException('Invalid re-verification journal dates');
    }
    final record = FaucetRegistrationReverifyRecord(
      owner: raw['owner'] as String,
      baseUrl: raw['base_url'] as String,
      chainId: raw['chain_id'] as int,
      original: FaucetOwnerRegistrationEntry.fromJson(
        Map<String, dynamic>.from(raw['original'] as Map),
      ),
      preparedUtc: prepared,
      resolvedUtc: resolved,
      resolution: raw['resolution'] as String?,
    );
    record.validate();
    return record;
  }

  FaucetRegistrationReverifyRecord close(String result) =>
      FaucetRegistrationReverifyRecord(
        owner: owner,
        baseUrl: baseUrl,
        chainId: chainId,
        original: original,
        preparedUtc: preparedUtc,
        resolvedUtc: DateTime.now().toUtc(),
        resolution: result,
      );
}

class FaucetRegistrationReverifyJournal {
  final SecureStorageService storage;
  const FaucetRegistrationReverifyJournal(this.storage);

  static Future<void> _tail = Future<void>.value();

  static Future<T> _serial<T>(Future<T> Function() work) {
    final task = _tail.then((_) => work());
    _tail = task.then<void>((_) {}, onError: (Object _) {});
    return task;
  }

  String _key(String owner, int chain, String base) {
    if (!validOwnerAddress(owner) || chain <= 0 || base.isEmpty) {
      throw const FaucetException('Invalid re-verification journal scope');
    }
    return 'wallet_registration_reverify_v1_${bytesToHex(keccakUtf8(jsonEncode([base, chain, owner.toLowerCase()])))}';
  }

  Future<List<FaucetRegistrationReverifyRecord>> _readAll(String key) async {
    final raw = await storage.read(key);
    if (raw == null) return <FaucetRegistrationReverifyRecord>[];
    final decoded = jsonDecode(raw);
    if (decoded is! Map ||
        decoded['version'] != 1 ||
        decoded['items'] is! List) {
      throw const FormatException('Corrupt re-verification journal');
    }
    final records = <FaucetRegistrationReverifyRecord>[];
    for (final item in decoded['items'] as List) {
      if (item is! Map) {
        throw const FormatException('Invalid re-verification journal item');
      }
      records.add(
        FaucetRegistrationReverifyRecord.fromJson(
          Map<String, dynamic>.from(item),
        ),
      );
    }
    return records;
  }

  Future<void> _writeAll(
    String key,
    List<FaucetRegistrationReverifyRecord> records,
  ) async {
    final data = jsonEncode({
      'version': 1,
      'items': records.map((r) => r.toJson()).toList(),
    });
    await storage.writeAndVerify(key, data);
    if (await storage.read(key) != data) {
      throw StateError('Re-verification journal write not verified');
    }
  }

  Future<FaucetRegistrationReverifyRecord?> load({
    required String owner,
    required int chain,
    required String base,
  }) => _serial(() async {
    final items = await _readAll(_key(owner, chain, base));
    for (final record in items) {
      if (record.owner.toLowerCase() != owner.toLowerCase() ||
          record.chainId != chain ||
          record.baseUrl != base) {
        throw const FormatException('Re-verification journal scope mismatch');
      }
    }
    final pending = items.where((r) => r.unresolved).toList();
    if (pending.length > 1) {
      throw const FormatException(
        'Multiple unresolved re-verification attempts',
      );
    }
    return pending.isEmpty ? null : pending.single;
  });

  /// Persist and verify BEFORE signing. Resolved history is retained; an
  /// unresolved request (even for the same ID) always blocks a new request.
  Future<void> prepare(FaucetRegistrationReverifyRecord intent) => _serial(
    () async {
      intent.validate();
      final key = _key(intent.owner, intent.chainId, intent.baseUrl);
      final records = await _readAll(key);
      if (records.any(
        (r) =>
            r.unresolved ||
            (r.original.id == intent.original.id && r.resolution == 'approved'),
      )) {
        throw const FaucetException(
          'Registration already reverified or pending; reconcile first.',
        );
      }
      records.add(intent);
      await _writeAll(key, records);
    },
  );

  /// Complete only after a validated HTTP 200 or an authenticated owner GET.
  Future<void> resolve(
    FaucetRegistrationReverifyRecord expected,
    FaucetOwnerRegistrationEntry approved,
  ) => _serial(() async {
    if (approved.status != 'approved' ||
        !const {
          'verified_owner_onchain',
          'verified_role_onchain',
        }.contains(approved.reason) ||
        !expected.original.sameOriginal(approved)) {
      throw const FaucetInvalidResponseError(
        'Re-verification acknowledgement does not match original registration',
      );
    }
    final key = _key(expected.owner, expected.chainId, expected.baseUrl);
    final records = await _readAll(key);
    final index = records.indexWhere(
      (r) =>
          r.unresolved &&
          r.preparedUtc == expected.preparedUtc &&
          r.original.sameOriginal(expected.original),
    );
    if (index < 0) {
      throw const FaucetException('Re-verification journal changed or missing');
    }
    records[index] = records[index].close('approved');
    await _writeAll(key, records);
  });

  /// Only call this when the service has NOT invoked the reverify POST.
  /// Keeps an append-only record of the abandoned pre-send attempt.
  Future<void> markNotSent(FaucetRegistrationReverifyRecord expected) =>
      _serial(() async {
        final key = _key(expected.owner, expected.chainId, expected.baseUrl);
        final records = await _readAll(key);
        final index = records.indexWhere(
          (r) =>
              r.unresolved &&
              r.preparedUtc == expected.preparedUtc &&
              r.original.sameOriginal(expected.original),
        );
        if (index < 0) {
          throw const FaucetException(
            'Pre-send re-verification journal changed or missing.',
          );
        }
        records[index] = records[index].close('not_sent');
        await _writeAll(key, records);
      });
}
