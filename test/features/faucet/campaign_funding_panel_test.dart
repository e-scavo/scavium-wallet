import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
  testWidgets(
    'finance panel enables read-only refresh by default without automatic requests',
    (tester) async {
      expect(fundingApi6562Deployed, isTrue);
      expect(fundingDepositRegistrationAuthorized, isFalse);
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
      expect(find.textContaining('No transfer, credit'), findsOneWidget);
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
