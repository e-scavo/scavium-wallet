import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_wallet_proof_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_intent_journal_6572.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_intent_6572.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';

final faucetIntentService6572Provider = Provider<FaucetIntentService6572>(
  (ref) => FaucetIntentService6572(
    ref.read(faucetClientProvider),
    ref.read(faucetWalletProofServiceProvider),
    ref.read(faucetIntentJournal6572Provider),
  ),
);

typedef OwnerConsent6572 = Future<bool> Function(OwnerIntent6572 intent);

class FaucetIntentService6572 {
  final FaucetClient client;
  final FaucetWalletProofService proofService;
  final FaucetIntentJournal6572 journal;
  FaucetIntentService6572(this.client, this.proofService, this.journal);
  static final _active = <String>{};
  String _scope(OwnerIntent6572 i) =>
      '${i['audience']}|${i['chain_id']}|${i['owner_address']}|${i.deposit ? i['request_key'] : i['token_id']}';
  void requireContext(OwnerIntent6572 i) {
    if (i['audience'] != audience6572(client.baseUrl) ||
        i['chain_id'] != '${AppConfig.current.chainId}') {
      invalid6572();
    }
  }

  Future<List<OwnerIntentRecord6572>> saved(String owner) =>
      journal.list(owner, '${AppConfig.current.chainId}', client.baseUrl);

  /// Only a new, explicit UI action can enter this method. Recovery is never
  /// automatically replayed. A lost issuance response is uncertain too.
  Future<Map<String, dynamic>?> submit(
    OwnerIntent6572 intent, {
    required OwnerConsent6572 confirm,
    required void Function() assertCurrent,
    OwnerIntentRecord6572? recovery,
    Map<String, dynamic>? depositEvidence,
  }) async {
    requireContext(intent);
    if (intent.deposit && depositEvidence == null) invalid6572();
    OwnerIntentRecord6572.validateEvidence(intent, depositEvidence);
    assertCurrent();
    final scope = _scope(intent);
    if (!_active.add(scope)) {
      throw StateError('Owner operation already in progress');
    }
    try {
      if (!await client.ownerContract6572() ||
          await client.claimChainId() != AppConfig.current.chainId) {
        throw StateError('Managed contract not advertised');
      }
      assertCurrent();
      BigInt? previous;
      late OwnerIntentRecord6572 row;
      if (recovery == null) {
        row = await OwnerIntentRecord6572.initial(
          intent,
          depositEvidence: depositEvidence,
        );
        await journal.put(row);
      } else {
        if (recovery.terminal ||
            recovery.requestDigest != await intent.digest(request: true)) {
          invalid6572();
        }
        final status = await _status(recovery, assertCurrent);
        if (status['status'] != 'not_committed' ||
            status['retry_eligible'] != true) {
          throw StateError('Operation must be reconciled, not resent');
        }
        if (status['execution_state'] != 'never_issued') {
          previous = uint6572(
            text6572(status, 'attempt_generation'),
            positive: true,
          );
        }
        row = await recovery
            .step(recovery.phase, generation: previous?.toString())
            .renew(intent, depositEvidence: depositEvidence);
        await journal.put(row, previous: recovery);
      }
      assertCurrent();
      final generic = await proofService.createProof(intent['owner_address']);
      assertCurrent();
      final response = await client.issueOwnerIntent6572(intent, generic);
      final challenge = await OwnerIntentChallenge6572.verify(
        response,
        intent,
        now: DateTime.now().toUtc(),
        previousGeneration: previous,
      );
      final issued = row.step(
        'issued',
        generation: challenge.generation.toString(),
      );
      await journal.put(issued, previous: row);
      row = issued;
      assertCurrent();
      if (!await confirm(intent)) return null;
      assertCurrent();
      challenge.requireFresh(DateTime.now().toUtc());
      final consentAt = DateTime.now().toUtc().toIso8601String();
      final signature = await proofService.signer.signExactMessage(
        walletAddress: intent['owner_address'],
        message: challenge.message,
      );
      assertCurrent();
      challenge.requireFresh(DateTime.now().toUtc());
      final submitting = row.step('submitting', consentAt: consentAt);
      await journal.put(submitting, previous: row);
      row = submitting;
      assertCurrent();
      challenge.requireFresh(DateTime.now().toUtc());
      final result = await client.executeOwnerIntent6572(
        intent,
        FaucetWalletProof(
          walletAddress: intent['owner_address'],
          challengeId: challenge.id,
          signature: signature,
        ),
      );
      if (intent.deposit) {
        // A 201 is never proof of exact attribution by itself. The caller must
        // reconcile 6566, and the managed receipt remains independently readable.
        if (result['campaign_id'] != intent['resource_id'] ||
            result['token_id'] != intent['token_id']) {
          invalid6572();
        }
        return result;
      }
      final receipt =
          intent['operation'].startsWith('campaign_') &&
                  intent['operation'] != 'campaign_enable_verified'
              ? object6572(result['operation_receipt'])
              : result;
      _validateReceipt(row, receipt, mutation: true);
      final lifecycle = OwnerLifecycle6572.parse(result['owner_lifecycle']);
      if (lifecycle == null ||
          !lifecycle.managed ||
          lifecycle.version != receipt['resource_version'] ||
          !lifecycle.identity.entries.every(
            (e) => intent.fields[e.key] == e.value,
          ) ||
          (lifecycle.campaign
                  ? lifecycle.raw['campaign_id']
                  : lifecycle.tokenId) !=
              intent['resource_id']) {
        invalid6572();
      }
      final op = intent['operation'];
      if (op == 'token_enable_verified' &&
              !lifecycle.can('distribution_enabled') ||
          op == 'token_disable' && lifecycle.can('distribution_authorized') ||
          op == 'campaign_enable_verified' &&
              !lifecycle.can('campaign_enabled') ||
          const {
                'campaign_create',
                'campaign_update',
                'campaign_disable',
              }.contains(op) &&
              lifecycle.can('campaign_authorized')) {
        invalid6572();
      }
      await journal.put(
        row.step('committed', result: receiptWithoutLifecycle(receipt)),
        previous: row,
      );
      return result;
    } finally {
      _active.remove(scope);
    }
  }

  Map<String, dynamic> receiptWithoutLifecycle(Map<String, dynamic> r) =>
      Map.from(r)..remove('owner_lifecycle');
  void _identity(OwnerIntentRecord6572 row, Map<String, dynamic> result) {
    final i = row.intent;
    for (final k in [
      'request_key',
      'operation',
      'resource_type',
      'resource_id',
    ]) {
      if (result[k] != i[k]) invalid6572();
    }
    if (result['request_sha256'] != row.requestDigest) invalid6572();
  }

  void _validateReceipt(
    OwnerIntentRecord6572 row,
    Map<String, dynamic> result, {
    bool mutation = false,
  }) {
    _identity(row, result);
    final gen = text6572(result, 'attempt_generation'),
        digest = text6572(result, 'intent_sha256');
    uint6572(gen, positive: true);
    // Lost issuance acknowledgement: only the exact persisted intent is allowed.
    if (!row.knows(digest, gen) &&
        !(row.phase == 'preparing' && digest == row.intentDigest)) {
      invalid6572();
    }
    nanos6572(text6572(result, 'committed_at'));
    if (row.intent.deposit) {
      if (result['status'] != 'committed' ||
          result['asset'] != row.intent['asset'] ||
          result['tx_hash'] != row.intent['tx_hash'] ||
          result['reconciliation_required'] != true) {
        invalid6572();
      }
      uint6572(text6572(result, 'credited_amount_wei'), positive: true);
      return;
    }
    uint6572(text6572(result, 'audit_id'), positive: true);
    if (mutation) {
      if (result['status'] != 'committed' ||
          result['applied'] != true ||
          result['replayed'] != false ||
          !version6572.hasMatch(text6572(result, 'resource_version'))) {
        invalid6572();
      }
    } else {
      if (!version6572.hasMatch(text6572(result, 'result_version')) ||
          !const {'committed', 'superseded'}.contains(result['status']) ||
          result['current_matches'] != (result['status'] == 'committed') ||
          (result['status'] == 'committed' &&
              result['current_version'] != result['result_version']) ||
          (result.containsKey('current_version') &&
              !version6572.hasMatch(text6572(result, 'current_version')))) {
        invalid6572();
      }
    }
  }

  Future<Map<String, dynamic>> _status(
    OwnerIntentRecord6572 row,
    void Function() assertCurrent,
  ) async {
    requireContext(row.intent);
    assertCurrent();
    final proof = await proofService.createProof(row.intent['owner_address']);
    assertCurrent();
    final r = await client.readOwnerOperation6572(
      row.intent['request_key'],
      proof,
    );
    assertCurrent();
    if (r['request_key'] != row.intent['request_key']) invalid6572();
    if (r['status'] == 'not_committed') {
      final state = text6572(r, 'execution_state');
      final retry = bool6572(r, 'retry_eligible');
      if (state == 'never_issued') {
        if (!retry || r.length != 4) invalid6572();
      } else {
        _identity(row, r);
        final gen = text6572(r, 'attempt_generation');
        uint6572(gen, positive: true);
        if (!row.knows(text6572(r, 'intent_sha256'), gen) &&
            !(row.phase == 'preparing' &&
                r['intent_sha256'] == row.intentDigest)) {
          invalid6572();
        }
        nanos6572(text6572(r, 'deadline_at'));
        if (!const {
              'issued',
              'in_flight',
              'aborted',
              'expired',
            }.contains(state) ||
            retry != const {'aborted', 'expired'}.contains(state)) {
          invalid6572();
        }
      }
    } else {
      _validateReceipt(row, r);
    }
    return r;
  }

  Future<Map<String, dynamic>> recover(
    OwnerIntentRecord6572 row, {
    required void Function() assertCurrent,
  }) async {
    final scope = _scope(row.intent);
    if (!_active.add(scope)) {
      throw StateError('Owner operation already in progress');
    }
    try {
      final status = await _status(row, assertCurrent);
      if (!row.terminal &&
          !row.intent.deposit &&
          const {'committed', 'superseded'}.contains(status['status'])) {
        await journal.put(
          row.step(status['status'] as String, result: status),
          previous: row,
        );
      }
      return status;
    } finally {
      _active.remove(scope);
    }
  }

  /// Deposit is terminal only after exact 6566 credit agrees with receipt.
  Future<void> acknowledgeDeposit(
    OwnerIntentRecord6572 row, {
    required BigInt credited,
    required void Function() assertCurrent,
  }) async {
    if (!row.intent.deposit || credited <= BigInt.zero) invalid6572();
    final r = await _status(row, assertCurrent);
    if (r['status'] != 'committed' ||
        r['credited_amount_wei'] != credited.toString()) {
      invalid6572();
    }
    if (!row.terminal) {
      await journal.put(row.step('committed', result: r), previous: row);
    }
  }
}
