import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/features/blockchain/data/scavium_rpc_service.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_funding_recovery_service.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_repository.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_claim_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_campaign_funding.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_recovery.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_transfer.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_errors.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_policy_6564.dart';
import 'package:scavium_wallet/features/faucet/presentation/faucet_screen.dart';
import 'package:scavium_wallet/features/faucet/presentation/campaign_funding_panel.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/features/wallet/domain/imported_wallet_type.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_account.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_profile.dart';
import 'package:scavium_wallet/shared/widgets/scavium_primary_button.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_funding_transfer_journal.dart';
import 'faucet_funding_transfer_test.dart' show MemoryTransferStorage;
import 'faucet_campaign_funding_test.dart' as f;
import 'faucet_policy_6564_test.dart' as p;
import 'campaign_funding_panel_test.dart' show campaign;

Map<String, dynamic> catalog() => {
  'tokens': [
    {
      'id': 'sctest1',
      'name': 'Test token',
      'symbol': 'SCTEST1',
      'type': 'erc20',
      'address': p.contract,
      'decimals': 18,
      'amount_wei': '1000000000000000000',
    },
  ],
};

http.Response jsonResponse(Map<String, dynamic> value) =>
    http.Response(jsonEncode(value), 200);

class FakeObservationRpc implements ScaviumRpcService {
  final int depth;
  final String? recipientOverride;
  FakeObservationRpc({this.depth = 2, this.recipientOverride});

  @override
  Future<FaucetFundingObservation> observeFaucetFundingTransfer({
    required FaucetFundingDepositRequest request,
    required String tokenId,
    required String contractAddress,
  }) async => FaucetFundingObservation(
    chainId: p.chain,
    tokenId: tokenId,
    contractAddress: contractAddress,
    request: request,
    confirmations: depth,
    observedRecipient:
        recipientOverride ??
        (request.asset == 'erc20' ? p.recipient : p.scvRecipient),
    amountWei: BigInt.one,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeQuoteRpc extends FakeObservationRpc {
  final List<String> assets = [];
  @override
  Future<FaucetFundingQuote> quoteFaucetFunding({
    required String owner,
    required FaucetDepositPolicy policy,
    required String asset,
    required BigInt amountWei,
  }) async {
    assets.add(asset);
    expect(owner, f.owner);
    expect(
      policy.recipientFor(asset),
      asset == 'erc20' ? p.recipient : p.scvRecipient,
    );
    return FaucetFundingQuote(
      owner: owner,
      asset: asset,
      recipient: policy.recipientFor(asset),
      amountWei: amountWei,
      gasLimit: BigInt.from(21000),
      gasPriceWei: BigInt.from(1000),
      revision: policy.revision,
      expiresAtRaw: policy.expiresAtRaw,
    );
  }
}

class TestWalletController extends WalletController {
  @override
  Future<WalletProfile?> build() async => WalletProfile(
    type: ImportedWalletType.privateKey,
    account: WalletAccount(
      name: 'Test owner',
      address: f.owner,
      accountIndex: 0,
      isImportedByPrivateKey: true,
    ),
    hasMnemonic: false,
    biometricEnabled: false,
  );
}

void main() {
  for (final asset in ['erc20', 'scv']) {
    test(
      'production recovery service binds $asset to current owner policy',
      () async {
        var challenges = 0;
        final repo = f.repository(
          MockClient((req) async {
            switch (req.url.path) {
              case '/api/v1/config':
                return jsonResponse({'chain_id': p.chain});
              case '/api/v1/tokens':
                return jsonResponse(catalog());
              case '/api/v1/wallet/challenge':
                return f.challenge(++challenges);
              case '/api/v1/wallet/campaigns/sctest1-pilot-1/funding':
                return jsonResponse(
                  f.fundingSnapshot()
                    ..['deposit_policy'] = p.policyJson(DateTime.now()),
                );
              default:
                throw StateError('Unexpected request');
            }
          }),
          f.FakeProofSigner(),
        );
        final request = FaucetFundingDepositRequest(
          ownerAddress: f.owner,
          campaignId: f.contractId,
          asset: asset,
          txHash: '0x${'a' * 64}',
        );
        for (final rpc in [
          FakeObservationRpc(),
          FakeObservationRpc(depth: 1),
          FakeObservationRpc(recipientOverride: p.contract),
        ]) {
          final result = await ReadOnlyFaucetFundingRecoveryService(
            repo.client,
            rpc,
            repo,
          ).inspect(request: request, tokenId: 'sctest1');
          expect(
            result.readyForRegistration,
            rpc.depth == 2 && rpc.recipientOverride == null,
          );
          if (result.readyForRegistration) {
            expect(
              result.request.policy!.recipientFor(asset),
              result.observedRecipient,
            );
          } else {
            expect(result.request.policy, isNull);
          }
        }
        expect(challenges, 3);
      },
    );
  }

  test('wrong contract in funding policy is rejected', () async {
    final repo = f.repository(
      MockClient((req) async {
        switch (req.url.path) {
          case '/api/v1/config':
            return jsonResponse({'chain_id': p.chain});
          case '/api/v1/tokens':
            return jsonResponse(catalog());
          case '/api/v1/wallet/challenge':
            return f.challenge(1);
          case '/api/v1/wallet/campaigns/sctest1-pilot-1/funding':
            return jsonResponse(
              f.fundingSnapshot()
                ..['deposit_policy'] = (p.policyJson(DateTime.now())
                  ..['token_contract'] = p.recipient),
            );
          default:
            throw StateError('Unexpected request');
        }
      }),
      f.FakeProofSigner(),
    );
    final service = ReadOnlyFaucetFundingRecoveryService(
      repo.client,
      FakeObservationRpc(),
      repo,
    );
    await expectLater(
      service.inspect(
        request: FaucetFundingDepositRequest(
          ownerAddress: f.owner,
          campaignId: f.contractId,
          asset: 'erc20',
          txHash: '0x${'a' * 64}',
        ),
        tokenId: 'sctest1',
      ),
      throwsA(isA<FaucetException>()),
    );
  });

  testWidgets(
    'disabled campaign UI never enables claim and sends only public GETs',
    (tester) async {
      var pairGets = 0;
      final client = FaucetClient(
        baseUrl: 'https://faucet.example',
        client: MockClient((req) async {
          expect(req.method, 'GET');
          switch (req.url.path) {
            case '/api/v1/config':
              return jsonResponse({'chain_id': p.chain});
            case '/api/v1/tokens':
              return jsonResponse(catalog());
            case '/api/v1/campaigns/compatibility':
              pairGets++;
              return jsonResponse(p.pairJson());
            default:
              throw StateError('Unexpected request');
          }
        }),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            walletControllerProvider.overrideWith(TestWalletController.new),
            faucetClientProvider.overrideWithValue(client),
            faucetPendingClaimProvider.overrideWith((ref) async => null),
          ],
          child: const MaterialApp(home: FaucetScreen()),
        ),
      );
      await tester.pumpAndSettle();
      final dropdown = find.byType(DropdownButton<String>);
      await tester.ensureVisible(dropdown);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('SCTEST1 (ERC20) · sctest1').last);
      await tester.pumpAndSettle();
      final input = find.widgetWithText(TextField, 'Campaign ID');
      // The new catalog card can place this form outside the lazy viewport.
      // Scroll until it is built before attempting to focus it.
      await tester.scrollUntilVisible(
        input,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(input, f.contractId);
      await tester.pumpAndSettle();
      final check = find.text('Check public campaign compatibility');
      await tester.ensureVisible(check);
      await tester.tap(check);
      await tester.pumpAndSettle();
      expect(pairGets, 1);
      expect(find.textContaining('campaign_disabled'), findsOneWidget);
      final review = find.widgetWithText(
        ScaviumPrimaryButton,
        'Review Faucet claim',
      );
      await tester.ensureVisible(review);
      expect(tester.widget<ScaviumPrimaryButton>(review).onPressed, isNull);
      await tester.ensureVisible(input);
      await tester.enterText(input, 'other');
      await tester.pumpAndSettle();
      expect(find.textContaining('campaign_disabled'), findsNothing);
      await tester.ensureVisible(review);
      expect(tester.widget<ScaviumPrimaryButton>(review).onPressed, isNull);
    },
  );

  testWidgets(
    'signed funding policy and separate read-only quote preparation',
    (tester) async {
      var challenges = 0;
      var signedGets = 0;
      final mock = MockClient((req) async {
        switch (req.url.path) {
          case '/api/v1/config':
            return jsonResponse({'chain_id': p.chain});
          case '/api/v1/tokens':
            return jsonResponse(catalog());
          case '/api/v1/wallet/challenge':
            return f.challenge(++challenges);
          case '/api/v1/wallet/campaigns/sctest1-pilot-1/funding':
            expect(req.method, 'GET');
            signedGets++;
            return jsonResponse(
              f.fundingSnapshot()
                ..['deposit_policy'] = p.policyJson(DateTime.now())
                ..['next_claim_gas_ceiling_wei'] = '300000000',
            );
          default:
            throw StateError('Unexpected request');
        }
      });
      final repo = f.repository(mock, f.FakeProofSigner());
      final rpc = FakeQuoteRpc();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            faucetOwnerRepositoryProvider.overrideWithValue(repo),
            faucetClientProvider.overrideWithValue(repo.client),
            scaviumRpcServiceProvider.overrideWithValue(rpc),
            faucetFundingTransferJournalProvider.overrideWithValue(
              FaucetFundingTransferJournal(MemoryTransferStorage()),
            ),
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
      await tester.tap(find.text('Funding details'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Refresh funding'));
      await tester.pumpAndSettle();
      expect(find.text('Authorized funding policy (6564)'), findsOneWidget);
      expect(find.textContaining(p.recipient), findsWidgets);
      expect(find.textContaining(r'\n'), findsNothing);
      for (final asset in ['ERC-20', 'SCV']) {
        final button = find.text('Prepare $asset funding quote');
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(find.textContaining('Estimated transfer fee:'), findsOneWidget);
        expect(find.textContaining('not sent'), findsOneWidget);
        expect(find.textContaining(r'\n'), findsNothing);
        final review = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Review and send funding transfer'),
        );
        expect(review.onPressed != null, faucetFundingTransferEnabled);
      }
      expect(rpc.assets, ['erc20', 'scv']);
      expect(signedGets, 3);
      expect(challenges, 3);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(
                FilledButton,
                'Register verified deposit with Faucet',
              ),
            )
            .onPressed,
        isNull,
      );
    },
  );
}
