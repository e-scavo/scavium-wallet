import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_repository.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_repository.dart';
import 'package:scavium_wallet/features/faucet/data/faucet_client.dart';
import 'faucet_campaign_funding_test.dart' as fixtures;
import 'faucet_funding_transfer_test.dart' show MemoryTransferStorage;
import 'package:scavium_wallet/features/faucet/data/faucet_funding_transfer_journal.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_funding_transfer.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_owner_models.dart';
import 'package:scavium_wallet/features/faucet/presentation/campaign_funding_panel.dart';

const owner = '0x52908400098527886E0F7030069857D2E4169EE7';

const campaign = FaucetOwnerCampaign(
  id: 'sctest1-pilot-1',
  name: 'SCTEST1 - Pilot',
  tokenId: 'sctest1',
  scope: 'public',
  enabled: false,
  ownerAddress: owner,
  budgetWei: '2000000000000000000',
  startsAt: '',
  endsAt: '',
  updatedAt: '2026-12-09T19:17:29Z',
);

void main() {
  for (final width in [360.0, 1100.0]) {
    testWidgets(
      'funding panel fits viewport $width without inferred balances',
      (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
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
        await tester.tap(find.text('Funding details'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('awaiting a signed backend snapshot'),
          findsOneWidget,
        );
        await tester.ensureVisible(
          find.text('Register verified deposit with Faucet'),
        );
        await tester.pumpAndSettle();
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
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'signed funding refresh shows exact full-budget plan without sending deposits',
    (tester) async {
      var gets = 0;
      var posts = 0;
      final mock = MockClient((request) async {
        if (request.url.path == '/api/v1/wallet/challenge') {
          return fixtures.challenge(1);
        }
        if (request.url.path == '/api/v1/tokens') {
          return http.Response(
            jsonEncode({
              'tokens': [
                {
                  'id': 'sctest1',
                  'name': 'SCAVIUM Test Token 1',
                  'symbol': 'SCTEST1',
                  'type': 'erc20',
                  'decimals': 18,
                  'amount_wei': '1000000000000000000',
                },
              ],
            }),
            200,
          );
        }
        if (request.method == 'POST') posts++;
        expect(request.method, 'GET');
        gets++;
        return http.Response(
          jsonEncode(
            fixtures.fundingSnapshot()
              ..['next_claim_gas_ceiling_wei'] = '300000000'
              ..['current_gas_price_wei'] = '1000',
          ),
          200,
        );
      });
      final signer = fixtures.FakeProofSigner();
      final repo = fixtures.repository(mock, signer);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            faucetOwnerRepositoryProvider.overrideWithValue(repo),
            faucetFundingTransferJournalProvider.overrideWithValue(
              FaucetFundingTransferJournal(MemoryTransferStorage()),
            ),
            faucetClientProvider.overrideWithValue(
              FaucetClient(client: mock, baseUrl: 'https://faucet.example'),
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
      await tester.tap(find.text('Funding details'));
      await tester.pumpAndSettle();
      expect(gets, 0);
      await tester.tap(find.text('Refresh funding'));
      await tester.pumpAndSettle();
      expect(gets, 1);
      expect(posts, 0);
      expect(signer.signs, 1);
      expect(find.text('Full-budget funding estimate'), findsOneWidget);
      final gasBar = tester.widget<LinearProgressIndicator>(
        find.byKey(const ValueKey('funding-gas-credit-progress')),
      );
      expect(gasBar.value, 0.0);
      expect(
        find.textContaining('cumulative deposits, not remaining'),
        findsOneWidget,
      );
      expect(find.text('Additional token credit target'), findsOneWidget);
      expect(find.text('Additional gas credit target'), findsOneWidget);
      expect(find.text('0.0000000006 SCV'), findsWidgets);
      expect(
        find.text('Financing status: unfunded • disabled'),
        findsOneWidget,
      );
      final register = tester.widget<FilledButton>(
        find.widgetWithText(
          FilledButton,
          'Register verified deposit with Faucet',
        ),
      );
      expect(register.onPressed, isNull);
    },
  );

  testWidgets(
    'finance panel allows manual refresh and respects the transfer switch without automatic requests',
    (tester) async {
      expect(fundingApi6562Deployed, isTrue);
      // Availability of the transfer feature is not authorization to send.
      var requests = 0;
      final mock = MockClient((request) async {
        requests++;
        throw StateError('Unexpected automatic request: ${request.method}');
      });
      final signer = fixtures.FakeProofSigner();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            faucetOwnerRepositoryProvider.overrideWithValue(
              fixtures.repository(mock, signer),
            ),
            faucetClientProvider.overrideWithValue(
              FaucetClient(client: mock, baseUrl: 'https://faucet.example'),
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
      expect(find.textContaining('Campaign financing'), findsOneWidget);
      await tester.tap(find.text('Funding details'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('read-only consultation is disabled'),
        findsNothing,
      );
      expect(find.textContaining('Logical budget'), findsWidgets);
      expect(find.text('Refresh funding'), findsOneWidget);
      final refresh = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Refresh funding'),
      );
      expect(refresh.onPressed, isNotNull);
      expect(
        find.textContaining('Prepare a quote, then separately authorize'),
        faucetFundingTransferEnabled ? findsOneWidget : findsNothing,
      );
      expect(
        find.textContaining('Transfer preparation is read-only'),
        faucetFundingTransferEnabled ? findsNothing : findsOneWidget,
      );
      for (final label in [
        'Prepare ERC-20 funding quote',
        'Prepare SCV funding quote',
      ]) {
        final quote = tester.widget<OutlinedButton>(
          find.widgetWithText(OutlinedButton, label),
        );
        expect(quote.onPressed, isNull);
      }
      expect(find.text('Review and send funding transfer'), findsNothing);
      expect(
        find.text('Register verified deposit with Faucet'),
        findsOneWidget,
      );
      final register = tester.widget<FilledButton>(
        find.widgetWithText(
          FilledButton,
          'Register verified deposit with Faucet',
        ),
      );
      expect(register.onPressed, isNull);
      expect(requests, 0);
      expect(signer.signs, 0);
    },
  );

  testWidgets('local invalid deposit hash cannot issue any network mutation', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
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
    await tester.tap(find.text('Funding details'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Validate evidence locally'));
    await tester.tap(find.text('Validate evidence locally'));
    await tester.pumpAndSettle();
    expect(find.textContaining('canonical 0x-prefixed'), findsOneWidget);
  });
}
