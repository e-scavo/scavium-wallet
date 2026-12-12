import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_claim_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_models.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_screen.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_legacy_claim_recovery_dialog.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/shared/widgets/scavium_primary_button.dart';

import 'faucet_claim_admission_test.dart' as a;
import 'faucet_claim_review_test.dart' as r;
import 'faucet_funding_transfer_test.dart' show MemoryTransferStorage;

FaucetClaimIntent reviewed({
  String? invitation,
  String? fingerprint,
  String campaign = 'sctest1-pilot-1',
}) {
  final review = r.review(campaign: campaign);
  return FaucetClaimIntent.reviewed(
    review,
    review.request(
      idempotencyKey: a.key,
      admissionMode: 'wallet_proof',
      invitationCode: invitation,
      fingerprint: fingerprint,
    ),
    a.base,
  );
}

String v1(FaucetClaimIntent intent, {Map<String, dynamic>? ack}) => jsonEncode({
  'version': 1,
  'pending': ack == null ? {'key': intent.key, 'digest': intent.digest} : null,
  'last_acknowledged': ack,
});

FaucetClaimResponse response({
  String state = 'confirmed',
  String? hash = a.txHash,
}) => FaucetClaimResponse(
  claimId: 'claim_test',
  walletAddress: r.owner,
  status: state,
  amountWei: r.erc20.amountWei,
  tokenId: r.erc20.id,
  tokenType: 'erc20',
  campaignId: 'sctest1-pilot-1',
  txHash: hash,
  requestId: a.recoveryCorrelation,
);

class Unlocked extends AppLockStateController {
  @override
  bool build() => false;
}

void main() {
  test(
    'legacy pending migration verifies digest; invitation is header only',
    () async {
      final h = a.Harness();
      final original = reviewed(
        invitation: 'pilot-invite',
        fingerprint: 'private-fingerprint',
      );
      h.storage.value = v1(original);
      final saved = (await h.journal.pending())!;
      expect(saved.scope, isNull);
      expect(
        () => saved.withScope(reviewed(campaign: 'different')),
        throwsA(isA<FaucetException>()),
      );
      expect(h.storage.value, v1(original));
      final migrated = saved.withScope(original);
      final c = h.container();
      addTearDown(c.dispose);
      await c.read(faucetClaimControllerProvider.future);
      h.recoveryStatus = 404;
      Future<FaucetClaimResponse> recover(FaucetClaimIntent intent) => c
          .read(faucetClaimControllerProvider.notifier)
          .recoverExisting(
            intent,
            activeAddress: r.owner,
            chainId: a.chain,
            assertCurrent: () {},
          );
      await expectLater(recover(migrated), throwsA(isA<FaucetException>()));
      final persisted = (await FaucetClaimJournal(h.storage).pending())!;
      expect(persisted.key, a.key);
      expect(persisted.digest, original.digest);
      expect(persisted.scope?.invitation, 'pilot-invite');
      expect(h.storage.value, isNot(contains('private-fingerprint')));
      expect(jsonDecode(h.storage.value!)['version'], 2);
      h.recoveryStatus = 200;
      await recover(persisted);
      for (final req in h.recoveryRequests) {
        expect(req.headers['x-claim-invitation-code'], 'pilot-invite');
        expect(req.headers['idempotency-key'], a.key);
        expect(req.url.toString(), isNot(contains('pilot-invite')));
      }
      expect(h.keys, isEmpty);
      expect(h.challenges, 0);
      expect(h.signer.count, 0);
      expect((await h.journal.lastAcknowledged())?['claim_id'], 'claim_test');
      expect((await h.journal.lastAcknowledged())?.containsKey('key'), false);
    },
  );

  test(
    'v1 previously acknowledged nonterminal claim is recovered without a replacement',
    () async {
      final original = reviewed();
      final storage =
          MemoryTransferStorage()
            ..value = v1(
              original,
              ack: {
                'key': original.key,
                'digest': original.digest,
                'claim_id': 'claim_test',
                'status': 'sent',
                'address': r.owner,
                'token_id': 'sctest1',
                'campaign_id': 'sctest1-pilot-1',
                'amount_wei': r.erc20.amountWei,
                'tx_hash': a.txHash,
                'request_id': a.correlation,
              },
            );
      final journal = FaucetClaimJournal(storage);
      final saved = (await journal.pending())!;
      expect(saved.claimId, 'claim_test');
      expect(saved.txHash, a.txHash);
      expect(saved.status, 'sent');
      expect(saved.requestIds, [a.correlation]);
      final migrated = saved.withScope(original);
      await journal.reconcile(migrated, (existing) async {
        expect(existing.claimId, 'claim_test');
        expect(existing.txHash, a.txHash);
        return response();
      });
      expect(await journal.pending(), isNull);
      final ack = jsonDecode(storage.value!)['last_acknowledged'];
      expect(ack['request_ids'], [a.correlation, a.recoveryCorrelation]);
      expect(ack['tx_hash'], a.txHash);
      expect(ack['financial_reconciliation_verified'], false);
    },
  );

  test(
    'failed migration storage blocks GET; corrupted scope fails closed',
    () async {
      final h = a.Harness();
      final original = reviewed();
      h.storage.value = v1(original);
      final migrated = (await h.journal.pending())!.withScope(original);
      final c = h.container();
      addTearDown(c.dispose);
      await c.read(faucetClaimControllerProvider.future);
      h.storage.failWrite = true;
      await expectLater(
        c
            .read(faucetClaimControllerProvider.notifier)
            .recoverExisting(
              migrated,
              activeAddress: r.owner,
              chainId: a.chain,
              assertCurrent: () {},
            ),
        throwsA(isA<StateError>()),
      );
      expect(h.recoveryRequests, isEmpty);
      expect(h.storage.value, v1(original));
      h.storage.failWrite = false;
      final raw = original.toJson();
      (raw['scope'] as Map)['amount_wei'] = '2';
      h.storage.value = jsonEncode({'version': 2, 'pending': raw});
      await expectLater(h.journal.pending(), throwsA(isA<FormatException>()));
    },
  );

  test(
    'read-only reconcile serialized across journal instances; stale second lookup rejected',
    () async {
      final storage = MemoryTransferStorage();
      final journal = FaucetClaimJournal(storage);
      final other = FaucetClaimJournal(storage);
      final intent = reviewed();
      await journal.reserve(intent, recover: false);
      final started = Completer<void>();
      final release = Completer<void>();
      var calls = 0;
      final first = journal.reconcile(intent, (_) async {
        calls++;
        started.complete();
        await release.future;
        return response();
      });
      await started.future;
      final second = other.reconcile(intent, (_) async {
        calls++;
        return response();
      });
      final rejected = expectLater(second, throwsA(isA<FaucetException>()));
      release.complete();
      await first;
      await rejected;
      expect(calls, 1);
      expect(await other.pending(), isNull);
    },
  );

  test(
    'paused and failed states do not remove journal; scope and network change block lookup',
    () async {
      final h = a.Harness();
      final intent = reviewed();
      await h.journal.reserve(intent, recover: false);
      final c = h.container();
      addTearDown(c.dispose);
      await c.read(faucetClaimControllerProvider.future);
      Future<FaucetClaimResponse> recover({
        String address = r.owner,
        int chain = a.chain,
        void Function()? guard,
      }) => c
          .read(faucetClaimControllerProvider.notifier)
          .recoverExisting(
            intent,
            activeAddress: address,
            chainId: chain,
            assertCurrent: guard ?? () {},
          );
      await expectLater(
        recover(address: '0x3333333333333333333333333333333333333333'),
        throwsA(isA<FaucetException>()),
      );
      await expectLater(recover(chain: 1), throwsA(isA<FaucetException>()));
      await expectLater(
        recover(guard: () => throw const FaucetException('locked')),
        throwsA(isA<FaucetException>()),
      );
      expect(h.recoveryRequests, isEmpty);
      h.recoveredHash = null;
      for (final state in ['queued', 'paused', 'failed']) {
        h.recoveredState = state;
        await recover();
        expect((await h.journal.pending())?.status, state);
      }
      expect(h.keys, isEmpty);
    },
  );

  test('timeout and network failures never retry or expose headers', () async {
    final intent = reviewed(invitation: 'private-invitation');
    final journal = FaucetClaimJournal(MemoryTransferStorage());
    await journal.reserve(intent, recover: false);
    var calls = 0;
    for (final timeout in [false, true]) {
      final client = FaucetClient(
        baseUrl: a.base,
        timeout: const Duration(milliseconds: 5),
        client: MockClient((req) async {
          calls++;
          expect(req.method, 'GET');
          if (timeout) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
            return http.Response('{}', 200);
          }
          throw http.ClientException(
            'sensitive: ${a.key} private-invitation',
            req.url,
          );
        }),
      );
      await expectLater(
        journal.reconcile(
          intent,
          (saved) => client.recoverClaim(scope: saved.scope!, key: saved.key),
        ),
        throwsA(
          isA<FaucetException>().having(
            (e) => e.toString(),
            'safe message',
            allOf(
              isNot(contains(a.key)),
              isNot(contains('private-invitation')),
            ),
          ),
        ),
      );
      expect((await journal.pending())?.key, a.key);
    }
    expect(calls, 2);
  });

  test(
    'archived key cannot create a new POST or challenge and history survives',
    () async {
      final h = a.Harness();
      final original = reviewed(fingerprint: 'test-fingerprint');
      await h.journal.reserve(original, recover: false);
      await h.journal.reconcile(original, (_) async => response());
      final c = h.container();
      addTearDown(c.dispose);
      await expectLater(h.submit(c), throwsA(isA<FaucetException>()));
      expect(h.challenges, 0);
      expect(h.keys, isEmpty);
      final review = r.review();
      final next = FaucetClaimIntent.reviewed(
        review,
        review.request(
          idempotencyKey: a.otherKey,
          admissionMode: 'wallet_proof',
        ),
        a.base,
      );
      await h.journal.reserve(next, recover: false);
      await h.journal.reconcile(
        next,
        (_) async => FaucetClaimResponse(
          claimId: 'claim_second_mock',
          walletAddress: r.owner,
          status: 'confirmed',
          amountWei: r.erc20.amountWei,
          tokenId: 'sctest1',
          tokenType: 'erc20',
          campaignId: 'sctest1-pilot-1',
          txHash: '0x${'3' * 64}',
        ),
      );
      final doc = jsonDecode(h.storage.value!);
      expect(doc['history'].single['key'], a.key);
      expect(doc['last_acknowledged']['key'], a.otherKey);
      await expectLater(
        h.journal.reserve(original, recover: false),
        throwsA(isA<FaucetException>()),
      );
    },
  );

  testWidgets(
    'legacy restore dialog digest checks exact details without HTTP',
    (tester) async {
      final original = reviewed(invitation: '', fingerprint: '');
      final saved = FaucetClaimIntent.fromJson({
        'key': original.key,
        'digest': original.digest,
      });
      FaucetClaimIntent? restored;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder:
                (context) => Scaffold(
                  body: TextButton(
                    onPressed: () async {
                      restored = await showDialog<FaucetClaimIntent>(
                        context: context,
                        builder:
                            (_) => FaucetLegacyClaimRecoveryDialog(
                              saved: saved,
                              address: r.owner,
                              chainId: a.chain,
                              baseUrl: a.base,
                              suggestedToken: r.erc20,
                              suggestedCampaign: 'sctest1-pilot-1',
                            ),
                      );
                    },
                    child: const Text('Open restore'),
                  ),
                ),
          ),
        ),
      );
      await tester.tap(find.text('Open restore'));
      await tester.pumpAndSettle();
      final amount = find.widgetWithText(
        TextField,
        'Original amount in exact base units',
      );
      await tester.ensureVisible(amount);
      await tester.enterText(amount, '2');
      await tester.tap(find.text('Verify saved context and look up result'));
      await tester.pumpAndSettle();
      expect(restored, isNull);
      expect(
        find.textContaining('do not match the saved journal'),
        findsOneWidget,
      );
      await tester.enterText(amount, r.erc20.amountWei);
      await tester.tap(find.text('Verify saved context and look up result'));
      await tester.pumpAndSettle();
      expect(restored?.matches(original), true);
    },
  );

  testWidgets(
    'recovery works without selection or eligible admission and survives remount',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final h = a.Harness()..enabled = false;
      await h.journal.reserve(reviewed(), recover: false);
      Future<void> mount() async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              walletControllerProvider.overrideWith(a.ClaimantController.new),
              appLockStateControllerProvider.overrideWith(Unlocked.new),
              faucetClientProvider.overrideWithValue(h.client),
              faucetRepositoryProvider.overrideWithValue(h.repo),
              faucetClaimJournalProvider.overrideWithValue(h.journal),
            ],
            child: const MaterialApp(home: FaucetScreen()),
          ),
        );
        await tester.pumpAndSettle();
      }

      await mount();
      expect(h.recoveryRequests, isEmpty);
      final button = find.widgetWithText(
        OutlinedButton,
        'Recover saved claim (read-only)',
      );
      await tester.ensureVisible(button);
      expect(tester.widget<OutlinedButton>(button).onPressed, isNotNull);
      final newClaim = find.widgetWithText(
        ScaviumPrimaryButton,
        'Review Faucet claim',
      );
      await tester.ensureVisible(newClaim);
      expect(tester.widget<ScaviumPrimaryButton>(newClaim).onPressed, isNull);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(h.recoveryRequests.length, 1);
      expect(h.keys, isEmpty);
      expect(h.challenges, 0);
      expect(await h.journal.pending(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await mount();
      expect(find.text('Last saved Faucet result'), findsOneWidget);
      expect(find.text('confirmed'), findsOneWidget);
      expect(
        find.textContaining('Financial reconciliation is not certified'),
        findsOneWidget,
      );
      expect(h.recoveryRequests.length, 1);
    },
  );
}
