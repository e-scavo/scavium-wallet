import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scavium_wallet/features/faucet/application/faucet_owner_repository.dart';
import 'package:scavium_wallet/features/faucet/presentation/campaign_funding_panel.dart';

import 'campaign_funding_panel_test.dart' show campaign, owner;
import 'faucet_campaign_funding_test.dart' as fixtures;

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
          overrides: [faucetOwnerRepositoryProvider.overrideWithValue(repo)],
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
