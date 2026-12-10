import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'faucet_policy_6564_integration_test.dart' show TestWalletController;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_funding_recovery_service.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_funding_recovery_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_recovery.dart';
import 'package:scavium_wallet/core/config/app_config.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_policy_6564.dart';
import 'faucet_funding_recovery_test.dart' show MemoryFundingStorage;
import 'faucet_funding_transfer_test.dart' show MemoryTransferStorage;
import 'package:scavium_wallet/features/faucet/data/faucet_funding_transfer_journal.dart';
import 'package:scavium_wallet/features/faucet/presentation/campaign_funding_panel.dart';

import 'campaign_funding_panel_test.dart' show campaign, owner;
import 'faucet_campaign_funding_test.dart' as fixtures;

class _UnlockedFundingTest extends AppLockStateController {
  @override
  bool build() => false;
}

// Only a mock test. The separate opt-in is never used for real Testnet here.
void main() {
  testWidgets(
    'confirmed evidence is bound to the hash and partial 201 blocks replay',
    (tester) async {
      var posts = 0;
      var challenges = 0;
      final signer = fixtures.FakeProofSigner();
      final mock = MockClient((req) async {
        if (req.url.path == '/api/v1/wallet/challenge') {
          return fixtures.challenge(++challenges);
        }
        posts++;
        expect(req.method, 'POST');
        expect(req.url.host, 'faucet.example');
        expect(
          req.url.path,
          '/api/v1/wallet/campaigns/sctest1-pilot-1/funding/deposits',
        );
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        expect(body['tx_hash'], '0x${'b' * 64}');
        expect(body['asset'], 'erc20');
        expect(body.containsKey('amount_wei'), isFalse);
        expect(body['policy_revision'], 'sha256:${'a' * 64}');
        expect(body['policy_expires_at'], isA<String>());
        return http.Response(
          jsonEncode({
            'campaign_id': 'sctest1-pilot-1',
            'token_id': 'sctest1',
            'enabled': false,
            'status': 'credited_chain_snapshot_pending',
            'budget_wei': '',
            'affordable_claims': '0',
            'solvent': false,
          }),
          201,
        );
      });
      final repo = fixtures.repository(mock, signer);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appLockStateControllerProvider.overrideWith(
              _UnlockedFundingTest.new,
            ),
            walletControllerProvider.overrideWith(TestWalletController.new),
            faucetOwnerRepositoryProvider.overrideWithValue(repo),
            faucetFundingRecoveryServiceProvider.overrideWithValue(
              _MockVerifiedRecovery(),
            ),
            faucetFundingTransferJournalProvider.overrideWithValue(
              FaucetFundingTransferJournal(MemoryTransferStorage()),
            ),
            faucetFundingRecoveryJournalProvider.overrideWithValue(
              FaucetFundingRecoveryJournal(MemoryFundingStorage()),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CampaignFundingPanel(
                  ownerAddress: owner,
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
      await tester.tap(find.text('Funding details'));
      await tester.pumpAndSettle();
      final register = find.widgetWithText(
        FilledButton,
        'Register verified deposit with Faucet',
      );
      final check = find.byType(CheckboxListTile);
      final input = find.byType(TextField);
      final prepare = find.text('Validate evidence locally');
      bool active() => tester.widget<FilledButton>(register).onPressed != null;
      Future<void> tapVisible(Finder f) async {
        await tester.ensureVisible(f);
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      expect(active(), false);
      await tester.ensureVisible(input);
      await tester.enterText(input, '0x${'a' * 64}');
      await tapVisible(prepare);
      if (!fundingDepositRegistrationAuthorized) {
        expect(tester.widget<CheckboxListTile>(check).onChanged, isNull);
        expect(active(), false);
        expect(posts, 0);
        return;
      }
      await tapVisible(check);
      expect(active(), true);
      await tester.ensureVisible(input);
      await tester.enterText(input, '0x${'b' * 64}');
      await tester.pumpAndSettle();
      expect(active(), false);
      expect(tester.widget<CheckboxListTile>(check).onChanged, isNull);
      await tapVisible(prepare);
      await tapVisible(check);
      expect(active(), true);
      await tapVisible(register);
      expect(posts, 1);
      expect(challenges, 1);
      expect(signer.signs, 1);
      expect(find.textContaining('Deposit credit committed'), findsOneWidget);
      expect(find.textContaining('Financial state: awaiting'), findsOneWidget);
      expect(active(), false);
      await tester.ensureVisible(input);
      await tester.enterText(input, '0x${'b' * 64}');
      await tapVisible(prepare);
      expect(
        find.textContaining('already submitted in this panel'),
        findsOneWidget,
      );
      expect(active(), false);
      expect(posts, 1);
    },
  );
}

/// Mock verified observation; no network or real transfer.
class _MockVerifiedRecovery implements FaucetFundingRecoveryService {
  @override
  Future<FaucetFundingObservation> inspect({
    required FaucetFundingDepositRequest request,
    required String tokenId,
  }) async => FaucetFundingObservation(
    chainId: AppConfig.current.chainId,
    tokenId: tokenId,
    contractAddress: '0x3333333333333333333333333333333333333333',
    request: FaucetFundingDepositRequest(
      ownerAddress: request.ownerAddress,
      campaignId: request.campaignId,
      asset: request.asset,
      txHash: request.txHash,
      policy: FaucetDepositPolicy.fromJson({
        'chain_id': '${AppConfig.current.chainId}',
        'campaign_id': request.campaignId,
        'token_id': tokenId,
        'token_contract': '0x3333333333333333333333333333333333333333',
        'erc20_recipient': '0x2222222222222222222222222222222222222222',
        'scv_recipient': '0x2222222222222222222222222222222222222222',
        'min_canonical_confirmations': 1,
        'can_credit_erc20': true,
        'can_credit_scv': true,
        'direct_transfers_only': true,
        'revision': 'sha256:${'a' * 64}',
        'expires_at':
            DateTime.now()
                .toUtc()
                .add(const Duration(minutes: 2))
                .toIso8601String(),
      }),
    ),
    observedRecipient: '0x2222222222222222222222222222222222222222',
    amountWei: BigInt.from(1),
    confirmations: 2,
    verifiedDestination: true,
  );

  @override
  Future<FaucetFundingOwnerBalances> readBalances({
    required String owner,
    required String tokenId,
  }) => throw StateError('Unexpected balance request');
}
