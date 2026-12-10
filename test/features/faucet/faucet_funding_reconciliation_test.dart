import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_funding_recovery_service.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_repository.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_funding_recovery_journal.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_funding_transfer_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_diagnostic.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_reconciliation.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_recovery.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_transfer.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_policy_6564.dart';
import 'package:scavium_wallet/features/faucet/presentation/campaign_funding_panel.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';

import 'campaign_funding_panel_test.dart' show campaign;
import 'faucet_campaign_funding_test.dart' as f;
import 'faucet_funding_recovery_test.dart' show MemoryFundingStorage;
import 'faucet_funding_transfer_test.dart' as tr;
import 'faucet_policy_6564_integration_test.dart' show TestWalletController;
import 'faucet_policy_6564_test.dart' as p;

class _ProofSigner extends f.FakeProofSigner {
  @override
  Future<String> signExactMessage({
    required String walletAddress,
    required String message,
  }) {
    expect(walletAddress.toLowerCase(), f.owner.toLowerCase());
    return super.signExactMessage(walletAddress: f.owner, message: message);
  }
}

class _Unlocked extends AppLockStateController {
  @override
  bool build() => false;
}

FaucetFundingObservation _fresh(FaucetFundingTransferRecord row) =>
    FaucetFundingObservation(
      chainId: row.chainId,
      tokenId: row.tokenId,
      contractAddress: row.contractAddress,
      request: FaucetFundingDepositRequest(
        ownerAddress: row.owner,
        campaignId: row.campaignId,
        asset: row.asset,
        txHash: row.txHash,
        policy: FaucetDepositPolicy.fromJson(p.policyJson(DateTime.now())),
      ),
      observedRecipient: row.recipient,
      amountWei: row.amountWei,
      confirmations: 380,
      observedNonce: row.nonce,
      verifiedDestination: true,
    );

FaucetFundingRecoveryRecord _previous(FaucetFundingTransferRecord row) =>
    FaucetFundingRecoveryRecord.fromJson({
      ...FaucetFundingRecoveryRecord.fromObservation(_fresh(row)).toJson(),
      'state': 'submittedUnknown',
    });

Map<String, dynamic> _status(
  FaucetFundingRecoveryRecord record, {
  bool credited = false,
}) => {
  'chain_id': record.chainId.toString(),
  'campaign_id': record.request.campaignId,
  'token_id': record.tokenId,
  'owner_address': record.request.ownerAddress,
  'asset': record.request.asset,
  'tx_hash': record.request.txHash,
  'status': credited ? 'credited' : 'not_credited',
  'credited_amount_wei': credited ? record.amountWei : '0',
};

void _seed(MemoryFundingStorage storage, FaucetFundingRecoveryRecord previous) {
  // Actual v1 schema from impl21.2, without a new history field.
  storage.value = jsonEncode({
    'version': 1,
    'items': [previous.toJson()],
  });
}

Future<FaucetFundingRecoveryRecord> _saved(
  FaucetFundingRecoveryJournal journal,
) async =>
    (await journal.listFor(
      owner: f.owner,
      chainId: p.chain,
      campaignId: f.contractId,
      tokenId: 'sctest1',
    )).single;

class _Recovery implements FaucetFundingRecoveryService {
  final FaucetFundingTransferRecord row;
  int reads = 0;
  _Recovery(this.row);

  @override
  Future<FaucetFundingObservation> inspect({
    required FaucetFundingDepositRequest request,
    required String tokenId,
  }) async {
    reads++;
    expect(request.txHash, row.txHash);
    expect(request.asset, row.asset);
    expect(request.campaignId, row.campaignId);
    expect(tokenId, row.tokenId);
    return _fresh(row);
  }

  @override
  Future<FaucetFundingOwnerBalances> readBalances({
    required String owner,
    required String tokenId,
  }) => throw StateError('Unexpected balance request');
}

void main() {
  for (final asset in ['erc20', 'scv']) {
    test('strict $asset reconciliation identity and exact credit', () {
      final previous = _previous(tr.signed(tr.intent(asset: asset)));
      final absent = FaucetFundingReconciliation.fromJson(
        _status(previous),
        previous,
      );
      expect(absent.credited, false);
      expect(absent.amountWei, BigInt.zero);
      final credit = FaucetFundingReconciliation.fromJson(
        _status(previous, credited: true),
        previous,
      );
      expect(credit.credited, true);
      expect(credit.amountWei.toString(), previous.amountWei);
      for (final mutation in <Map<String, dynamic>>[
        {'chain_id': previous.chainId},
        {'chain_id': '1'},
        {'campaign_id': 'other'},
        {'token_id': 'other'},
        {'owner_address': p.recipient},
        {'asset': asset == 'erc20' ? 'scv' : 'erc20'},
        {'tx_hash': '0x${'f' * 64}'},
        {'status': 'unknown'},
        {'credited_amount_wei': 0},
        {'credited_amount_wei': '1'},
        {'credited_amount_wei': '00'},
      ]) {
        expect(
          () => FaucetFundingReconciliation.fromJson({
            ..._status(previous),
            ...mutation,
          }, previous),
          throwsA(isA<FaucetInvalidResponseError>()),
        );
      }
      expect(
        () => FaucetFundingReconciliation.fromJson({
          ..._status(previous, credited: true),
          'credited_amount_wei': '1',
        }, previous),
        throwsA(isA<FaucetInvalidResponseError>()),
      );
    });
  }

  test(
    'signed exact-hash GET, no POST deposit, fresh challenge each time',
    () async {
      final row = _previous(tr.signed(tr.intent()));
      var challenges = 0;
      var gets = 0;
      final signer = _ProofSigner();
      final repo = f.repository(
        MockClient((req) async {
          if (req.url.path == '/api/v1/wallet/challenge') {
            return f.challenge(++challenges);
          }
          expect(req.method, 'GET');
          expect(
            req.url.path,
            '/api/v1/wallet/campaigns/${row.request.campaignId}/funding/deposits/${row.request.txHash}',
          );
          gets++;
          expect(
            req.url.queryParameters['owner_address'],
            f.owner.toLowerCase(),
          );
          expect(req.url.queryParameters['wallet_challenge_id'], 'ch_$gets');
          expect(req.url.queryParameters['asset'], 'erc20');
          expect(req.url.queryParameters.containsKey('amount_wei'), false);
          return http.Response(jsonEncode(_status(row)), 200);
        }),
        signer,
      );
      for (var i = 0; i < 2; i++) {
        expect((await repo.fundingDepositStatus(row)).credited, false);
      }
      expect(challenges, 2);
      expect(gets, 2);
      expect(signer.signs, 2);
    },
  );

  for (final httpStatus in [400, 401, 404, 409, 422, 503]) {
    test('HTTP $httpStatus never means not_credited', () async {
      final previous = _previous(tr.signed(tr.intent()));
      final repo = f.repository(
        MockClient((req) async {
          if (req.url.path == '/api/v1/wallet/challenge') return f.challenge(1);
          expect(req.method, 'GET');
          return http.Response(jsonEncode(_status(previous)), httpStatus);
        }),
        _ProofSigner(),
      );
      await expectLater(
        repo.fundingDepositStatus(previous),
        throwsA(isA<FaucetException>()),
      );
    });
  }

  test(
    'legacy record remains blocked across restart and requires fresh CAS',
    () async {
      final row = tr.signed(tr.intent());
      final storage = MemoryFundingStorage();
      _seed(storage, _previous(row));
      final journal = FaucetFundingRecoveryJournal(storage);
      final old = await _saved(journal);
      final absent = FaucetFundingReconciliation.fromJson(_status(old), old);
      expect(journal.acquireOperation(row.txHash), true);
      expect(
        FaucetFundingRecoveryJournal(storage).acquireOperation(row.txHash),
        false,
      );
      try {
        final reviewed = await journal.recordNotCredited(old, absent);
        expect(reviewed.state, FaucetFundingRecoveryState.submittedUnknown);
        expect(reviewed.history.single.reason, 'server_not_credited');
        final restored = FaucetFundingRecoveryJournal(storage);
        expect((await _saved(restored)).submissionBlocked, true);
        await expectLater(
          restored.beginSubmission(_fresh(row)),
          throwsStateError,
        );
        await expectLater(
          restored.beginReconciledSubmission(_fresh(row), old, absent),
          throwsStateError,
        );
        final fresh = FaucetFundingReconciliation.fromJson(
          _status(reviewed),
          reviewed,
        );
        await restored.beginReconciledSubmission(_fresh(row), reviewed, fresh);
        final saved = await _saved(restored);
        expect(saved.submissionBlocked, true);
        expect(saved.history.map((e) => e.reason), [
          'server_not_credited',
          'reconciled_submission_started',
        ]);
        await expectLater(
          restored.beginReconciledSubmission(_fresh(row), reviewed, fresh),
          throwsStateError,
        );
      } finally {
        journal.releaseOperation(row.txHash);
      }
    },
  );

  test(
    '422 is recorded without allowing replay; failed reconciliation write stays blocked',
    () async {
      final row = tr.signed(tr.intent());
      final storage = MemoryFundingStorage();
      _seed(storage, _previous(row));
      final journal = FaucetFundingRecoveryJournal(storage);
      await journal.recordInvalidRejection(_fresh(row));
      final prior = await _saved(journal);
      expect(prior.history.single.reason, 'post_422_invalid');
      expect(prior.submissionBlocked, true);
      final absent = FaucetFundingReconciliation.fromJson(
        _status(prior),
        prior,
      );
      expect(journal.acquireOperation(row.txHash), true);
      try {
        storage.discardWrites = true;
        await expectLater(
          journal.recordNotCredited(prior, absent),
          throwsStateError,
        );
        expect((await _saved(journal)).submissionBlocked, true);
        expect((await _saved(journal)).history.length, 1);
      } finally {
        journal.releaseOperation(row.txHash);
      }
    },
  );

  test(
    'exact credited lookup repairs both journals; absence cannot erase credit',
    () async {
      final row = tr.signed(tr.intent());
      final storage = MemoryFundingStorage();
      _seed(storage, _previous(row));
      final journal = FaucetFundingRecoveryJournal(storage);
      final transfers = FaucetFundingTransferJournal(
        tr.MemoryTransferStorage(),
      );
      await transfers.recordSigned(row);
      await transfers.markSubmitted(row);
      await transfers.recordObservation(_fresh(row));
      final old = await _saved(journal);
      final credit = FaucetFundingReconciliation.fromJson(
        _status(old, credited: true),
        old,
      );
      expect(journal.acquireOperation(row.txHash), true);
      try {
        final credited = await journal.reconcileCredited(old, credit);
        await transfers.reconcileAcknowledgement(credited);
        expect(credited.history.single.reason, 'server_credited');
        expect(
          (await transfers.listFor(p.chain, f.owner)).single.state,
          FaucetFundingTransferState.credited,
        );
        final absent = FaucetFundingReconciliation.fromJson(
          _status(credited),
          credited,
        );
        await expectLater(
          journal.recordNotCredited(credited, absent),
          throwsStateError,
        );
      } finally {
        journal.releaseOperation(row.txHash);
      }
    },
  );

  test(
    'journal queues retain cross-instance exclusion after failure',
    () async {
      final row = tr.signed(tr.intent());
      final storage = tr.MemoryTransferStorage();
      final first = FaucetFundingTransferJournal(storage);
      final second = FaucetFundingTransferJournal(storage);
      final results = await Future.wait([
        first.recordSigned(row).then((_) => true, onError: (Object _) => false),
        second
            .recordSigned(row)
            .then((_) => true, onError: (Object _) => false),
      ]);
      expect(results, [true, false]);
      expect(
        (await second.listFor(p.chain, f.owner)).single.txHash,
        row.txHash,
      );
      await first.markSubmitted(row);
      expect(
        (await second.listFor(p.chain, f.owner)).single.state,
        FaucetFundingTransferState.submitted,
      );

      final recoveryStorage = MemoryFundingStorage();
      final journal = FaucetFundingRecoveryJournal(recoveryStorage);
      final other = FaucetFundingRecoveryJournal(recoveryStorage);
      await journal.recordInspection(_fresh(row));
      final attempts = await Future.wait([
        journal
            .beginSubmission(_fresh(row))
            .then((_) => true, onError: (Object _) => false),
        other
            .beginSubmission(_fresh(row))
            .then((_) => true, onError: (Object _) => false),
      ]);
      expect(attempts, [true, false]);
      expect((await _saved(other)).submissionBlocked, true);
    },
  );

  test('safe diagnostic recognizes lookup without exposing hash or proof', () {
    final diagnostic = FaucetCampaignDiagnostic.fromError(
      FaucetException(
        'failure',
        statusCode: 409,
        code: 'funding_deposit_attribution_conflict',
        endpointPath:
            '/api/v1/wallet/campaigns/sctest1-pilot-1/funding/deposits/${tr.hash}',
        httpMethod: 'GET',
      ),
    );
    expect(
      diagnostic.operation,
      'GET /api/v1/wallet/campaigns/{id}/funding/deposits/{hash}',
    );
    expect(diagnostic.safeReport, isNot(contains(tr.hash)));
  });

  for (final scenario in [
    'recover',
    'already',
    'race',
    'unavailable',
    'conflict',
    'rejected',
  ]) {
    testWidgets('legacy 422 recovery UI: $scenario', (tester) async {
      final row = tr.signed(tr.intent());
      final storage = MemoryFundingStorage();
      _seed(storage, _previous(row));
      final journal = FaucetFundingRecoveryJournal(storage);
      final transfers = FaucetFundingTransferJournal(
        tr.MemoryTransferStorage(),
      );
      await transfers.recordSigned(row);
      await transfers.markSubmitted(row);
      await transfers.recordObservation(_fresh(row));
      final recovery = _Recovery(row);
      var challenges = 0;
      var lookups = 0;
      var posts = 0;
      final repo = f.repository(
        MockClient((req) async {
          if (req.url.path == '/api/v1/wallet/challenge') {
            return f.challenge(++challenges);
          }
          if (req.method == 'GET') {
            lookups++;
            expect(
              req.url.path.endsWith('/funding/deposits/${row.txHash}'),
              true,
            );
            final previous = _previous(row);
            return http.Response(
              jsonEncode(
                _status(
                  previous,
                  credited:
                      scenario == 'already' ||
                      (scenario == 'race' && lookups == 3),
                ),
              ),
              scenario == 'unavailable'
                  ? 503
                  : scenario == 'conflict'
                  ? 409
                  : 200,
            );
          }
          posts++;
          expect(req.method, 'POST');
          expect(req.url.path.endsWith('/funding/deposits'), true);
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['tx_hash'], row.txHash);
          expect(body['asset'], 'erc20');
          expect(body.containsKey('amount_wei'), false);
          expect(body.containsKey('policy_revision'), true);
          expect(body.containsKey('policy_expires_at'), true);
          expect((await _saved(journal)).submissionBlocked, true);
          if (scenario == 'rejected') {
            return http.Response(
              jsonEncode({'code': 'funding_deposit_invalid'}),
              422,
            );
          }
          return http.Response(
            jsonEncode(
              f.fundingSnapshot(status: 'credited_chain_snapshot_pending'),
            ),
            201,
          );
        }),
        _ProofSigner(),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appLockStateControllerProvider.overrideWith(_Unlocked.new),
            walletControllerProvider.overrideWith(TestWalletController.new),
            faucetOwnerRepositoryProvider.overrideWithValue(repo),
            faucetFundingRecoveryServiceProvider.overrideWithValue(recovery),
            faucetFundingRecoveryJournalProvider.overrideWithValue(journal),
            faucetFundingTransferJournalProvider.overrideWithValue(transfers),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CampaignFundingPanel(
                  ownerAddress: f.owner,
                  campaign: campaign,
                ),
              ),
            ),
          ),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(CampaignFundingPanel)),
        listen: false,
      );
      await container.read(walletControllerProvider.future);
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Funding details'));
      expect(lookups, 0);
      expect(posts, 0);
      await tap(find.text('Load recovery journal'));
      await tap(find.text('Use original funding hash for inspection'));
      await tap(find.text('Reconcile previous deposit with Faucet'));
      expect(posts, 0); // GET can never trigger a POST.
      final register = find.widgetWithText(
        FilledButton,
        'Register verified deposit with Faucet',
      );
      final checkbox = find.byType(CheckboxListTile);
      if (scenario == 'unavailable' || scenario == 'conflict') {
        expect(lookups, 1);
        expect(tester.widget<CheckboxListTile>(checkbox).onChanged, isNull);
        expect((await _saved(journal)).submissionBlocked, true);
        return;
      }
      if (scenario == 'already') {
        expect(lookups, 1);
        expect(recovery.reads, 0);
        expect(tester.widget<FilledButton>(register).onPressed, isNull);
        expect(
          (await _saved(journal)).state,
          FaucetFundingRecoveryState.credited,
        );
      } else {
        expect(lookups, 2);
        expect(recovery.reads, 1);
        expect((await _saved(journal)).submissionBlocked, true);
        expect(
          tester
              .widget<OutlinedButton>(
                find.widgetWithText(
                  OutlinedButton,
                  'Prepare SCV funding quote',
                ),
              )
              .onPressed,
          isNull,
        );
        if (!fundingDepositRegistrationAuthorized) {
          expect(tester.widget<CheckboxListTile>(checkbox).onChanged, isNull);
          return;
        }
        await tap(checkbox);
        await tap(register);
        expect(lookups, 3);
        expect(recovery.reads, 2);
        expect(posts, scenario == 'race' ? 0 : 1);
        if (scenario == 'rejected') {
          final saved = await _saved(journal);
          expect(saved.state, FaucetFundingRecoveryState.submittedUnknown);
          expect(saved.history.last.reason, 'post_422_invalid');
          expect(
            (await transfers.listFor(p.chain, f.owner)).single.unresolved,
            true,
          );
          expect(tester.widget<FilledButton>(register).onPressed, isNull);
          return;
        }
        expect(
          (await _saved(journal)).state,
          scenario == 'race'
              ? FaucetFundingRecoveryState.credited
              : FaucetFundingRecoveryState.creditedSnapshotPending,
        );
      }
      expect(
        (await transfers.listFor(p.chain, f.owner)).single.state,
        FaucetFundingTransferState.credited,
      );
      expect(tester.widget<FilledButton>(register).onPressed, isNull);
    });
  }
}
