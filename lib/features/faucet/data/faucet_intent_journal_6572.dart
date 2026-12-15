import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/providers/service_providers.dart';
import 'package:scavium_wallet/core/services/secure_storage_service.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_intent_6572.dart';
import 'package:web3dart/crypto.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_policy_6564.dart';

final faucetIntentJournal6572Provider = Provider<FaucetIntentJournal6572>(
  (ref) => FaucetIntentJournal6572(ref.read(secureStorageProvider)),
);

/// Separate encrypted journal. Intent and generations are retained; never
/// store signatures, message challenges, private keys or raw signed txs.
class OwnerIntentRecord6572 {
  final OwnerIntent6572 intent;
  final String requestDigest;
  final String intentDigest;
  final String phase;
  final String generation;
  final List<Map<String, dynamic>> history;
  final Map<String, dynamic>? result;
  final Map<String, dynamic>? depositEvidence;
  final String? consentAt;
  OwnerIntentRecord6572._(
    this.intent,
    this.requestDigest,
    this.intentDigest,
    this.phase,
    this.generation,
    this.history,
    this.result,
    this.depositEvidence,
    this.consentAt,
  );
  bool get terminal =>
      const {'committed', 'superseded', 'aborted_closed'}.contains(phase);
  static Future<OwnerIntentRecord6572> initial(
    OwnerIntent6572 i, {
    Map<String, dynamic>? depositEvidence,
  }) async => OwnerIntentRecord6572._(
    i,
    await i.digest(request: true),
    await i.digest(),
    'preparing',
    '0',
    const [],
    null,
    validateEvidence(i, depositEvidence),
    null,
  );
  static Future<OwnerIntentRecord6572> fromJson(Map<String, dynamic> j) async {
    final i = OwnerIntent6572.fromJson(j['intent']);
    final request = text6572(j, 'request_sha256'),
        digest = text6572(j, 'intent_sha256');
    final phase = text6572(j, 'phase'), generation = text6572(j, 'generation');
    if (request != await i.digest(request: true) ||
        digest != await i.digest() ||
        !const {
          'preparing',
          'issued',
          'submitting',
          'unknown',
          'committed',
          'superseded',
          'aborted_closed',
        }.contains(phase) ||
        j['history'] is! List) {
      invalid6572();
    }
    uint6572(generation);
    final history = <Map<String, dynamic>>[];
    for (final item in j['history'] as List) {
      final h = object6572(item);
      final previous = OwnerIntent6572.fromJson(h['intent']);
      if (await previous.digest(request: true) != request ||
          await previous.digest() != h['intent_sha256']) {
        invalid6572();
      }
      uint6572(text6572(h, 'generation'));
      if (h['deposit_evidence'] != null) {
        validateEvidence(previous, object6572(h['deposit_evidence']));
      }
      history.add(Map.unmodifiable(h));
    }
    return OwnerIntentRecord6572._(
      i,
      request,
      digest,
      phase,
      generation,
      List.unmodifiable(history),
      j['result'] == null ? null : Map.unmodifiable(object6572(j['result'])),
      validateEvidence(
        i,
        j['deposit_evidence'] == null
            ? null
            : object6572(j['deposit_evidence']),
      ),
      j['consent_at'] == null ? null : text6572(j, 'consent_at'),
    );
  }

  Map<String, dynamic> toJson() => {
    'intent': intent.fields,
    'request_sha256': requestDigest,
    'intent_sha256': intentDigest,
    'phase': phase,
    'generation': generation,
    'history': history,
    if (result != null) 'result': result,
    if (depositEvidence != null) 'deposit_evidence': depositEvidence,
    if (consentAt != null) 'consent_at': consentAt,
  };
  OwnerIntentRecord6572 step(
    String phase, {
    String? generation,
    Map<String, dynamic>? result,
    String? consentAt,
  }) => OwnerIntentRecord6572._(
    intent,
    requestDigest,
    intentDigest,
    phase,
    generation ?? this.generation,
    history,
    result ?? this.result,
    depositEvidence,
    consentAt ?? this.consentAt,
  );
  Future<OwnerIntentRecord6572> renew(
    OwnerIntent6572 current, {
    Map<String, dynamic>? depositEvidence,
  }) async {
    if (terminal || await current.digest(request: true) != requestDigest) {
      invalid6572();
    }
    return OwnerIntentRecord6572._(
      current,
      requestDigest,
      await current.digest(),
      'preparing',
      generation,
      [
        ...history,
        {
          'intent': intent.fields,
          'intent_sha256': intentDigest,
          'generation': generation,
          'phase': phase,
          if (this.depositEvidence != null)
            'deposit_evidence': this.depositEvidence,
          if (consentAt != null) 'consent_at': consentAt,
        },
      ],
      null,
      validateEvidence(current, depositEvidence),
      null,
    );
  }

  static Map<String, dynamic>? validateEvidence(
    OwnerIntent6572 i,
    Map<String, dynamic>? evidence,
  ) {
    if (evidence == null) return null;
    if (!i.deposit) invalid6572();
    final origin = FaucetDepositPolicy.fromJson(
      object6572(evidence['origin_policy']),
    );
    final current = FaucetDepositPolicy.fromJson(
      object6572(evidence['current_policy']),
    );
    if (origin.policyId != i['origin_policy_id'] ||
        current.policyId != i['policy_id'] ||
        current.revision != i['policy_revision'] ||
        current.expiresAtRaw != i['policy_expires_at'] ||
        current.erc20Recipient.toLowerCase() != i['erc20_recipient'] ||
        current.scvRecipient.toLowerCase() != i['scv_recipient'] ||
        current.minConfirmations.toString() !=
            i['min_canonical_confirmations'] ||
        current.chainId.toString() != i['chain_id'] ||
        current.campaignId != i['resource_id'] ||
        current.tokenId != i['token_id'] ||
        current.tokenContract.toLowerCase() != i['token_contract'] ||
        !origin.compatibleOrigin(current, i['asset'])) {
      invalid6572();
    }
    return Map.unmodifiable(evidence);
  }

  bool knows(String digest, String gen) =>
      intentDigest == digest && generation == gen ||
      history.any(
        (h) => h['intent_sha256'] == digest && h['generation'] == gen,
      );
}

class FaucetIntentJournal6572 {
  final SecureStorageService storage;
  FaucetIntentJournal6572(this.storage);
  static Future<void>? _tail;
  Future<T> _serial<T>(Future<T> Function() task) {
    final run = (_tail ?? Future<void>.value()).then((_) => task());
    late final Future<void> tail;
    void release() {
      if (identical(_tail, tail)) _tail = null;
    }

    tail = run.then<void>(
      (_) => release(),
      onError: (Object _, StackTrace _) => release(),
    );
    _tail = tail;
    return run;
  }

  String _key(String owner, String chain, String audience) =>
      'faucet_owner_intent_6572_${bytesToHex(keccakUtf8(jsonEncode([addressCanonical6572(owner), chain, audience6572(audience)])))}';
  Future<List<OwnerIntentRecord6572>> _read(String key) async {
    final raw = await storage.read(key);
    if (raw == null) return [];
    final j = object6572(jsonDecode(raw));
    if (j['version'] != 1 || j['items'] is! List) invalid6572();
    final rows = <OwnerIntentRecord6572>[];
    final keys = <String>{};
    for (final item in j['items'] as List) {
      final row = await OwnerIntentRecord6572.fromJson(object6572(item));
      if (!keys.add(row.intent['request_key']) ||
          _key(
                row.intent['owner_address'],
                row.intent['chain_id'],
                row.intent['audience'],
              ) !=
              key) {
        invalid6572();
      }
      rows.add(row);
    }
    return rows;
  }

  Future<void> _write(String key, List<OwnerIntentRecord6572> rows) async {
    await storage.writeAndVerify(
      key,
      jsonEncode({'version': 1, 'items': rows.map((r) => r.toJson()).toList()}),
    );
  }

  Future<List<OwnerIntentRecord6572>> list(
    String owner,
    String chain,
    String audience,
  ) => _serial(() => _read(_key(owner, chain, audience)));
  Future<void> put(
    OwnerIntentRecord6572 next, {
    OwnerIntentRecord6572? previous,
  }) => _serial(() async {
    final i = next.intent;
    final key = _key(i['owner_address'], i['chain_id'], i['audience']);
    final rows = await _read(key);
    final idx = rows.indexWhere(
      (r) => r.intent['request_key'] == i['request_key'],
    );
    if (idx < 0) {
      if (previous != null ||
          rows.any(
            (r) =>
                !r.terminal &&
                !i.deposit &&
                !r.intent.deposit &&
                r.intent['token_id'] == i['token_id'],
          )) {
        throw StateError('An owner operation needs reconciliation first');
      }
      rows.add(next);
    } else {
      final old = rows[idx];
      if (previous == null ||
          jsonEncode(old.toJson()) != jsonEncode(previous.toJson()) ||
          old.terminal ||
          old.requestDigest != next.requestDigest) {
        throw StateError('Owner intent journal changed');
      }
      rows[idx] = next;
    }
    await _write(key, rows);
  });
}
